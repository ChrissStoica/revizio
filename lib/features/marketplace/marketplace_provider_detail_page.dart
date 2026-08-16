import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/provider_identity/provider_publish_readiness.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/marketplace_provider.dart';
import '../../models/provider_review.dart';
import '../../models/tracked_service.dart';
import '../../models/tracked_service_overview.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import '../../providers/auth_providers.dart';
import '../../providers/marketplace_providers.dart';
import '../../providers/provider_trust_providers.dart';
import '../../providers/service_requests_providers.dart';
import '../../providers/workspace_providers.dart';

class MarketplaceProviderDetailPage extends ConsumerWidget {
  const MarketplaceProviderDetailPage({
    super.key,
    required this.providerCompanyId,
    this.trackedServiceId,
    this.locationId,
  });

  final String providerCompanyId;
  final String? trackedServiceId;
  final String? locationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final padding = contentPaddingFor(context);
    final cloud = ref.watch(supabaseConfiguredProvider);
    final beneficiary = ref.watch(isBeneficiaryWorkspaceProvider);
    final detailAsync =
        ref.watch(marketplaceProviderDetailProvider(providerCompanyId));

    if (!cloud) {
      return const ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: EmptyState(
            icon: Icons.storefront_outlined,
            title: 'Marketplace',
            subtitle: 'Disponibil doar în modul cloud.',
          ),
        ),
      );
    }

    if (!beneficiary) {
      return const ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: EmptyState(
            icon: Icons.storefront_outlined,
            title: 'Marketplace',
            subtitle: 'Disponibil în workspace-ul de beneficiar.',
          ),
        ),
      );
    }

    return ColoredBox(
      color: AppColors.surface,
      child: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: EdgeInsets.all(padding),
            child: Text('$e', style: const TextStyle(color: AppColors.kpiUrgent)),
          ),
        ),
        data: (detail) => ListView(
          padding: EdgeInsets.all(padding),
          children: [
            Text(
              detail.displayName,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            if (detail.verificationStatus.showsVerifiedBadge) ...[
              const SizedBox(height: 4),
              const Text(
                'Prestator verificat Revizio',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              detail.trustHint,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            if (detail.companyCity.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                detail.companyCity,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
            if (detail.description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(detail.description),
            ],
            if (detail.coverageSummary.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Acoperire: ${detail.coverageSummary}',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
            const SizedBox(height: 8),
            _contactLine(detail),
            const SizedBox(height: 16),
            _PublicReviewsBlock(providerCompanyId: detail.companyId),
            const SizedBox(height: 16),
            const Text(
              'Servicii oferite',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...detail.offerings.map(
              (o) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        o.title,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _pricingLabel(o),
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                      if (o.description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(o.description, style: const TextStyle(fontSize: 13)),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (detail.coverage.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text(
                'Zone acoperite',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              ...detail.coverage.map(
                (c) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    c.label.isEmpty ? '—' : c.label,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            const Text(
              'Selectarea acestui prestator nu îl setează ca „Prestatorul meu”.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: trackedServiceId == null || trackedServiceId!.isEmpty
                  ? null
                  : () => _solicit(context, ref, detail),
              icon: const Icon(Icons.send_outlined),
              label: const Text('Solicită serviciul'),
            ),
            if (trackedServiceId == null || trackedServiceId!.isEmpty) ...[
              const SizedBox(height: 8),
              const Text(
                'Deschide marketplace-ul dintr-un serviciu pentru a putea trimite cererea.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _contactLine(MarketplaceProviderDetail detail) {
    final parts = <String>[
      if (detail.phone.isNotEmpty) detail.phone,
      if (detail.email.isNotEmpty) detail.email,
      if (detail.website.isNotEmpty) detail.website,
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Text(
      parts.join(' · '),
      style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
    );
  }

  String _pricingLabel(MarketplaceOfferingSummary o) {
    switch (o.pricingMode) {
      case ProviderPricingMode.quote:
        return o.pricingMode.labelRo;
      case ProviderPricingMode.fixed:
        if (o.priceAmount == null) return o.pricingMode.labelRo;
        return '${o.priceAmount!.toStringAsFixed(0)} ${o.currency}';
      case ProviderPricingMode.from:
        if (o.priceAmount == null) return o.pricingMode.labelRo;
        return 'De la ${o.priceAmount!.toStringAsFixed(0)} ${o.currency}';
    }
  }

  Future<void> _solicit(
    BuildContext context,
    WidgetRef ref,
    MarketplaceProviderDetail detail,
  ) async {
    final serviceId = trackedServiceId!;
    final history = ref.read(inspectionsForTrackedServiceProvider(serviceId));
    final current = currentOpenInspection(history, serviceId);
    if (current == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nu există o inspecție deschisă pentru această cerere.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final services = ref.read(appStateProvider).trackedServices;
    TrackedService? service;
    for (final s in services) {
      if (s.id == serviceId) {
        service = s;
        break;
      }
    }
    if (service == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Serviciul nu a fost găsit.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final result = await showDialog<({DateTime when, String message})>(
      context: context,
      builder: (context) => const _MarketplaceSolicitDialog(),
    );
    if (result == null) return;

    try {
      await ref.read(serviceRequestsProvider.notifier).createRequest(
            trackedServiceId: service.id,
            serviceInspectionId: current.id,
            providerCompanyId: detail.companyId,
            requestedAt: result.when,
            beneficiaryMessage: result.message,
            locationId: locationId ?? service.locationId,
            beneficiaryServiceTypeId: service.serviceTypeId,
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cererea a fost trimisă către ${detail.displayName}. '
            'Prestatorul preferat nu a fost modificat.',
          ),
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
}

class _MarketplaceSolicitDialog extends StatefulWidget {
  const _MarketplaceSolicitDialog();

  @override
  State<_MarketplaceSolicitDialog> createState() =>
      _MarketplaceSolicitDialogState();
}

class _MarketplaceSolicitDialogState extends State<_MarketplaceSolicitDialog> {
  late DateTime _date;
  TimeOfDay _time = const TimeOfDay(hour: 9, minute: 0);
  final _message = TextEditingController();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day).add(const Duration(days: 3));
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  DateTime get _combined => DateTime(
        _date.year,
        _date.month,
        _date.day,
        _time.hour,
        _time.minute,
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Solicită serviciul'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Cererea folosește fluxul existent de Service Request. '
              'Nu setează automat prestatorul preferat.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Data dorită'),
              subtitle: Text(DateFormat('dd.MM.yyyy').format(_date)),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
                );
                if (picked != null) setState(() => _date = picked);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ora'),
              subtitle: Text(_time.format(context)),
              trailing: const Icon(Icons.schedule),
              onTap: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: _time,
                );
                if (picked != null) setState(() => _time = picked);
              },
            ),
            TextField(
              controller: _message,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Mesaj (opțional)',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Anulează'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            (when: _combined, message: _message.text.trim()),
          ),
          child: const Text('Trimite'),
        ),
      ],
    );
  }
}

class _PublicReviewsBlock extends ConsumerWidget {
  const _PublicReviewsBlock({required this.providerCompanyId});

  final String providerCompanyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(providerPublicReviewsProvider(providerCompanyId));
    return async.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (reviews) {
        if (reviews.isEmpty) {
          return const Text(
            'Fără evaluări încă',
            style: TextStyle(color: AppColors.textSecondary),
          );
        }
        final dateFmt = DateFormat('dd.MM.yyyy');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Evaluări',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...reviews.take(5).map(
                  (ProviderPublicReview r) => Padding(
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
          ],
        );
      },
    );
  }
}
