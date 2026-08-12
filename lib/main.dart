import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/supabase/supabase_bootstrap.dart';
import 'core/supabase/supabase_config.dart';
import 'core/theme/app_theme.dart';
import 'data/local_store.dart';
import 'navigation/app_router.dart';
import 'providers/app_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await initSupabaseIfConfigured();

  final store = await LocalStore.create();
  // Seed mock data only in local-only mode (no Supabase credentials).
  // Cloud accounts start empty and may one-time-import existing local data.
  if (!SupabaseConfig.isConfigured) {
    await store.loadOrSeed();
  }

  runApp(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
      ],
      child: const RevizioApp(),
    ),
  );
}

class RevizioApp extends ConsumerWidget {
  const RevizioApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    ref.listen(appStateProvider, (previous, next) {
      final messenger = scaffoldMessengerKey.currentState;
      if (messenger == null) return;

      if (next.errorMessage != null &&
          next.errorMessage != previous?.errorMessage) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            behavior: SnackBarBehavior.floating,
          ),
        );
        ref.read(appStateProvider.notifier).clearError();
      }

      if (next.migrationMessage != null &&
          next.migrationMessage != previous?.migrationMessage) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(next.migrationMessage!),
            behavior: SnackBarBehavior.floating,
          ),
        );
        ref.read(appStateProvider.notifier).clearMigrationMessage();
      }
    });

    return MaterialApp.router(
      title: 'Revizio',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      scaffoldMessengerKey: scaffoldMessengerKey,
      routerConfig: router,
    );
  }
}

final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();
