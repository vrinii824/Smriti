import 'dart:convert';

import 'package:lifecache_core/lifecache_core.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// On-device SQLite persistence for LifeCache.
///
/// Evidence, reconstructed events, inferred events, graph edges, conflicts, and
/// user overrides live in separate tables — reinforcing the architectural
/// guarantee that EVIDENCE and INFERRED layers are never merged.
class LifeCacheDb {
  static const _dbName = 'lifecache_v1.db';
  static const _dbVersion = 1;

  Database? _db;

  Future<Database> _open() async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    final path = p.join(dir, _dbName);
    _db = await openDatabase(
      path,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE evidence (
            id TEXT PRIMARY KEY,
            json TEXT NOT NULL,
            synthetic INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE events (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            start_iso TEXT NOT NULL,
            end_iso TEXT NOT NULL,
            confidence REAL NOT NULL,
            cancelled INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE inferred_events (
            id TEXT PRIMARY KEY,
            kind TEXT NOT NULL,
            title TEXT NOT NULL,
            start_iso TEXT NOT NULL,
            end_iso TEXT NOT NULL,
            confidence REAL NOT NULL,
            rationale TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE graph_edges (
            from_id TEXT NOT NULL,
            to_id TEXT NOT NULL,
            kind TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE conflicts (
            id TEXT PRIMARY KEY,
            kind TEXT NOT NULL,
            description TEXT NOT NULL,
            resolution TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE overrides (
            conflict_id TEXT PRIMARY KEY,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE app_meta (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  Future<List<Evidence>> loadEvidence() async {
    final db = await _open();
    final rows = await db.query('evidence');
    final out = <Evidence>[];
    for (final r in rows) {
      try {
        out.add(Evidence.fromJson(jsonDecode(r['json'] as String) as Map<String, dynamic>));
      } catch (_) {
        // Skip a single malformed JSON row instead of failing the entire vault load.
      }
    }
    return out;
  }

  Future<Set<String>> loadOverrides() async {
    final db = await _open();
    final rows = await db.query('overrides');
    return {for (final r in rows) r['conflict_id'] as String};
  }

  Future<String?> getMeta(String key) async {
    final db = await _open();
    final rows = await db.query('app_meta', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> setMeta(String key, String value) async {
    final db = await _open();
    await db.insert('app_meta', {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> saveOverride(String conflictId, bool enabled) async {
    final db = await _open();
    if (enabled) {
      await db.insert(
        'overrides',
        {'conflict_id': conflictId, 'created_at': DateTime.now().toUtc().toIso8601String()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      await db.delete('overrides', where: 'conflict_id = ?', whereArgs: [conflictId]);
    }
  }

  Future<void> saveState(List<Evidence> evidence, EngineResult result) async {
    final db = await _open();
    await db.transaction((txn) async {
      await txn.delete('evidence');
      await txn.delete('events');
      await txn.delete('inferred_events');
      await txn.delete('graph_edges');
      await txn.delete('conflicts');

      final batch = txn.batch();
      for (final e in evidence) {
        batch.insert(
          'evidence',
          {
            'id': e.id,
            'json': jsonEncode(e.toJson()),
            'synthetic': e.synthetic ? 1 : 0,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final ev in result.events) {
        batch.insert(
          'events',
          {
            'id': ev.id,
            'title': ev.title,
            'start_iso': ev.start.toIso8601String(),
            'end_iso': ev.end.toIso8601String(),
            'confidence': ev.confidence,
            'cancelled': ev.cancelled ? 1 : 0,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final inf in result.inferred) {
        batch.insert(
          'inferred_events',
          {
            'id': inf.id,
            'kind': inf.kind.name,
            'title': inf.title,
            'start_iso': inf.start.toIso8601String(),
            'end_iso': inf.end.toIso8601String(),
            'confidence': inf.confidence,
            'rationale': inf.rationale,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final edge in result.graph.edges) {
        batch.insert(
          'graph_edges',
          {
            'from_id': edge.from,
            'to_id': edge.to,
            'kind': edge.kind.name,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final c in result.conflicts) {
        batch.insert(
          'conflicts',
          {
            'id': c.id,
            'kind': c.kind.name,
            'description': c.description,
            'resolution': c.resolution,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<Map<String, int>> tableCounts() async {
    final db = await _open();
    Future<int> c(String t) async => Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM $t')) ?? 0;
    return {
      'evidence': await c('evidence'),
      'events': await c('events'),
      'inferred_events': await c('inferred_events'),
      'graph_edges': await c('graph_edges'),
      'conflicts': await c('conflicts'),
      'overrides': await c('overrides'),
    };
  }

  Future<void> clearAll() async {
    final db = await _open();
    await db.transaction((txn) async {
      for (final t in ['evidence', 'events', 'inferred_events', 'graph_edges', 'conflicts', 'overrides']) {
        await txn.delete(t);
      }
    });
    // Reclaim free pages so zero deleted memory plaintext lingers in SQLite pages on disk.
    await db.execute('VACUUM');
  }
}
