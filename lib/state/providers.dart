import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config.dart';
import '../data/auth_repository.dart';
import '../data/hangout_repository.dart';
import '../data/supabase_auth_repository.dart';
import '../data/supabase_hangout_repository.dart';

/// App-level compile-time configuration.
final appConfigProvider = Provider<AppConfig>((ref) {
  return const AppConfig.fromEnvironment();
});

/// Active Supabase client (only accessed after [AppConfig.isConfigured] passes).
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

/// Authentication repository backed by Supabase Auth.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return SupabaseAuthRepository(ref.watch(supabaseClientProvider));
});

/// Primary hangout repository implementation backed by Supabase.
final hangoutRepositoryProvider = Provider<HangoutRepository>((ref) {
  return SupabaseHangoutRepository(ref.watch(supabaseClientProvider));
});
