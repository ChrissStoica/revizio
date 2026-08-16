import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../providers/auth_providers.dart';
import '../../../providers/provider_identity_providers.dart';
import '../../../providers/provider_trust_providers.dart';

/// Read-only trust + claimed certifications for the provider settings page.
class ProviderTrustSettingsSection extends ConsumerWidget {
  const ProviderTrustSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final company = ref.watch(currentCompanyProvider).value;
    final identity = ref.watch(providerIdentityProvider);
    final trust = ref.watch(providerTrustProvider);

    if (company == null || !company.isProvider) {
      return const SizedBox.shrink();
    }

    if (!cloud) {
      return const SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Încredere & evaluări',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 8),
            Text(
              'Disponibil doar în modul cloud.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    final agg = trust.myAggregate;
    final profile = identity.profile;
    final received = trust.reviews
        .where((r) => r.providerCompanyId == company.id)
        .toList(growable: false);
    final dateFmt = DateFormat('dd.MM.yyyy');

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Încredere & evaluări',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            agg?.summaryLabel ?? 'Fără evaluări încă',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            'Verificare Revizio: ${profile?.verificationStatus.labelRo ?? 'Neverificat'}',
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          if (profile?.verificationStatus.showsVerifiedBadge == true) ...[
            const SizedBox(height: 4),
            const Text(
              'Prestator verificat Revizio',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ] else ...[
            const SizedBox(height: 4),
            const Text(
              'Badge-ul „verificat” apare doar după confirmare Revizio (admin). '
              'Nu îl poți seta singur.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ],
          const SizedBox(height: 16),
          const Text(
            'Evaluări primite',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (received.isEmpty)
            const Text(
              'Încă nu ai evaluări din cereri finalizate.',
              style: TextStyle(color: AppColors.textSecondary),
            )
          else
            ...received.take(10).map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${r.overallRating}/5'
                          '${r.createdAt != null ? ' · ${dateFmt.format(r.createdAt!.toLocal())}' : ''}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        if (r.commentText.isNotEmpty)
                          Text(
                            r.commentText,
                            style: const TextStyle(fontSize: 13),
                          ),
                      ],
                    ),
                  ),
                ),
          const SizedBox(height: 16),
          const Text(
            'Certificări (declarate)',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'Listă informativă. Nu echivalează verificarea Revizio.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 8),
          ...trust.certifications.map(
            (c) => ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(c.title),
              subtitle: Text(
                [
                  if (c.issuer.isNotEmpty) c.issuer,
                  if (c.identifier.isNotEmpty) c.identifier,
                ].join(' · '),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: trust.saving
                    ? null
                    : () => ref
                        .read(providerTrustProvider.notifier)
                        .removeCertification(c),
              ),
            ),
          ),
          TextButton.icon(
            onPressed: trust.saving
                ? null
                : () => _addCert(context, ref),
            icon: const Icon(Icons.add),
            label: const Text('Adaugă certificare'),
          ),
        ],
      ),
    );
  }

  Future<void> _addCert(BuildContext context, WidgetRef ref) async {
    final title = TextEditingController();
    final issuer = TextEditingController();
    final idCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Certificare declarată'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                decoration: const InputDecoration(labelText: 'Denumire'),
              ),
              TextField(
                controller: issuer,
                decoration: const InputDecoration(labelText: 'Emitent'),
              ),
              TextField(
                controller: idCtrl,
                decoration: const InputDecoration(labelText: 'Identificator'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Anulează'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Salvează'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (title.text.trim().isEmpty) return;
    try {
      await ref.read(providerTrustProvider.notifier).addCertification(
            title: title.text.trim(),
            issuer: issuer.text.trim(),
            identifier: idCtrl.text.trim(),
          );
    } catch (_) {}
  }
}
