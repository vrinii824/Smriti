import AVFoundation
import CoreLocation
import EventKit
import Flutter
import Photos
import UIKit
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, CLLocationManagerDelegate, AVAudioPlayerDelegate {
  private var signalChannel: FlutterMethodChannel?
  private let locationManager = CLLocationManager()
  private let geocoder = CLGeocoder()
  private let eventStore = EKEventStore()

  private var pendingLocationResults: [FlutterResult] = []
  private var pendingLocationPermResults: [FlutterResult] = []
  private var audioRecorder: AVAudioRecorder?
  private var audioPlayer: AVAudioPlayer?
  private var recordingStartTime: Date?
  private var currentRecordingURL: URL?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    locationManager.delegate = self
    locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters

    let channel = FlutterMethodChannel(
      name: "com.lifecache/signals",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    self.signalChannel = channel

    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      self.handleSignalCall(call: call, result: result)
    }
  }

  private func handleSignalCall(call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]

    switch call.method {
    case "permissionStatus":
      result(currentPermissionStatus())

    case "requestPermissions":
      let perms = args["permissions"] as? [String] ?? []
      requestRequestedPermissions(perms, result: result)

    case "openAppSettings", "openUsageSettings", "openNotificationSettings", "openAllFilesAccessSettings":
      DispatchQueue.main.async {
        if let url = URL(string: UIApplication.openSettingsURLString) {
          UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
        result(nil)
      }

    case "getLocation":
      fetchCurrentLocation(result: result)

    case "requestBackgroundLocation":
      DispatchQueue.main.async {
        self.locationManager.requestAlwaysAuthorization()
        let status = self.locationManager.authorizationStatus
        result(status == .authorizedAlways || status == .authorizedWhenInUse)
      }

    case "startBackgroundTracking":
      let status = locationManager.authorizationStatus
      result(status == .authorizedAlways || status == .authorizedWhenInUse)

    case "reverseGeocode":
      if let lat = (args["lat"] as? NSNumber)?.doubleValue,
         let lon = (args["lon"] as? NSNumber)?.doubleValue {
        reverseGeocode(lat: lat, lon: lon, result: result)
      } else {
        result(nil)
      }

    case "importCalendar":
      let daysBack = (args["daysBack"] as? NSNumber)?.intValue ?? 1
      let daysForward = (args["daysForward"] as? NSNumber)?.intValue ?? 1
      importCalendarEvents(daysBack: daysBack, daysForward: daysForward, result: result)

    case "analyzePhoto":
      let mediaPath = (args["mediaPath"] as? String) ?? ""
      analyzePhotoAsset(mediaPath: mediaPath, result: result)

    case "startVoice":
      startVoiceRecording(result: result)

    case "stopVoice":
      stopVoiceRecording(result: result)

    case "playVoice":
      let path = (args["path"] as? String) ?? ""
      playVoiceFile(path: path, result: result)

    case "stopPlayback":
      audioPlayer?.stop()
      audioPlayer = nil
      result(nil)

    case "shareText":
      let title = (args["title"] as? String) ?? "Smriti Story"
      let body = (args["body"] as? String) ?? ""
      shareItems([body], subject: title, result: result)

    case "sharePngBytes":
      if let typed = args["bytes"] as? FlutterStandardTypedData,
         let image = UIImage(data: typed.data) {
        let caption = (args["caption"] as? String) ?? ""
        var items: [Any] = [image]
        if !caption.isEmpty { items.append(caption) }
        shareItems(items, subject: (args["title"] as? String) ?? "Smriti Card", result: result)
      } else {
        result(false)
      }

    case "clearLocalMedia":
      result(clearVoiceRecordings())

    case "configureBackgroundCapture":
      result([
        "bgLocation": (args["bgLocation"] as? Bool) ?? false,
        "bgPhotos": (args["bgPhotos"] as? Bool) ?? false,
        "bgOcr": (args["bgOcr"] as? Bool) ?? true,
        "paused": (args["paused"] as? Bool) ?? false,
        "serviceRunning": false,
        "newPhotosDetected": false,
      ])

    case "getBackgroundCaptureState":
      result([
        "bgLocation": false,
        "bgPhotos": false,
        "bgOcr": true,
        "paused": false,
        "serviceRunning": false,
        "newPhotosDetected": false,
      ])

    case "clearNewPhotosFlag":
      result(nil)

    case "hasUsageAccess", "hasAllFilesAccess", "hasNotificationAccess", "openDocument":
      result(false)

    case "importAppUsage", "importRecentDocuments", "importRecentVoiceNotes",
         "importRecentSms", "drainCapturedMessages", "drainSharedItems", "drainBackgroundVisits":
      result([])

    case "pickDocument", "pickJsonText":
      result(nil)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func currentPermissionStatus() -> [String: Bool] {
    let locStatus = locationManager.authorizationStatus
    let locOk = locStatus == .authorizedWhenInUse || locStatus == .authorizedAlways
    let bgLocOk = locStatus == .authorizedAlways
    let calStatus = EKEventStore.authorizationStatus(for: .event)
    let calOk: Bool
    if #available(iOS 17.0, *) {
      calOk = calStatus == .fullAccess || calStatus == .authorized
    } else {
      calOk = calStatus == .authorized
    }
    let micOk = AVAudioSession.sharedInstance().recordPermission == .granted
    return [
      "calendar": calOk,
      "mic": micOk,
      "location": locOk,
      "backgroundLocation": bgLocOk,
      "usage": false,
      "notifications": false,
      "allFiles": false,
      "sms": false,
      "audio": micOk,
    ]
  }

  private func requestRequestedPermissions(_ perms: [String], result: @escaping FlutterResult) {
    let joined = perms.joined(separator: ",").lowercased()

    if joined.contains("calendar") {
      if #available(iOS 17.0, *) {
        eventStore.requestFullAccessToEvents { granted, _ in
          DispatchQueue.main.async { result(granted) }
        }
      } else {
        eventStore.requestAccess(to: .event) { granted, _ in
          DispatchQueue.main.async { result(granted) }
        }
      }
      return
    }

    if joined.contains("location") {
      DispatchQueue.main.async {
        let status = self.locationManager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
          result(true)
        } else if status == .notDetermined {
          self.pendingLocationPermResults.append(result)
          self.locationManager.requestWhenInUseAuthorization()
        } else {
          result(false)
        }
      }
      return
    }

    if joined.contains("record_audio") || joined.contains("audio") {
      AVAudioSession.sharedInstance().requestRecordPermission { granted in
        DispatchQueue.main.async { result(granted) }
      }
      return
    }

    result(false)
  }

  // MARK: - CoreLocation & Reverse Geocoding

  private func fetchCurrentLocation(result: @escaping FlutterResult) {
    DispatchQueue.main.async {
      let status = self.locationManager.authorizationStatus
      guard status == .authorizedWhenInUse || status == .authorizedAlways else {
        result(nil)
        return
      }
      self.pendingLocationResults.append(result)
      self.locationManager.requestLocation()
    }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    let status = manager.authorizationStatus
    guard status != .notDetermined else { return }
    let granted = status == .authorizedWhenInUse || status == .authorizedAlways
    let callbacks = pendingLocationPermResults
    pendingLocationPermResults.removeAll()
    for cb in callbacks {
      cb(granted)
    }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    let callbacks = pendingLocationResults
    pendingLocationResults.removeAll()
    guard !callbacks.isEmpty else { return }

    guard let loc = locations.last else {
      for cb in callbacks { cb(nil) }
      return
    }

    let lat = loc.coordinate.latitude
    let lon = loc.coordinate.longitude
    let timeMs = Int64(loc.timestamp.timeIntervalSince1970 * 1000.0)

    geocoder.reverseGeocodeLocation(loc) { placemarks, _ in
      let placeName = Self.formatPlacemark(placemarks?.first)
      let payload: [String: Any] = [
        "lat": lat,
        "lon": lon,
        "timeMs": timeMs,
        "placeName": placeName ?? "",
      ]
      DispatchQueue.main.async {
        for cb in callbacks { cb(payload) }
      }
    }
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    let callbacks = pendingLocationResults
    pendingLocationResults.removeAll()
    for cb in callbacks { cb(nil) }
  }

  private func reverseGeocode(lat: Double, lon: Double, result: @escaping FlutterResult) {
    let loc = CLLocation(latitude: lat, longitude: lon)
    CLGeocoder().reverseGeocodeLocation(loc) { placemarks, _ in
      let place = Self.formatPlacemark(placemarks?.first)
      DispatchQueue.main.async { result(place) }
    }
  }

  private static func formatPlacemark(_ pm: CLPlacemark?) -> String? {
    guard let pm = pm else { return nil }
    let parts = [pm.name, pm.subLocality, pm.locality]
      .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }
    var unique: [String] = []
    for p in parts where !unique.contains(p) {
      unique.append(p)
    }
    return unique.isEmpty ? nil : unique.prefix(2).joined(separator: ", ")
  }

  // MARK: - EventKit Calendar

  private func importCalendarEvents(daysBack: Int, daysForward: Int, result: @escaping FlutterResult) {
    let now = Date()
    let start = Calendar.current.date(byAdding: .day, value: -max(1, daysBack), to: now) ?? now.addingTimeInterval(-86400)
    let end = Calendar.current.date(byAdding: .day, value: max(1, daysForward), to: now) ?? now.addingTimeInterval(86400)
    let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: nil)
    let events = eventStore.events(matching: predicate)

    var out: [[String: Any]] = []
    for ev in events {
      let calTitle = ev.calendar.title.lowercased()
      if calTitle.contains("holiday") || calTitle.contains("birthday") { continue }
      let title = (ev.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
      if title.isEmpty { continue }
      let startMs = Int64(ev.startDate.timeIntervalSince1970 * 1000.0)
      let endMs = Int64(ev.endDate.timeIntervalSince1970 * 1000.0)
      let id = "cal-\(ev.eventIdentifier ?? "\(startMs)")"
      var dict: [String: Any] = [
        "id": id,
        "title": title,
        "startMs": startMs,
        "endMs": endMs,
      ]
      if let loc = ev.location?.trimmingCharacters(in: .whitespacesAndNewlines), !loc.isEmpty {
        dict["location"] = loc
      }
      out.append(dict)
    }
    result(out)
  }

  // MARK: - On-Device Apple Vision OCR

  private func analyzePhotoAsset(mediaPath: String, result: @escaping FlutterResult) {
    guard !mediaPath.isEmpty else {
      result(["ocrText": "", "labels": [String]()])
      return
    }
    let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [mediaPath], options: nil)
    guard let asset = fetch.firstObject else {
      result(["ocrText": "", "labels": [String]()])
      return
    }
    let opts = PHImageRequestOptions()
    opts.deliveryMode = .highQualityFormat
    opts.isNetworkAccessAllowed = false
    opts.isSynchronous = false

    var replied = false
    let replyOnce: ([String: Any]) -> Void = { payload in
      DispatchQueue.main.async {
        guard !replied else { return }
        replied = true
        result(payload)
      }
    }

    PHImageManager.default().requestImage(
      for: asset,
      targetSize: CGSize(width: 1280, height: 1280),
      contentMode: .aspectFit,
      options: opts
    ) { image, info in
      if let isDegraded = info?[PHImageResultIsDegradedKey] as? Bool, isDegraded {
        return
      }
      guard let cgImage = image?.cgImage else {
        replyOnce(["ocrText": "", "labels": [String]()])
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .fast
        request.usesLanguageCorrection = true
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        var ocr = ""
        do {
          try handler.perform([request])
          let lines = (request.results ?? [])
            .compactMap { $0.topCandidates(1).first?.string }
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
          ocr = lines.prefix(8).joined(separator: " ")
        } catch {
          ocr = ""
        }
        replyOnce(["ocrText": ocr, "labels": [String]()])
      }
    }
  }

  // MARK: - Voice Notes (AVFoundation)

  private func voiceDir() -> URL {
    let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    let dir = docs.appendingPathComponent("smriti_voice", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
  }

  private func startVoiceRecording(result: @escaping FlutterResult) {
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
      try session.setActive(true)

      let stamp = Int64(Date().timeIntervalSince1970 * 1000)
      let url = voiceDir().appendingPathComponent("voice_\(stamp).m4a")
      let settings: [String: Any] = [
        AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
        AVSampleRateKey: 44100,
        AVNumberOfChannelsKey: 1,
        AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
      ]
      let recorder = try AVAudioRecorder(url: url, settings: settings)
      recorder.record()
      audioRecorder = recorder
      currentRecordingURL = url
      recordingStartTime = Date()
      result(url.path)
    } catch {
      result(nil)
    }
  }

  private func stopVoiceRecording(result: @escaping FlutterResult) {
    guard let recorder = audioRecorder, let url = currentRecordingURL else {
      result(["path": NSNull(), "durationSec": 0, "exists": false])
      return
    }
    recorder.stop()
    let dur = max(1, Int(Date().timeIntervalSince(recordingStartTime ?? Date()).rounded()))
    audioRecorder = nil
    currentRecordingURL = nil
    recordingStartTime = nil
    let exists = FileManager.default.fileExists(atPath: url.path)
    result([
      "path": url.path,
      "durationSec": dur,
      "exists": exists,
    ])
  }

  private func playVoiceFile(path: String, result: @escaping FlutterResult) {
    guard !path.isEmpty, FileManager.default.fileExists(atPath: path) else {
      result(false)
      return
    }
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playback, mode: .default)
      try session.setActive(true)
      let player = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: path))
      player.delegate = self
      player.play()
      audioPlayer = player
      result(true)
    } catch {
      result(false)
    }
  }

  func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    DispatchQueue.main.async {
      self.signalChannel?.invokeMethod("onPlaybackComplete", arguments: nil)
    }
  }

  private func clearVoiceRecordings() -> Bool {
    let dir = voiceDir()
    try? FileManager.default.removeItem(at: dir)
    return true
  }

  // MARK: - iOS Share Sheet

  private func shareItems(_ items: [Any], subject: String, result: @escaping FlutterResult) {
    DispatchQueue.main.async {
      guard let rootVC = UIApplication.shared.connectedScenes
        .compactMap({ $0 as? UIWindowScene })
        .flatMap({ $0.windows })
        .first(where: { $0.isKeyWindow })?.rootViewController else {
        result(false)
        return
      }
      var topVC = rootVC
      while let presented = topVC.presentedViewController {
        topVC = presented
      }
      let activityVC = UIActivityViewController(activityItems: items, applicationActivities: nil)
      activityVC.setValue(subject, forKey: "subject")
      if let popover = activityVC.popoverPresentationController {
        popover.sourceView = topVC.view
        popover.sourceRect = CGRect(x: topVC.view.bounds.midX, y: topVC.view.bounds.midY, width: 1, height: 1)
      }
      topVC.present(activityVC, animated: true) {
        result(true)
      }
    }
  }
}
