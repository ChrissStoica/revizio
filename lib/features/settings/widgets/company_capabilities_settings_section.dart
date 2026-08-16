import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../providers/auth_providers.dart';

/// Company capability flags (provider / beneficiary). No nav change yet.
class CompanyCapabilitiesSettingsSection extends ConsumerStatefulWidget {
  const CompanyCapabilitiesSettingsSection({super.key});

  @override
  ConsumerState<CompanyCapabilitiesSettingsSection> createState() =>
      _CompanyCapabilitiesSettingsSectionState();
}

class _CompanyCapabilitiesSettingsSectionState
    extends ConsumerState<CompanyCapabilitiesSettingsSection> {
  bool? _provider;
  bool? _beneficiary;
  var _saving = false;

  @override
  Widget build(BuildContext context) {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final companyAsync = ref.watch(currentCompanyProvider);

    return SectionCard(
      child: companyAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => Text(
          'Nu am putut încărca firma: $e',
          style: const TextStyle(color: AppColors.kpiExpired),
        ),
        data: (company) {
          if (!cloud) {
            return const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tip firmă',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 8),
                Text(
                  'Disponibil după configurarea Supabase și autentificare.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ],
            );
          }
          if (company == null) {
            return const Text('Firma nu a fost găsită.');
          }

          final isProvider = _provider ?? company.isProvider;
          final isBeneficiary = _beneficiary ?? company.isBeneficiary;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tip firmă',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                'O firmă poate fi prestator, beneficiar sau ambele. '
                'Funcțiile de beneficiar vor apărea în etapele următoare.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Prestator'),
                subtitle: const Text('Administrează clienți și scadențe'),
                value: isProvider,
                onChanged: _saving
                    ? null
                    : (v) {
                        if (!v && !isBeneficiary) {
                          _toast(context, 'Păstrează cel puțin un tip activ.');
                          return;
                        }
                        setState(() => _provider = v);
                      },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Beneficiar'),
                subtitle: const Text('Urmărește propriile locații și revizii'),
                value: isBeneficiary,
                onChanged: _saving
                    ? null
                    : (v) {
                        if (!v && !isProvider) {
                          _toast(context, 'Păstrează cel puțin un tip activ.');
                          return;
                        }
                        setState(() => _beneficiary = v);
                      },
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: _saving ||
                          (isProvider == company.isProvider &&
                              isBeneficiary == company.isBeneficiary)
                      ? null
                      : () => _save(isProvider, isBeneficiary),
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Salvează tipul'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _save(bool isProvider, bool isBeneficiary) async {
    setState(() => _saving = true);
    try {
      await ref.read(authRepositoryProvider).updateCompanyCapabilities(
            isProvider: isProvider,
            isBeneficiary: isBeneficiary,
          );
      ref.invalidate(currentCompanyProvider);
      if (!mounted) return;
      setState(() {
        _provider = null;
        _beneficiary = null;
      });
      _toast(context, 'Tipul firmei a fost actualizat');
    } catch (e) {
      if (!mounted) return;
      _toast(context, e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toast(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
