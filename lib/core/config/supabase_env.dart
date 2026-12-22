/// Build-time Supabase configuration.
///
/// Supply it with `--dart-define-from-file=.env.json` (keys: SUPABASE_URL and
/// SUPABASE_PUBLISHABLE_KEY, or SUPABASE_ANON_KEY). Empty means demo mode on
/// the in-memory backend.
abstract final class SupabaseEnv {
  static const String url = String.fromEnvironment('SUPABASE_URL');

  static const String key = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
  );

  static const bool configured = url != '' && key != '';
}
