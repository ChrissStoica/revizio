import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/company.dart';
import 'auth_providers.dart';

/// Active product face for a mixed (or single-capability) company.
enum WorkspaceMode {
  provider,
  beneficiary;

  String get storageValue => name;

  static WorkspaceMode fromStorage(String? value) {
    if (value == 'beneficiary') return WorkspaceMode.beneficiary;
    return WorkspaceMode.provider;
  }
}

const _workspacePrefsKey = 'revizio_workspace_mode_v1';

class WorkspaceModeNotifier extends Notifier<WorkspaceMode> {
  @override
  WorkspaceMode build() {
    ref.watch(authUserIdProvider);
    final company = ref.watch(currentCompanyProvider).value;
    final initial = _resolveDefault(company);

    Future.microtask(() async {
      final prefs = await SharedPreferences.getInstance();
      final stored = WorkspaceMode.fromStorage(prefs.getString(_workspacePrefsKey));
      final next = _coerceToCapabilities(stored, company);
      if (next != state) state = next;
    });

    return initial;
  }

  WorkspaceMode _resolveDefault(Company? company) {
    if (company == null) return WorkspaceMode.provider;
    if (company.isBeneficiary && !company.isProvider) {
      return WorkspaceMode.beneficiary;
    }
    if (company.isProvider && !company.isBeneficiary) {
      return WorkspaceMode.provider;
    }
    return WorkspaceMode.provider;
  }

  WorkspaceMode _coerceToCapabilities(
    WorkspaceMode mode,
    Company? company,
  ) {
    if (company == null) return mode;
    if (mode == WorkspaceMode.beneficiary && !company.isBeneficiary) {
      return WorkspaceMode.provider;
    }
    if (mode == WorkspaceMode.provider && !company.isProvider) {
      return WorkspaceMode.beneficiary;
    }
    return mode;
  }

  Future<void> setMode(WorkspaceMode mode) async {
    final company = await ref.read(currentCompanyProvider.future);
    final next = _coerceToCapabilities(mode, company);
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_workspacePrefsKey, next.storageValue);
  }
}

final workspaceModeProvider =
    NotifierProvider<WorkspaceModeNotifier, WorkspaceMode>(
  WorkspaceModeNotifier.new,
);

/// True when the active workspace is beneficiary.
final isBeneficiaryWorkspaceProvider = Provider<bool>((ref) {
  return ref.watch(workspaceModeProvider) == WorkspaceMode.beneficiary;
});

/// True when the active workspace is provider.
final isProviderWorkspaceProvider = Provider<bool>((ref) {
  return ref.watch(workspaceModeProvider) == WorkspaceMode.provider;
});

/// Company can use provider CRM (and workspace allows it or only provider).
final canUseProviderWorkspaceProvider = Provider<bool>((ref) {
  if (!ref.watch(supabaseConfiguredProvider)) return true;
  final company = ref.watch(currentCompanyProvider).value;
  if (company == null) return true;
  return company.isProvider;
});

final canUseBeneficiaryWorkspaceProvider = Provider<bool>((ref) {
  if (!ref.watch(supabaseConfiguredProvider)) return false;
  final company = ref.watch(currentCompanyProvider).value;
  if (company == null) return false;
  return company.isBeneficiary;
});

final canSwitchWorkspaceProvider = Provider<bool>((ref) {
  final company = ref.watch(currentCompanyProvider).value;
  if (company == null) return false;
  return company.isProvider && company.isBeneficiary;
});
