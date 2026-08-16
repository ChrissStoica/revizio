import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/provider_identity/provider_publish_readiness.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../models/provider_profile.dart';
import '../../../models/provider_service_offering.dart';
import '../../../models/service_type.dart';
import '../../../providers/auth_providers.dart';
import '../../../providers/provider_identity_providers.dart';
import '../../../providers/service_types_providers.dart';
import 'provider_identity_dialogs.dart';

class ProviderIdentitySettingsSection extends ConsumerStatefulWidget {
  const ProviderIdentitySettingsSection({super.key});

  @override
  ConsumerState<ProviderIdentitySettingsSection> createState() =>
      _ProviderIdentitySettingsSectionState();
}

class _ProviderIdentitySettingsSectionState
    extends ConsumerState<ProviderIdentitySettingsSection> {
  final _displayName = TextEditingController();
  final _description = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _website = TextEditingController();
  final _coverageSummary = TextEditingController();
  var _published = false;
  var _syncedId = '';

  @override
  void dispose() {
    _displayName.dispose();
    _description.dispose();
    _phone.dispose();
    _email.dispose();
    _website.dispose();
    _coverageSummary.dispose();
    super.dispose();
  }

  void _syncFrom(ProviderProfile profile) {
    if (_syncedId == profile.id &&
        _displayName.text == profile.displayName) {
      // Still refresh if profile object changed after save.
    }
    _syncedId = profile.id;
    _displayName.text = profile.displayName;
    _description.text = profile.description;
    _phone.text = profile.phone;
    _email.text = profile.email;
    _website.text = profile.website;
    _coverageSummary.text = profile.coverageSummary;
    _published = profile.isPublished;
  }

  ProviderProfile _draft(ProviderProfile base) {
    return base.copyWith(
      displayName: _displayName.text.trim(),
      description: _description.text.trim(),
      phone: _phone.text.trim(),
      email: _email.text.trim(),
      website: _website.text.trim(),
      coverageSummary: _coverageSummary.text.trim(),
      isPublished: _published,
    );
  }

  @override
  Widget build(BuildContext context) {
    final identity = ref.watch(providerIdentityProvider);
    final company = ref.watch(currentCompanyProvider).value;
    final serviceTypes = ref.watch(serviceTypesProvider).items;

    ref.listen(providerIdentityProvider, (previous, next) {
      if (next.errorMessage != null &&
          next.errorMessage != previous?.errorMessage) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            behavior: SnackBarBehavior.floating,
          ),
        );
        ref.read(providerIdentityProvider.notifier).clearError();
      }
      final profile = next.profile;
      if (profile != null && profile.id != _syncedId) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          setState(() => _syncFrom(profile));
        });
      }
    });

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Profil prestator',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (identity.unavailableReason != null) ...[
            Text(
              identity.unavailableReason!,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ] else if (identity.loading && identity.profile == null) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            ),
          ] else if (identity.profile == null) ...[
            const Text(
              'Nu am putut încărca profilul.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ] else ...[
            const Text(
              'Identitatea publică a firmei tale ca prestator (separată de '
              'clienții CRM). Nu apare în marketplace până la publicare '
              'și până când există descoperire (M7).',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            _buildProfileForm(identity.profile!, company?.name ?? ''),
            const SizedBox(height: 20),
            _buildServices(identity, serviceTypes),
            const SizedBox(height: 20),
            _buildCoverage(identity),
          ],
        ],
      ),
    );
  }

  Widget _buildProfileForm(ProviderProfile profile, String companyName) {
    if (_syncedId != profile.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _syncFrom(profile));
      });
    }

    final draft = _draft(profile);
    final readiness = evaluateProviderPublishReadiness(
      companyIsProvider: true,
      companyName: companyName,
      displayName: draft.displayName,
      activeOfferedServices:
          ref.read(providerIdentityProvider).activeServiceCount,
    );
    final saving = ref.watch(providerIdentityProvider).saving;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _displayName,
          decoration: InputDecoration(
            labelText: 'Nume afișat',
            helperText: companyName.isEmpty
                ? null
                : 'Gol = folosește numele firmei („$companyName”)',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _description,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Descriere'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _phone,
          decoration: const InputDecoration(labelText: 'Telefon contact'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _email,
          decoration: const InputDecoration(labelText: 'Email contact'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _website,
          decoration: const InputDecoration(labelText: 'Website'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _coverageSummary,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Zonă de acoperire (rezumat)',
            helperText: 'Ex: București + Ilfov',
          ),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Pregătit pentru publicare'),
          subtitle: Text(
            readiness.canPublish
                ? 'Profilul poate fi marcat publicabil (descoperirea vine în M7).'
                : readiness.reasons.join(' '),
            style: TextStyle(
              color: readiness.canPublish
                  ? AppColors.textSecondary
                  : AppColors.kpiUrgent,
              fontSize: 12,
            ),
          ),
          value: _published,
          onChanged: (v) {
            if (v && !readiness.canPublish) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(readiness.reasons.join(' ')),
                  behavior: SnackBarBehavior.floating,
                ),
              );
              return;
            }
            setState(() => _published = v);
          },
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: saving
              ? null
              : () async {
                  try {
                    await ref
                        .read(providerIdentityProvider.notifier)
                        .saveProfile(_draft(profile));
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Profil prestator salvat'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  } catch (_) {}
                },
          child: saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Salvează profilul'),
        ),
      ],
    );
  }

  Widget _buildServices(
    ProviderIdentityState identity,
    List<ServiceType> serviceTypes,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Servicii oferite',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            TextButton.icon(
              onPressed: () => _addService(serviceTypes),
              icon: const Icon(Icons.add),
              label: const Text('Adaugă'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Poți lega o ofertă de un tip din catalogul firmei (ServiceType) '
          'sau poți folosi un titlu liber.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
        const SizedBox(height: 8),
        if (identity.services.isEmpty)
          const Text(
            'Niciun serviciu oferit încă.',
            style: TextStyle(color: AppColors.textSecondary),
          )
        else
          for (final s in identity.services)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.title),
              subtitle: Text(
                '${s.pricingMode.labelRo}'
                '${s.priceAmount != null ? ' · ${s.priceAmount} ${s.currency}' : ''}'
                '${s.active ? '' : ' · inactiv'}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Editează',
                    onPressed: () => _editService(s, serviceTypes),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Șterge',
                    onPressed: () => _deleteService(s),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  Widget _buildCoverage(ProviderIdentityState identity) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Acoperire (oraș / județ)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            TextButton.icon(
              onPressed: _addCoverage,
              icon: const Icon(Icons.add),
              label: const Text('Adaugă'),
            ),
          ],
        ),
        if (identity.coverage.isEmpty)
          const Text(
            'Nicio zonă detaliată. Poți folosi și rezumatul de mai sus.',
            style: TextStyle(color: AppColors.textSecondary),
          )
        else
          for (final c in identity.coverage)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(c.label),
              subtitle: c.notes.isEmpty ? null : Text(c.notes),
              trailing: IconButton(
                onPressed: () async {
                  try {
                    await ref
                        .read(providerIdentityProvider.notifier)
                        .deleteCoverage(c);
                  } catch (_) {}
                },
                icon: const Icon(Icons.delete_outline),
              ),
            ),
      ],
    );
  }

  Future<void> _addService(List<ServiceType> serviceTypes) async {
    final result = await showDialog<ProviderServiceFormResult>(
      context: context,
      builder: (context) => ProviderServiceFormDialog(
        serviceTypes: serviceTypes,
      ),
    );
    if (result == null) return;
    try {
      await ref.read(providerIdentityProvider.notifier).addService(
            title: result.title,
            serviceTypeId: result.serviceTypeId,
            description: result.description,
            active: result.active,
            pricingMode: result.pricingMode,
            priceAmount: result.priceAmount,
            currency: result.currency,
          );
    } catch (_) {}
  }

  Future<void> _editService(
    ProviderServiceOffering service,
    List<ServiceType> serviceTypes,
  ) async {
    final result = await showDialog<ProviderServiceFormResult>(
      context: context,
      builder: (context) => ProviderServiceFormDialog(
        initial: service,
        serviceTypes: serviceTypes,
      ),
    );
    if (result == null) return;
    try {
      await ref.read(providerIdentityProvider.notifier).updateService(
            service.copyWith(
              title: result.title,
              serviceTypeId: result.serviceTypeId,
              clearServiceTypeId: result.serviceTypeId == null,
              description: result.description,
              active: result.active,
              pricingMode: result.pricingMode,
              priceAmount: result.priceAmount,
              clearPriceAmount: result.priceAmount == null,
              currency: result.currency,
            ),
          );
    } catch (_) {}
  }

  Future<void> _deleteService(ProviderServiceOffering service) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Șterge serviciul?'),
        content: Text('„${service.title}” va fi eliminat din ofertă.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Anulează'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Șterge'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(providerIdentityProvider.notifier).deleteService(service);
    } catch (_) {}
  }

  Future<void> _addCoverage() async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => const ProviderCoverageFormDialog(),
    );
    if (result == null) return;
    try {
      await ref.read(providerIdentityProvider.notifier).addCoverage(
            city: result['city'] ?? '',
            county: result['county'] ?? '',
            notes: result['notes'] ?? '',
          );
    } catch (_) {}
  }
}
