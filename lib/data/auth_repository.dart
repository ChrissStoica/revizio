import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../core/supabase/supabase_config.dart';
import '../models/company.dart';
import '../models/user_profile.dart';

class AuthRepository {
  AuthRepository({this._client});

  final SupabaseClient? _client;

  bool get isCloudEnabled => SupabaseConfig.isConfigured && client != null;

  SupabaseClient? get client => _client ?? trySupabaseClient();

  GoTrueClient get _auth {
    final c = client;
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    return c.auth;
  }

  Session? get currentSession => client?.auth.currentSession;

  User? get currentUser => client?.auth.currentUser;

  Stream<AuthState> authStateChanges() {
    final c = client;
    if (c == null) {
      return const Stream<AuthState>.empty();
    }
    return c.auth.onAuthStateChange;
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    return _auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  /// Creates the Auth user. Company + admin profile are created by DB trigger
  /// from `full_name` / `company_name` user metadata (atomic with the insert).
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
    required String companyName,
  }) {
    return _auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        'company_name': companyName.trim(),
      },
    );
  }

  Future<void> signOut() => _auth.signOut();

  Future<void> resetPassword({required String email}) {
    return _auth.resetPasswordForEmail(email.trim());
  }

  Future<UserProfile?> fetchMyProfile() async {
    final c = client;
    final userId = c?.auth.currentUser?.id;
    if (c == null || userId == null) return null;

    final row = await c.from('profiles').select().eq('id', userId).maybeSingle();
    if (row == null) return null;
    return UserProfile.fromJson(Map<String, dynamic>.from(row));
  }

  Future<Company?> fetchMyCompany() async {
    final profile = await fetchMyProfile();
    if (profile == null) return null;
    final c = client!;
    final row = await c
        .from('companies')
        .select()
        .eq('id', profile.companyId)
        .maybeSingle();
    if (row == null) return null;
    return Company.fromJson(Map<String, dynamic>.from(row));
  }

  /// Fallback if the signup trigger did not create a profile yet.
  Future<String> completeOnboarding({
    required String fullName,
    required String companyName,
  }) async {
    final c = client;
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    final result = await c.rpc(
      'complete_onboarding',
      params: {
        'p_full_name': fullName.trim(),
        'p_company_name': companyName.trim(),
      },
    );
    return result as String;
  }

  /// Updates company capability flags. At least one must remain true.
  Future<Company> updateCompanyCapabilities({
    required bool isProvider,
    required bool isBeneficiary,
  }) async {
    if (!isProvider && !isBeneficiary) {
      throw ArgumentError(
        'Firma trebuie să fie prestator, beneficiar sau ambele.',
      );
    }
    final profile = await fetchMyProfile();
    if (profile == null) {
      throw StateError('Missing company profile');
    }
    final c = client!;
    final row = await c
        .from('companies')
        .update({
          'is_provider': isProvider,
          'is_beneficiary': isBeneficiary,
        })
        .eq('id', profile.companyId)
        .select()
        .single();
    return Company.fromJson(Map<String, dynamic>.from(row));
  }
}
