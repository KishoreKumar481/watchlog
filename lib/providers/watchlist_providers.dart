import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/watch_entry.dart';
import '../services/database_service.dart';
import '../services/sync_service.dart';

final databaseBoxProvider = Provider<Box<WatchEntry>>((ref) {
  return DatabaseService.instance.box;
});

final watchlistProvider = NotifierProvider<WatchlistNotifier, List<WatchEntry>>(
  WatchlistNotifier.new,
);

class WatchlistNotifier extends Notifier<List<WatchEntry>> {
  @override
  List<WatchEntry> build() {
    final box = ref.watch(databaseBoxProvider);
    box.listenable().addListener(_onChange);
    ref.onDispose(() => box.listenable().removeListener(_onChange));
    return box.values.toList();
  }

  void _onChange() {
    final box = ref.read(databaseBoxProvider);
    state = box.values.toList();
  }

  WatchEntry? getByTmdbId(String tmdbId) {
    try {
      return state.firstWhere((e) => e.tmdbId == tmdbId);
    } catch (_) {
      return null;
    }
  }

  Future<void> addOrUpdate(WatchEntry entry) async {
    await DatabaseService.instance.addOrUpdate(entry);
    unawaited(SyncService().pushAddOrUpdate(entry));
  }

  Future<void> delete(WatchEntry entry) async {
    await DatabaseService.instance.delete(entry);
    unawaited(SyncService().pushDelete(entry.tmdbId));
  }

  Future<void> deleteByTmdbId(String tmdbId) async {
    await DatabaseService.instance.deleteByTmdbId(tmdbId);
    unawaited(SyncService().pushDelete(tmdbId));
  }

  Future<void> updateStatus(WatchEntry entry, String newStatus) async {
    await DatabaseService.instance.updateStatus(entry.tmdbId, newStatus);
    final updated = DatabaseService.instance.getByTmdbId(entry.tmdbId);
    if (updated != null) {
      unawaited(SyncService().pushAddOrUpdate(updated));
    }
  }

  Future<void> markEpisodeWatched(
    String tmdbId,
    int season,
    int episode,
    bool watched,
  ) async {
    await DatabaseService.instance.markEpisodeWatched(
      tmdbId,
      season,
      episode,
      watched,
    );
    final updated = DatabaseService.instance.getByTmdbId(tmdbId);
    if (updated != null) {
      unawaited(SyncService().pushAddOrUpdate(updated));
    }
  }
}
