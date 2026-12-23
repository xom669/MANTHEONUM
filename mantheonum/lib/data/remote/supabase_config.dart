/// Build-time Supabase configuration.
/// Only the public anon key is ever shipped in the client; Row-Level Security
/// (`user_id = auth.uid()`) protects all rows and Storage paths.
class SupabaseConfig {
  SupabaseConfig._();

  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const String storageBucket = 'mantheonum-files';

  static bool get isConfigured => url.trim().isNotEmpty && anonKey.trim().isNotEmpty;
}
