import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme.dart';
import '../../providers/auth_providers.dart';
import '../../services/database_service.dart';
import '../../services/sync_service.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLogin = true;
  bool _isLoading = false;
  String? _error;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final auth = ref.read(authProvider);
    final error = _isLogin
        ? await auth.signIn(
            _emailController.text.trim(),
            _passwordController.text,
          )
        : await auth.signUp(
            _emailController.text.trim(),
            _passwordController.text,
            username: _usernameController.text.trim(),
          );

    if (!mounted) return;
    if (error != null) {
      setState(() {
        _isLoading = false;
        _error = error;
      });
      return;
    }
    if (_isLogin) {
      // Keep the spinner running while we reconcile local vs. remote data.
      await _handlePostSignIn();
    } else {
      setState(() {
        _isLoading = false;
        _error = 'Account created! Check your email to confirm.';
      });
    }
  }

  // Runs after a successful sign-in. Decides how to reconcile the local
  // (guest) watchlist with this account's remote watchlist.
  Future<void> _handlePostSignIn() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) {
      setState(() {
        _isLoading = false;
        _error = 'Sign in failed. Please try again.';
      });
      return;
    }

    final db = DatabaseService.instance;

    // No local items to reconcile — just load this account's remote watchlist.
    if (!db.hasEntries) {
      try {
        await SyncService().loadRemoteIntoHive(uid);
      } catch (_) {
        // Remote load failed; still signed in and dual-writes will keep syncing.
      }
      if (!mounted) return;
      Navigator.pop(context);
      return;
    }

    // Local (guest) items exist — ask whether to import or discard them.
    final keep = await _showImportDialog(db.entryCount);
    if (!mounted) return;
    if (keep == null) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      if (keep) {
        await SyncService().importLocalThenLoad(uid);
      } else {
        await SyncService().discardLocalThenLoad(uid);
      }
    } catch (_) {
      // Import upload failed: local Hive is untouched, so the user can retry.
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Could not sync your watchlist. Please try again.';
      });
      return;
    }
    if (!mounted) return;
    Navigator.pop(context);
  }

  Future<bool?> _showImportDialog(int count) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Import your local watchlist?'),
        content: Text(
          'You have $count item${count == 1 ? '' : 's'} saved locally. '
          'Add them to your account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('No, discard'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes, import them'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.amoledBlack,
      appBar: AppBar(title: const Text('WatchLog')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isLogin ? 'Sign in' : 'Sign up',
                  style: TextStyle(
                    color: AppTheme.accentRed,
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'to sync across devices',
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                ),
                const SizedBox(height: 24),
                if (!_isLogin) ...[
                  // ...[] unpacks the list elements to parent without it you would need to two if statements
                  TextFormField(
                    controller: _usernameController,
                    decoration: const InputDecoration(
                      hintText: 'Username',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return "Username can't be empty";
                      }
                      if (v.trim().length < 3) return 'Min 3 characters';
                      if (v.length > 12) return 'Max 12 characters';
                      if (v.contains(' ')) return 'No spaces allowed';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  controller: _emailController,
                  decoration: const InputDecoration(
                    hintText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) => v == null || !v.contains('@')
                      ? 'Enter a valid email'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordController,
                  decoration: const InputDecoration(
                    hintText: 'Password',
                    prefixIcon: Icon(Icons.lock_outlined),
                  ),
                  obscureText: true,
                  validator: (v) =>
                      v == null || v.length < 6 ? 'Min 6 characters' : null,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: _error!.contains('created')
                          ? Colors.green
                          : AppTheme.accentRed,
                      fontSize: 13,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _submit,
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(_isLogin ? 'Sign In' : 'Create Account'),
                  ),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => setState(() {
                    _isLogin = !_isLogin;
                    _error = null;
                  }),
                  child: Text(
                    _isLogin
                        ? "Don't have an account? Sign Up"
                        : 'Already have an account? Sign In',
                  ),
                ),
                TextButton(
                  onPressed: _isLoading ? null : () => Navigator.pop(context),
                  child: const Text(
                    'skip for now',
                    style: TextStyle(
                      color: Colors.grey,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
