import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_error_mapper.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../providers/auth_providers.dart';
import 'widgets/auth_scaffold.dart';

class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _loading = false;
  String? _error;
  String? _success;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _success = null;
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
      await ref.read(authRepositoryProvider).resetPassword(email: _email.text);
      if (!mounted) return;
      setState(() {
        _success =
            'Dacă există un cont cu acest email, vei primi instrucțiuni de resetare.';
      });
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
      title: 'Resetare parolă',
      subtitle: 'Introdu emailul contului pentru a primi linkul de resetare.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) ...[
              AuthErrorBanner(message: _error!),
              const SizedBox(height: 16),
            ],
            if (_success != null) ...[
              AuthSuccessBanner(message: _success!),
              const SizedBox(height: 16),
            ],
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
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _loading ? null : _submit,
              child: _loading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Trimite email de resetare'),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _loading ? null : () => context.go('/login'),
              child: const Text('Înapoi la autentificare'),
            ),
          ],
        ),
      ),
    );
  }
}
