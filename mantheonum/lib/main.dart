import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/adaptive_shell.dart';
import 'app/theme.dart';
import 'data/remote/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Only initializes Supabase when build-time public env vars are provided.
  // Otherwise the app runs cleanly in offline local-first mode.
  if (SupabaseConfig.isConfigured) {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.anonKey,
    );
  }

  runApp(const ProviderScope(child: MantheonumApp()));
}

class MantheonumApp extends StatelessWidget {
  const MantheonumApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MANTHEONUM',
      debugShowCheckedModeBanner: false,
      theme: MantheonumTheme.buildDarkTheme(),
      home: const AdaptiveShell(),
    );
  }
}
