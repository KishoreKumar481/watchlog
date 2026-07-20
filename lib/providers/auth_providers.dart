import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/sync_service.dart';

final authStateProvider = StreamProvider<User?>((ref) {
  return Supabase.instance.client.auth.onAuthStateChange.map(
    (event) => event.session?.user,
  );
});

final authProvider = Provider<AuthNotifier>((ref) => AuthNotifier(ref));

class AuthNotifier {
  final Ref ref;
  AuthNotifier(this.ref);

  // Authenticates only. Post-sign-in sync (migration prompt / remote load) is
  // orchestrated by AuthScreen so failures surface and can be retried.
  Future<String?> signIn(String email, String password) async {
    try {
      await Supabase.instance.client.auth.signInWithPassword(
        email: email,
        password: password,
      );
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> signUp(String email, String password, {String? username}) async {
    try {
      await Supabase.instance.client.auth.signUp(
        email: email,
        password: password,
        data: username != null ? {'username': username} : null,
      );
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  // Clear the local watchlist cache first (strict account isolation), then end
  // the Supabase session, returning the app to guest mode.
  Future<void> signOut() async {
    await SyncService().onSignOut();
    await Supabase.instance.client.auth.signOut();
  }
}
