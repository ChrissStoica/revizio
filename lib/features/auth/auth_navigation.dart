import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../navigation/app_router.dart';
import '../../providers/auth_providers.dart';

/// After login/register: sync auth providers, refresh GoRouter, then navigate.
Future<void> completeAuthNavigation(WidgetRef ref, BuildContext context) async {
  ref.read(authTickProvider.notifier).ping();
  ref.invalidate(currentProfileProvider);
  ref.invalidate(currentCompanyProvider);

  // Let Riverpod notify listeners before GoRouter evaluates redirects.
  await Future<void>.delayed(Duration.zero);
  await WidgetsBinding.instance.endOfFrame;

  if (!context.mounted) return;

  ref.read(appRouterProvider).refresh();
  context.go('/');
}
