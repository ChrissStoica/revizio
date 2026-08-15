import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_config.dart';
import '../data/auth_repository.dart';
import '../models/company.dart';
import '../models/user_profile.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository();
});

/// True when cloud Auth is available (credentials were provided at build time).
final supabaseConfiguredProvider = Provider<bool>((ref) {
  return SupabaseConfig.isConfigured;
});

/// Bumps when Supabase auth session changes so dependents rebuild.
final authTickProvider = NotifierProvider<AuthTickNotifier, int>(
  AuthTickNotifier.new,
);

class AuthTickNotifier extends Notifier<int> {
  @override
  int build() {
    final repo = ref.watch(authRepositoryProvider);
    if (!repo.isCloudEnabled) return 0;

    final sub = repo.authStateChanges().listen((_) {
      state++;
    });
    ref.onDispose(sub.cancel);
    return 0;
  }

  void ping() => state++;
}

/// Notifies GoRouter when the Supabase session changes.
final authRefreshProvider = Provider<ValueNotifier<int>>((ref) {
  final notifier = ValueNotifier<int>(0);
  ref.listen<int>(authTickProvider, (_, next) {
    notifier.value = next;
  });
  ref.onDispose(notifier.dispose);
  return notifier;
});

final authSessionProvider = Provider<Session?>((ref) {
  ref.watch(authTickProvider);
  return ref.watch(authRepositoryProvider).currentSession;
});

/// When Supabase is not configured, treat the app as unlocked (local MVP / tests).
final isAuthenticatedProvider = Provider<bool>((ref) {
  if (!ref.watch(supabaseConfiguredProvider)) return true;
  return ref.watch(authSessionProvider) != null;
});

final currentUserProvider = Provider<User?>((ref) {
  ref.watch(authTickProvider);
  return ref.watch(authRepositoryProvider).currentUser;
});

/// Stable auth identity for business data (ignores token refresh object churn).
final authUserIdProvider = Provider<String?>((ref) {
  return ref.watch(currentUserProvider)?.id;
});

final currentProfileProvider = FutureProvider<UserProfile?>((ref) async {
  final authed = ref.watch(isAuthenticatedProvider);
  final cloud = ref.watch(supabaseConfiguredProvider);
  if (!cloud || !authed) return null;
  return ref.watch(authRepositoryProvider).fetchMyProfile();
});

final currentCompanyProvider = FutureProvider<Company?>((ref) async {
  final profile = await ref.watch(currentProfileProvider.future);
  if (profile == null) return null;
  return ref.watch(authRepositoryProvider).fetchMyCompany();
});
