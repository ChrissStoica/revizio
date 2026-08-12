import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/supabase/supabase_bootstrap.dart';
import 'core/theme/app_theme.dart';
import 'data/local_store.dart';
import 'navigation/app_router.dart';
import 'providers/app_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Optional: initializes only when SUPABASE_URL + SUPABASE_ANON_KEY are set.
  await initSupabaseIfConfigured();

  // Local MVP persistence remains the active data source for now.
  final store = await LocalStore.create();
  await store.loadOrSeed();

  runApp(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
      ],
      child: const RevizioApp(),
    ),
  );
}

class RevizioApp extends StatelessWidget {
  const RevizioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Revizio',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: appRouter,
    );
  }
}
