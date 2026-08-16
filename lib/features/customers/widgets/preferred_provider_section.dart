import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../models/preferred_provider.dart';
import '../../../models/tracked_service.dart';
import '../../../providers/auth_providers.dart';
import '../../../providers/billing_providers.dart';
import '../../../providers/preferred_providers_providers.dart';
import '../../../providers/workspace_providers.dart';

/// Beneficiary-facing „Prestatorul meu” card on a tracked service.
class PreferredProviderSection extends ConsumerWidget {
  const PreferredProviderSection({super.key, required this.service});

  final TrackedService service;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final company = ref.watch(currentCompanyProvider).value;
    final beneficiaryWorkspace = ref.watch(isBeneficiaryWorkspaceProvider);
    final prefs = ref.watch(preferredProvidersProvider);
    final canMarketplace =
        ref.watch(companyEntitlementsProvider).canUseMarketplace;

    final showForOwn =
        service.isOwnObligation && (company?.isBeneficiary ?? false);
    final showForBeneficiaryWorkspace =
        beneficiaryWorkspace && (company?.isBeneficiary ?? false);

    if (!showForOwn && !showForBeneficiaryWorkspace) {
      return const SizedBox.shrink();
    }

    if (!cloud) {
      return const SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Prestatorul meu',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 8),
            Text(
              'Disponibil doar în modul cloud (Supabase).',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    if (prefs.unavailableReason != null && prefs.items.isEmpty) {
      return SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Prestatorul meu',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              prefs.unavailableReason!,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    final typeId = service.serviceTypeId;
    if (typeId == null || typeId.isEmpty) {
      return const SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Prestatorul meu',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 8),
            Text(
              'Asociază un tip de serviciu acestui serviciu pentru a putea '
              'alege un prestator preferat.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    final preferred = resolvePreferredProvider(
      items: prefs.items,
      beneficiaryServiceTypeId: typeId,
      locationId: service.locationId,
    );

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Prestatorul meu',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'Relație comercială existentă. Marketplace-ul apare doar dacă '
            'cauți explicit un alt prestator.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 12),
          if (prefs.loading && preferred == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(minHeight: 2),
            )
          else if (preferred == null) ...[
            const Text(
              'Nu ai un prestator asociat pentru acest tip / locație.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: prefs.saving
                      ? null
                      : () => _pickProvider(context, ref, typeId),
                  icon: const Icon(Icons.handshake_outlined),
                  label: const Text('Alege prestator'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _openMarketplace(context, canMarketplace),
                  icon: const Icon(Icons.storefront_outlined),
                  label: const Text('Găsește prestator'),
                ),
              ],
            ),
          ] else ...[
            Text(
              preferred.providerDisplayName.isEmpty
                  ? 'Prestator selectat'
                  : preferred.providerDisplayName,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
            if (preferred.providerCity.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                preferred.providerCity,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              preferred.isLocationSpecific
                  ? 'Preferință pe această locație'
                  : 'Preferință generală pe tipul de serviciu',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: prefs.saving
                      ? null
                      : () => _pickProvider(context, ref, typeId),
                  child: const Text('Schimbă prestator'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _openMarketplace(context, canMarketplace),
                  icon: const Icon(Icons.storefront_outlined, size: 18),
                  label: const Text('Caută alt prestator'),
                ),
                TextButton(
                  onPressed: prefs.saving
                      ? null
                      : () => _remove(context, ref, preferred),
                  child: const Text('Elimină'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _openMarketplace(BuildContext context, bool canMarketplace) {
    if (!canMarketplace) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Marketplace nu e inclus în planul curent. '
            'Vezi Setări → Plan & facturare.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final qs = <String>[
      'trackedServiceId=${Uri.encodeComponent(service.id)}',
      if (service.locationId != null && service.locationId!.isNotEmpty)
        'locationId=${Uri.encodeComponent(service.locationId!)}',
    ];
    context.push('/marketplace?${qs.join('&')}');
  }

  Future<void> _pickProvider(
    BuildContext context,
    WidgetRef ref,
    String typeId,
  ) async {
    final candidate = await showDialog<ProviderLinkCandidate>(
      context: context,
      builder: (context) => const _ProviderLinkSearchDialog(),
    );
    if (candidate == null) return;
    try {
      await ref.read(preferredProvidersProvider.notifier).setPreferred(
            providerCompanyId: candidate.companyId,
            beneficiaryServiceTypeId: typeId,
            locationId: service.locationId,
            providerDisplayName: candidate.displayName,
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Prestator setat: ${candidate.displayName}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    PreferredProvider preferred,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Elimină prestatorul?'),
        content: const Text(
          'Relația preferată va fi ștearsă. Nu se creează cereri de serviciu.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Anulează'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Elimină'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(preferredProvidersProvider.notifier)
          .removePreferred(preferred);
    } catch (_) {}
  }
}

class _ProviderLinkSearchDialog extends ConsumerStatefulWidget {
  const _ProviderLinkSearchDialog();

  @override
  ConsumerState<_ProviderLinkSearchDialog> createState() =>
      _ProviderLinkSearchDialogState();
}

class _ProviderLinkSearchDialogState
    extends ConsumerState<_ProviderLinkSearchDialog> {
  final _query = TextEditingController();
  var _loading = false;
  List<ProviderLinkCandidate> _results = const [];
  String? _error;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _query.text.trim();
    if (q.length < 2) {
      setState(() => _error = 'Introdu cel puțin 2 caractere (nume sau CUI).');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows =
          await ref.read(preferredProvidersProvider.notifier).search(q);
      if (!mounted) return;
      setState(() {
        _results = rows;
        _loading = false;
        if (rows.isEmpty) {
          _error = 'Niciun prestator Revizio găsit.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Alege prestator'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Caută o firmă prestatoare din Revizio după nume sau CUI. '
              'Nu este un marketplace — doar legătură controlată.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _query,
              decoration: const InputDecoration(
                labelText: 'Nume firmă sau CUI',
              ),
              onSubmitted: (_) => _search(),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                onPressed: _loading ? null : _search,
                child: _loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Caută'),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(color: AppColors.kpiUrgent),
              ),
            ],
            if (_results.isNotEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 220,
                child: ListView.builder(
                  itemCount: _results.length,
                  itemBuilder: (context, index) {
                    final c = _results[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(c.displayName),
                      subtitle: Text(
                        [
                          if (c.city.isNotEmpty) c.city,
                          if (c.cui.isNotEmpty) 'CUI ${c.cui}',
                          if (c.coverageSummary.isNotEmpty) c.coverageSummary,
                        ].join(' · '),
                      ),
                      onTap: () => Navigator.pop(context, c),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Închide'),
        ),
      ],
    );
  }
}
