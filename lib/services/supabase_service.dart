import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/watch_entry.dart';

class SupabaseService {
  static SupabaseService? _instance;
  factory SupabaseService() => _instance ??= SupabaseService._();
  SupabaseService._();

  SupabaseClient get _client => Supabase.instance.client;

  String? get userId => _client.auth.currentUser?.id;
  bool get isLoggedIn => _client.auth.currentUser != null;

  Future<List<WatchEntry>> fetchEntries() async {
    final uid = userId;
    if (uid == null) return [];
    try {
      final response = await _client
          .from('watch_entries')
          .select()
          .eq('user_id', uid);
      return (response as List)
          .map((json) => WatchEntry.fromSupabase(json as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> upsertEntry(WatchEntry entry) async {
    final uid = userId;
    if (uid == null) return;
    try {
      await _client
          .from('watch_entries')
          .upsert(entry.toSupabase(uid), onConflict: 'user_id,tmdb_id');
    } catch (_) {}
  }

  Future<void> deleteEntry(String tmdbId) async {
    final uid = userId;
    if (uid == null) return;
    try {
      await _client
          .from('watch_entries')
          .delete()
          .eq('user_id', uid)
          .eq('tmdb_id', tmdbId);
    } catch (_) {}
  }

  Future<void> upsertAll(List<WatchEntry> entries) async {
    final uid = userId;
    if (uid == null || entries.isEmpty) return;
    try {
      final data = entries.map((e) => e.toSupabase(uid)).toList();
      await _client
          .from('watch_entries')
          .upsert(data, onConflict: 'user_id,tmdb_id');
    } catch (_) {}
  }

  // Like upsertAll but rethrows on failure so the migration flow can detect
  // it and leave local Hive data untouched. Requires an active session.
  Future<void> upsertAllStrict(List<WatchEntry> entries) async {
    final uid = userId;
    if (uid == null) throw StateError('Not signed in');
    if (entries.isEmpty) return;
    final data = entries.map((e) => e.toSupabase(uid)).toList();
    await _client
        .from('watch_entries')
        .upsert(data, onConflict: 'user_id,tmdb_id');
  }
}
