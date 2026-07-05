import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/notifications/fcm_registrar.dart';
import 'core/router/router.dart';
import 'core/supabase/client.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: SupabaseConfig.url,
    anonKey: SupabaseConfig.anonKey,
  );
  // Firebase is optional in local-dev — swallow init errors so devs without
  // google-services.json can still run the app.
  try {
    await Firebase.initializeApp();
  } catch (_) {}
  runApp(const ProviderScope(child: CivicConnectApp()));
}

class CivicConnectApp extends ConsumerWidget {
  const CivicConnectApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(fcmLifecycleProvider);
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'CivicConnect',
      theme: AppTheme.light,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}
