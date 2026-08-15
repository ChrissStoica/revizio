import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_error_mapper.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../providers/auth_providers.dart';
import 'widgets/auth_scaffold.dart';

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _companyName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _fullName.dispose();
    _companyName.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _info = null;
    });
    if (!SupabaseConfig.isConfigured) {
      setState(() {
        _error =
            'Supabase nu este configurat. Adaugă SUPABASE_URL și SUPABASE_ANON_KEY.';
      });
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      final repo = ref.read(authRepositoryProvider);
      final response = await repo.signUp(
        email: _email.text,
        password: _password.text,
        fullName: _fullName.text,
        companyName: _companyName.text,
      );

      if (!mounted) return;

      if (response.session == null && repo.currentSession == null) {
        setState(() {
          _info =
              'Cont creat. Verifică emailul pentru confirmare, apoi autentifică-te.';
        });
        return;
      }

      // Ensure company/profile exist (trigger + RPC fallback).
      final profile = await repo.fetchMyProfile();
      if (profile == null) {
        await repo.completeOnboarding(
          fullName: _fullName.text,
          companyName: _companyName.text,
        );
      }

      ref.read(authTickProvider.notifier).ping();
      ref.invalidate(currentProfileProvider);
      ref.invalidate(currentCompanyProvider);
      if (!mounted) return;
      context.go('/');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = mapAuthErrorToMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Creează cont',
      subtitle: 'Înregistrează firma și primul utilizator (admin).',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) ...[
              AuthErrorBanner(message: _error!),
              const SizedBox(height: 16),
            ],
            if (_info != null) ...[
              AuthSuccessBanner(message: _info!),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _fullName,
              enabled: !_loading,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nume complet'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Obligatoriu' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _companyName,
              enabled: !_loading,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nume firmă'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Obligatoriu' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _email,
              enabled: !_loading,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'Email'),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Obligatoriu';
                if (!isValidEmail(v)) return 'Email invalid';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              enabled: !_loading,
              obscureText: _obscure,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: 'Parolă',
                suffixIcon: IconButton(
                  onPressed: _loading
                      ? null
                      : () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Obligatoriu';
                if (v.length < 8) return 'Minim 8 caractere';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirm,
              enabled: !_loading,
              obscureText: _obscure,
              decoration: const InputDecoration(labelText: 'Confirmare parolă'),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Obligatoriu';
                if (v != _password.text) return 'Parolele nu coincid';
                return null;
              },
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _loading ? null : _submit,
              child: _loading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Creează cont'),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _loading ? null : () => context.go('/login'),
              child: const Text('Ai deja cont? Autentifică-te'),
            ),
          ],
        ),
      ),
    );
  }
}
