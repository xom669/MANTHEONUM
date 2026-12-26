import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/adaptive_shell.dart';
import 'app/theme.dart';
import 'data/remote/supabase_config.dart';
import 'features/auth/auth_screen.dart';

/// Cached Supabase session tokens, stored per-device in encrypted platform
/// storage (macOS Keychain, Windows Credential Locker, Android Keystore)
/// instead of plain-text SharedPreferences/UserDefaults.
const String _kAccessTokenKey = 'supabase_access_token';
const String _kRefreshTokenKey = 'supabase_refresh_token';

class MantheonumApp extends ConsumerStatefulWidget {
  const MantheonumApp({super.key});

  @override
  ConsumerState<MantheonumApp> createState() => _MantheonumAppState();
}

class _MantheonumAppState extends ConsumerState<MantheonumApp> {
  bool _restoring = true;
  bool _haveSession = false;
  StreamSubscription<AuthState>? _authSub;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  @override
  void initState() {
    super.initState();
    _restoreOrBoot();
  }

  Future<void> _restoreOrBoot() async {
    if (!SupabaseConfig.isConfigured) {
      // Build-time public Supabase env vars missing -> local-first offline mode.
      if (mounted) setState(() {
        _restoring = false;
        _haveSession = false;
      });
      return;
    }

    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.anonKey,
    );

    // Restore cached session from secure storage so the app reopens signed in.
    try {
      final accessToken = await _storage.read(key: _kAccessTokenKey);
      final refreshToken = await _storage.read(key: _kRefreshTokenKey);
      if (accessToken != null && refreshToken != null) {
        await Supabase.instance.client.auth.setSession(refreshToken, accessToken: accessToken);
      }
    } catch (_) {
      // Offline device, or cached session rejected by the server: fall back to
      // local-first mode using the cached Drift SQLite database.
    }

    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((event) async {
      final session = event.session;
      if (session != null) {
        await _storage.write(key: _kAccessTokenKey, value: session.accessToken);
        if (session.refreshToken != null && mounted) {
          await _storage.write(key: _kRefreshTokenKey, value: session.refreshToken!);
        }
      } else {
        await _storage.delete(key: _kAccessTokenKey);
        await _storage.delete(key: _kRefreshTokenKey);
      }
      if (!mounted) return;
      setState(() => _haveSession = session != null);
    });

    if (mounted) {
      setState(() {
        _restoring = false;
        _haveSession = Supabase.instance.client.auth.currentUser != null;
      });
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showAuth = SupabaseConfig.isConfigured && !_haveSession;

    return MaterialApp(
      title: 'MANTHEONUM',
      debugShowCheckedModeBanner: false,
      theme: MantheonumTheme.buildDarkTheme(),
      home: _restoring
          ? const Center(child: CircularProgressIndicator())
          : showAuth
              ? AuthScreen(onContinueLocal: () => setState(() => _haveSession = true))
              : const AdaptiveShell(),
    );
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MantheonumApp()));
}
