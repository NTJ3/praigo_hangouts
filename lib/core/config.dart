/// Compile-time environment configuration passed via `--dart-define-from-file=env.json`.
class AppConfig {
  const AppConfig({
    required this.supabaseUrl,
    required this.supabaseKey,
  });

  /// Loads configuration from compile-time `--dart-define` values.
  const AppConfig.fromEnvironment()
      : supabaseUrl = const String.fromEnvironment('SUPABASE_URL'),
        supabaseKey = const String.fromEnvironment('SUPABASE_KEY');

  final String supabaseUrl;
  final String supabaseKey;

  bool get isConfigured =>
      supabaseUrl.trim().isNotEmpty && supabaseKey.trim().isNotEmpty;
}
