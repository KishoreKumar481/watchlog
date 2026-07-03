import 'dart:async';
import '../models/watch_entry.dart';
import 'database_service.dart';
import 'supabase_service.dart';

class SyncService {
  static SyncService? _instance;
  factory SyncService() => _instance ??= SyncService._();
  SyncService._();

  final SupabaseService _supabase = SupabaseService();

  Future<void> syncOnLogin() async {
    final remoteEntries = await _supabase.fetchEntries();
    final localEntries = DatabaseService.instance.getAll();

    final merged = <String, WatchEntry>{};
    for (final entry in localEntries) {
      merged[entry.tmdbId] = entry;
    }

    for (final entry in remoteEntries) {
      final existing = merged[entry.tmdbId];
      if (existing == null || entry.lastUpdated.isAfter(existing.lastUpdated)) {
        merged[entry.tmdbId] = entry;
      }
    }

    final box = DatabaseService.instance.box;
    await box.clear();
    for (final entry in merged.values) {
      entry.userId = _supabase.userId;
      await box.add(entry);
    }

    final toUpload = <WatchEntry>[];
    for (final entry in merged.values) {
      final remoteMatch = remoteEntries
          .where((e) => e.tmdbId == entry.tmdbId)
          .firstOrNull;
      if (remoteMatch == null ||
          entry.lastUpdated.isAfter(remoteMatch.lastUpdated)) {
        toUpload.add(entry);
      }
    }
    if (toUpload.isNotEmpty) {
      await _supabase.upsertAll(toUpload);
    }
  }

  Future<void> pushAddOrUpdate(WatchEntry entry) async {
    if (!_supabase.isLoggedIn) return;
    await _supabase.upsertEntry(entry);
  }

  Future<void> pushDelete(String tmdbId) async {
    if (!_supabase.isLoggedIn) return;
    await _supabase.deleteEntry(tmdbId);
  }
}
