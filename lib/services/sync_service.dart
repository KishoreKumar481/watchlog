import '../models/watch_entry.dart';
import 'database_service.dart';
import 'supabase_service.dart';

class SyncService {
  static SyncService? _instance;
  factory SyncService() => _instance ??= SyncService._();
  SyncService._();

  final SupabaseService _supabase = SupabaseService();

  // Pull the account's remote watchlist and make it the local source of truth.
  // Clears the local box first, so any local-only entries are dropped.
  Future<void> loadRemoteIntoHive(String uid) async {
    final remoteEntries = await _supabase.fetchEntries();
    await DatabaseService.instance.replaceWith(remoteEntries, uid);
  }

  // "Keep" path: upload all local (guest) entries to this account first, then
  // load the full remote list. Upload runs before any local mutation, so if it
  // throws the local Hive data is left intact and the caller can retry.
  Future<void> importLocalThenLoad(String uid) async {
    final local = DatabaseService.instance.getAll();
    await _supabase.upsertAllStrict(local);
    await loadRemoteIntoHive(uid);
  }

  // "Discard" path: drop local entries, load this account's remote list fresh.
  Future<void> discardLocalThenLoad(String uid) async {
    await loadRemoteIntoHive(uid);
  }

  // On sign-out, wipe the local watchlist cache so the next account starts
  // clean (strict isolation). The IMDB rating cache is left untouched.
  Future<void> onSignOut() async {
    await DatabaseService.instance.clearAll();
  }

  // Dual-write helpers used while signed in. No-op when logged out.
  Future<void> pushAddOrUpdate(WatchEntry entry) async {
    if (!_supabase.isLoggedIn) return;
    await _supabase.upsertEntry(entry);
  }

  Future<void> pushDelete(String tmdbId) async {
    if (!_supabase.isLoggedIn) return;
    await _supabase.deleteEntry(tmdbId);
  }
}
