import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../data/remote/supabase_config.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.onContinueLocal});
  final VoidCallback onContinueLocal;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

enum _AuthMode { signIn, signUp, reset }

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  _AuthMode _mode = _AuthMode.signIn;
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _configured => SupabaseConfig.isConfigured;

  String? _validate() {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) return 'Enter a valid email address.';
    if (_mode != _AuthMode.reset && _password.text.isEmpty) {
      return 'Enter a password.';
    }
    if (_mode == _AuthMode.signUp && _password.text.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_configured) {
      setState(() => _error = 'Supabase not configured at build time — continue offline for now.');
      return;
    }
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      switch (_mode) {
        case _AuthMode.signIn:
          await Supabase.instance.client.auth.signInWithPassword(
            email: _email.text.trim(),
            password: _password.text,
          );
          if (mounted) widget.onContinueLocal();
        case _AuthMode.signUp:
          await Supabase.instance.client.auth.signUp(
            email: _email.text.trim(),
            password: _password.text,
          );
          if (mounted) {
            setState(() => _error =
                'Account created. Check your email to confirm it (if confirmation is enabled), then sign in.');
          }
        case _AuthMode.reset:
          await Supabase.instance.client.auth.resetPasswordForEmail(_email.text.trim());
          if (mounted) {
            setState(() => _error = 'Password reset email sent if an account exists for this address.');
          }
      }
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isReset = _mode == _AuthMode.reset;
    final isSignUp = _mode == _AuthMode.signUp;

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('MANTHEONUM', style: MantheonumTheme.displayTitle(32)),
                const SizedBox(height: 8),
                Text(
                  isReset ? 'Reset password' : (isSignUp ? 'Create account' : 'Sign in'),
                  style: const TextStyle(color: MantheonumColors.textSecondary, fontSize: 14),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(hintText: 'Email'),
                ),
                const SizedBox(height: 10),
                if (!isReset) ...[
                  TextField(
                    controller: _password,
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(hintText: 'Password'),
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 10),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: const TextStyle(color: MantheonumColors.error, fontSize: 12)),
                  const SizedBox(height: 10),
                ],
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: MantheonumColors.coral),
                  onPressed: _loading ? null : _submit,
                  child: Text(_loading
                      ? 'Working...'
                      : isReset
                          ? 'Send reset email'
                          : isSignUp
                              ? 'Create account'
                              : 'Sign in'),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (!isReset)
                      TextButton(
                        onPressed: _loading ? null : () => setState(() => _mode = _AuthMode.signUp),
                        child: const Text('Create account'),
                      ),
                    if (!isReset)
                      const Text('   •   ', style: TextStyle(color: MantheonumColors.textMuted)),
                    if (!isReset)
                      TextButton(
                        onPressed: _loading ? null : () => setState(() => _mode = _AuthMode.reset),
                        child: const Text('Forgot password?'),
                      ),
                    if (isReset)
                      TextButton(
                        onPressed: _loading ? null : () => setState(() => _mode = _AuthMode.signIn),
                        child: const Text('Back to sign in'),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                TextButton(
                  onPressed: _loading ? null : widget.onContinueLocal,
                  child: const Text('Continue offline (local-first)'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
