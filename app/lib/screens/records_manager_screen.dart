import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';

/// Compulsory Feature #4 — Complete Records Management:
/// Add, Edit, Delete individual records, Validated JSON Import (up to 500 rows
/// with itemized per-row error report), Export JSON, Reset Demo, or Clear All.
class RecordsManagerScreen extends StatefulWidget {
  const RecordsManagerScreen({super.key});

  @override
  State<RecordsManagerScreen> createState() => _RecordsManagerScreenState();
}

class _RecordsManagerScreenState extends State<RecordsManagerScreen> {
  String _query = '';
  SourceType? _typeFilter;

  String _formatStamp(DateTime utc, Duration offset) {
    final l = utc.add(offset);
    const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${l.day} ${mo[l.month - 1]} · ${hhmm(l)}';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final cs = Theme.of(context).colorScheme;
    final offset = state.config.utcOffset;

    final records = state.activeEvidence.where((e) {
      if (_typeFilter != null && e.type != _typeFilter) return false;
      if (_query.trim().isNotEmpty) {
        final q = _query.toLowerCase();
        return e.text.toLowerCase().contains(q) ||
            (e.placeName?.toLowerCase().contains(q) ?? false) ||
            e.type.name.toLowerCase().contains(q);
      }
      return true;
    }).toList()
      ..sort((a, b) => b.tStart.compareTo(a.tStart));

    return Scaffold(
      appBar: AppBar(
        title: Text('Records (${state.activeEvidence.length})'),
        actions: [
          IconButton(
            tooltip: 'Import JSON (up to 500)',
            icon: const Icon(Icons.upload_file_rounded),
            onPressed: () => _showJsonImportSheet(context, state),
          ),
          IconButton(
            tooltip: 'Export Records JSON',
            icon: const Icon(Icons.download_rounded),
            onPressed: () async {
              final json = state.exportRecordsJson();
              await Clipboard.setData(ClipboardData(text: json));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Exported ${state.activeEvidence.length} records JSON to clipboard!'),
                    action: SnackBarAction(
                      label: 'Share',
                      onPressed: () => state.signals.shareText('Smriti Records JSON', json),
                    ),
                  ),
                );
              }
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'records_add_fab',
        onPressed: () => _showAddOrEditDialog(context, state),
        backgroundColor: HelixTokens.accent,
        foregroundColor: HelixTokens.bgVoid,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Record', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                // Quick Management Action Bar (JSON Import · Export · Reset Demo · Clear All)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 36)),
                        onPressed: () => _showJsonImportSheet(context, state),
                        icon: const Icon(Icons.upload_file_rounded, size: 16),
                        label: const Text('JSON Import (≤500)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36)),
                        onPressed: () async {
                          await state.loadPresentationStory(keepReal: true);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Demo story reset cleanly.')),
                            );
                          }
                        },
                        icon: const Icon(Icons.restart_alt_rounded, size: 16),
                        label: const Text('Reset Demo', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          foregroundColor: HelixTokens.conflict,
                        ),
                        onPressed: () => _confirmClearAll(context, state),
                        icon: const Icon(Icons.delete_sweep_rounded, size: 16),
                        label: const Text('Clear All', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 44,
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: const InputDecoration(
                      hintText: 'Search records by text, place, or type...',
                      prefixIcon: Icon(Icons.search_rounded, size: 18),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('All', style: TextStyle(fontSize: 11.5)),
                        selected: _typeFilter == null,
                        onSelected: (_) => setState(() => _typeFilter = null),
                      ),
                      for (final t in SourceType.values) ...[
                        const SizedBox(width: 6),
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(t.name, style: const TextStyle(fontSize: 11.5)),
                          selected: _typeFilter == t,
                          onSelected: (_) => setState(() => _typeFilter = _typeFilter == t ? null : t),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: records.isEmpty
                ? Center(
                    child: Text(
                      'No matching records. Tap + Add Record or JSON Import.',
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
                    itemCount: records.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final rec = records[i];
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: HelixTokens.accent.withValues(alpha: 0.14),
                            child: Icon(_iconFor(rec.type), size: 18, color: HelixTokens.accent),
                          ),
                          title: Text(
                            rec.text.isEmpty ? rec.type.name : rec.text,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${_formatStamp(rec.tStart, offset)} · ${rec.type.name}'
                            '${rec.placeName != null ? ' · ${rec.placeName}' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Edit record',
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                onPressed: () => _showAddOrEditDialog(context, state, existing: rec),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Delete record',
                                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: HelixTokens.conflict),
                                onPressed: () async {
                                  HapticFeedback.selectionClick();
                                  await state.deleteRecord(rec.id);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Record deleted.')),
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddOrEditDialog(BuildContext context, LifeCacheProvider state, {Evidence? existing}) async {
    final textCtrl = TextEditingController(text: existing?.text ?? '');
    final placeCtrl = TextEditingController(text: existing?.placeName ?? '');
    var selectedType = existing?.type ?? SourceType.message;
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setModal) => SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    existing == null ? 'Add Record' : 'Edit Record',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 12),
                  if (existing == null) ...[
                    DropdownButtonFormField<SourceType>(
                      initialValue: selectedType,
                      decoration: const InputDecoration(labelText: 'Record Type'),
                      items: [
                        for (final t in SourceType.values)
                          DropdownMenuItem(value: t, child: Text(t.name)),
                      ],
                      onChanged: (v) {
                        if (v != null) setModal(() => selectedType = v);
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: textCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'What happened / Record text'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: placeCtrl,
                    decoration: const InputDecoration(labelText: 'Place (optional)'),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () async {
                      if (textCtrl.text.trim().isEmpty) return;
                      if (existing == null) {
                        await state.addManualMemory(
                          text: textCtrl.text.trim(),
                          type: selectedType,
                          placeName: placeCtrl.text.trim().isEmpty ? null : placeCtrl.text.trim(),
                        );
                      } else {
                        await state.updateRecord(
                          id: existing.id,
                          text: textCtrl.text.trim(),
                          placeName: placeCtrl.text.trim(),
                        );
                      }
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    child: Text(existing == null ? 'Save Record' : 'Save Changes'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } finally {
      textCtrl.dispose();
      placeCtrl.dispose();
    }
  }

  Future<void> _showJsonImportSheet(BuildContext context, LifeCacheProvider state) async {
    final jsonCtrl = TextEditingController();
    JsonImportReport? report;
    const sampleJson = '''[
  {"type": "location", "tStart": "2026-12-06T09:00:00Z", "placeName": "Connaught Place, Delhi", "lat": 28.6315, "lon": 77.2167, "text": "Morning coffee stop"},
  {"type": "message", "tStart": "2026-12-06T11:30:00Z", "placeName": "Campus Lab", "text": "Submitted final hackathon build"},
  {"type": "invalidType", "tStart": "bad-date", "text": "Demo invalid row to show validation report"}
]''';

    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setModal) => SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Validated JSON Import (Up to 500 Records)',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Valid rows are imported immediately; malformed rows are reported line-by-line.',
                    style: TextStyle(fontSize: 12.5, color: Theme.of(ctx).colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await state.signals.pickJsonText();
                            if (picked != null) setModal(() => jsonCtrl.text = picked);
                          },
                          icon: const Icon(Icons.folder_open_rounded, size: 17),
                          label: const Text('Pick .json File', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => setModal(() => jsonCtrl.text = sampleJson),
                          icon: const Icon(Icons.auto_fix_high_rounded, size: 17),
                          label: const Text('Sample JSON', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: jsonCtrl,
                    maxLines: 6,
                    style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                    decoration: const InputDecoration(
                      hintText: 'Paste JSON array of records (max 500)...',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () async {
                      final r = await state.importRecordsJson(jsonCtrl.text);
                      setModal(() => report = r);
                    },
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                    label: const Text('Validate & Import'),
                  ),
                  if (report != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: (report!.fatalError != null ? HelixTokens.conflict : HelixTokens.evidence)
                            .withValues(alpha: 0.12),
                        border: Border.all(
                          color: (report!.fatalError != null ? HelixTokens.conflict : HelixTokens.evidence)
                              .withValues(alpha: 0.45),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            report!.fatalError != null
                                ? 'Import Failed'
                                : 'Validation Report: ${report!.importedCount}/${report!.totalRows} Imported · ${report!.errors.length} Rejected',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                          ),
                          if (report!.fatalError != null) ...[
                            const SizedBox(height: 4),
                            Text(report!.fatalError!, style: const TextStyle(fontSize: 12, color: HelixTokens.conflict)),
                          ],
                          for (final err in report!.errors.take(8)) ...[
                            const SizedBox(height: 4),
                            Text(
                              '• Row #${err.rowNumber}: ${err.reason}',
                              style: const TextStyle(fontSize: 11.8, color: HelixTokens.conflict),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    } finally {
      jsonCtrl.dispose();
    }
  }

  Future<void> _confirmClearAll(BuildContext context, LifeCacheProvider state) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear All Records?'),
        content: const Text('Deletes every local record, voice clip, and document permanently from this phone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: HelixTokens.conflict),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await state.clearAllData();
      if (context.mounted) Navigator.of(context).pop();
    }
  }

  IconData _iconFor(SourceType t) => switch (t) {
        SourceType.photo => Icons.photo_camera_rounded,
        SourceType.screenshot => Icons.screenshot_rounded,
        SourceType.calendar => Icons.event_rounded,
        SourceType.message => Icons.chat_bubble_rounded,
        SourceType.appActivity => Icons.apps_rounded,
        SourceType.location => Icons.place_rounded,
        SourceType.voiceNote => Icons.mic_rounded,
        SourceType.document => Icons.description_rounded,
      };
}
