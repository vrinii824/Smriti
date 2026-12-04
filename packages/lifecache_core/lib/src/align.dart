/// Step 1 — Normalization & temporal alignment.
///
/// Every source is already mapped to [Evidence] by its adapter (synthetic
/// generator, MediaStore adapter, calendar adapter). This step fixes clocks:
///  * `localNaive` timestamps (EXIF DateTimeOriginal has no timezone) are
///    shifted by the device UTC offset and get a wider uncertainty window.
///  * tEnd is never before tStart.
///  * Output is sorted by time — the "aligned" stream every later step uses.
library;

import 'models.dart';

class AlignmentNote {
  final String evidenceId;
  final String note;
  const AlignmentNote(this.evidenceId, this.note);
}

class AlignedEvidence {
  final List<Evidence> items;
  final List<AlignmentNote> notes;
  const AlignedEvidence(this.items, this.notes);
}

AlignedEvidence alignEvidence(List<Evidence> raw, EngineConfig cfg) {
  final out = <Evidence>[];
  final notes = <AlignmentNote>[];
  for (final e in raw) {
    var x = e;
    if (e.provenance.clock == ClockKind.localNaive) {
      // Naive wall-clock time was stored as if it were UTC: subtract the offset.
      x = x.copyWith(
        tStart: e.tStart.subtract(cfg.utcOffset),
        tEnd: e.tEnd.subtract(cfg.utcOffset),
        tUncertainty: e.tUncertainty + cfg.localNaiveUncertainty,
      );
      notes.add(AlignmentNote(e.id,
          'Timestamp had no timezone (EXIF-style); converted using UTC${_fmtOffset(cfg.utcOffset)} '
          'and uncertainty widened by ${cfg.localNaiveUncertainty.inMinutes} min.'));
    }
    if (x.tEnd.isBefore(x.tStart)) {
      x = x.copyWith(tEnd: x.tStart);
      notes.add(AlignmentNote(e.id, 'End time was before start time; clamped.'));
    }
    out.add(x);
  }
  out.sort(compareEvidence);
  return AlignedEvidence(out, notes);
}

int compareEvidence(Evidence a, Evidence b) {
  final c = a.tStart.compareTo(b.tStart);
  return c != 0 ? c : a.id.compareTo(b.id);
}

String _fmtOffset(Duration d) {
  final sign = d.isNegative ? '-' : '+';
  final m = d.inMinutes.abs();
  return '$sign${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
}
