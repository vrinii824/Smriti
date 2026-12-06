package com.lifecache.lifecache_app

import android.app.Notification
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONObject
import java.io.File

/**
 * Opt-in 100% On-Device Message Capture Service (WhatsApp, WhatsApp Business,
 * SMS/Messages, Telegram, Instagram, Gmail, Outlook, Slack, Teams, Discord, etc.).
 * Extracts BOTH MessagingStyle (`EXTRA_MESSAGES`, used by WhatsApp & Telegram!)
 * and standard `EXTRA_BIG_TEXT` / `EXTRA_TEXT`, respects Pause-All, filters OTPs
 * & bank alerts for privacy, and persists strictly in local private storage.
 */
class SmritiNotificationListener : NotificationListenerService() {

    companion object {
        const val MESSAGES_FILE = "bg_messages.jsonl"

        private val MESSAGING_PACKAGES = mapOf(
            "com.whatsapp" to "WhatsApp",
            "com.whatsapp.w4b" to "WhatsApp Business",
            "org.telegram.messenger" to "Telegram",
            "org.telegram.messenger.web" to "Telegram",
            "com.google.android.apps.messaging" to "Messages",
            "com.android.mms" to "SMS",
            "com.oneplus.mms" to "Messages",
            "com.oplus.mms" to "Messages",
            "com.samsung.android.messaging" to "Messages",
            "com.instagram.android" to "Instagram",
            "com.snapchat.android" to "Snapchat",
            "com.google.android.gm" to "Gmail",
            "com.microsoft.office.outlook" to "Outlook",
            "com.yahoo.mobile.client.android.mail" to "Yahoo Mail",
            "com.Slack" to "Slack",
            "com.microsoft.teams" to "Teams",
            "com.discord" to "Discord",
            "com.linkedin.android" to "LinkedIn",
            "com.twitter.android" to "X",
            "org.thoughtcrime.securesms" to "Signal",
            "com.facebook.orca" to "Messenger",
            "com.truecaller" to "Truecaller"
        )

        fun isEnabled(context: Context): Boolean {
            val flat = Settings.Secure.getString(context.contentResolver, "enabled_notification_listeners")
                ?: return false
            val cn = ComponentName(context, SmritiNotificationListener::class.java).flattenToString()
            return flat.split(":").any { it.equals(cn, ignoreCase = true) || it.contains(context.packageName) }
        }

        fun openSettings(context: Context) {
            val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
        }

        fun drainCapturedMessages(context: Context): List<Map<String, Any?>> {
            val file = File(context.filesDir, MESSAGES_FILE)
            if (!file.exists()) return emptyList()
            val lines = synchronized(SmritiNotificationListener::class.java) {
                val content = runCatching { file.readLines() }.getOrDefault(emptyList())
                runCatching { file.writeText("") }
                content
            }
            val out = mutableListOf<Map<String, Any?>>()
            for (line in lines) {
                if (line.isBlank()) continue
                runCatching {
                    val j = JSONObject(line)
                    out.add(
                        mapOf(
                            "id" to j.optString("id"),
                            "app" to j.optString("app", "Message"),
                            "sender" to j.optString("sender", ""),
                            "text" to j.optString("text", ""),
                            "timeMs" to j.optLong("timeMs", System.currentTimeMillis())
                        )
                    )
                }
            }
            return out
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        val pkg = sbn.packageName ?: return
        val appLabel = MESSAGING_PACKAGES[pkg] ?: return

        val prefs = getSharedPreferences(SmritiCaptureService.PREFS, Context.MODE_PRIVATE)
        if (prefs.getBoolean(SmritiCaptureService.KEY_PAUSED, false)) return

        val n = sbn.notification ?: return
        if ((n.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return
        if ((n.flags and Notification.FLAG_ONGOING_EVENT) != 0) return

        val extras = n.extras ?: return
        var title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
        var body = ""

        // 1. Extract MessagingStyle EXTRA_MESSAGES first (used by WhatsApp, Telegram & Google Messages!)
        runCatching {
            val msgArr = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                extras.getParcelableArray(Notification.EXTRA_MESSAGES, Bundle::class.java)
            } else {
                @Suppress("DEPRECATION")
                extras.getParcelableArray(Notification.EXTRA_MESSAGES)
            }
            if (msgArr != null && msgArr.isNotEmpty()) {
                val last = msgArr.last() as? Bundle
                val mText = last?.getCharSequence("text")?.toString()?.trim().orEmpty()
                val mSender = last?.getCharSequence("sender")?.toString()?.trim().orEmpty()
                if (mText.isNotEmpty()) {
                    body = mText
                    if (mSender.isNotEmpty() && title.isEmpty()) title = mSender
                }
            }
        }

        // 2. Fallback to EXTRA_BIG_TEXT / EXTRA_TEXT / EXTRA_TEXT_LINES
        if (body.isEmpty()) {
            body = (extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
                ?: extras.getCharSequence(Notification.EXTRA_TEXT))?.toString()?.trim().orEmpty()
        }
        if (body.isEmpty()) {
            val lines = extras.getCharSequenceArray(Notification.EXTRA_TEXT_LINES)
            if (lines != null && lines.isNotEmpty()) {
                body = lines.last().toString().trim()
            }
        }
        if (body.isEmpty() || body.length < 2) return

        // Privacy filter: never store OTPs, verification codes, bank alerts, or WhatsApp background sync labels
        val combinedLow = "$title $body".lowercase()
        if (combinedLow.contains("otp") ||
            combinedLow.contains("verification code") ||
            combinedLow.contains("one-time password") ||
            combinedLow.contains("debited") ||
            combinedLow.contains("credited") ||
            combinedLow.contains("checking for new messages") ||
            combinedLow.contains("backup in progress") ||
            combinedLow.contains("whatsapp web is currently active")
        ) {
            return
        }

        val timeMs = if (sbn.postTime > 0) sbn.postTime else System.currentTimeMillis()
        val dedupKey = "$pkg|$title|${body.take(40)}|${timeMs / 8_000L}"
        val lastKey = prefs.getString("last_msg_dedup", "")
        if (dedupKey == lastKey) return
        prefs.edit().putString("last_msg_dedup", dedupKey).apply()

        val display = if (title.isNotEmpty() && !title.equals(appLabel, ignoreCase = true)) {
            "$appLabel ($title): ${body.take(180)}"
        } else {
            "$appLabel: ${body.take(180)}"
        }

        val obj = JSONObject().apply {
            put("id", "msg-${pkg.substringAfterLast('.')}-$timeMs")
            put("app", appLabel)
            put("sender", title)
            put("text", display)
            put("timeMs", timeMs)
        }
        val file = File(applicationContext.filesDir, MESSAGES_FILE)
        synchronized(SmritiNotificationListener::class.java) {
            runCatching { file.appendText(obj.toString() + "\n") }
        }
    }
}
