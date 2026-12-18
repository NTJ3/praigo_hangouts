import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const config = AppConfig.fromEnvironment();
  final urlHost = Uri.tryParse(config.supabaseUrl.trim())?.host ?? '';
  debugPrint(
    'Supabase config: urlNonEmpty=${config.supabaseUrl.trim().isNotEmpty} '
    '(len=${config.supabaseUrl.length}, host=$urlHost), '
    'keyNonEmpty=${config.supabaseKey.trim().isNotEmpty} '
    '(len=${config.supabaseKey.length})',
  );

  if (config.isConfigured) {
    await Supabase.initialize(
      url: config.supabaseUrl,
      publishableKey: config.supabaseKey,
    );
  }

  runApp(const ProviderScope(child: PraigoApp()));
}
