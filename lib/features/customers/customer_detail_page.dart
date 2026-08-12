import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../core/utils/revision_status.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/service_revision.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import 'widgets/add_revision_dialog.dart';

class CustomerDetailPage extends ConsumerWidget {
  const CustomerDetailPage({super.key, required this.customerId});

  final String customerId;

  Future<void> _addRevision(BuildContext context, WidgetRef ref) async {
    final created = await showDialog<ServiceRevision>(
      context: context,
      builder: (context) => AddRevisionDialog(customerId: customerId),
    );
    if (created == null) return;
    final customer = ref.read(customerByIdProvider(customerId));
    final withLocation = created.copyWith(
      location: created.location.isEmpty
          ? (customer?.city ?? '')
          : created.location,
    );
    ref.read(appStateProvider.notifier).addRevision(withLocation);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Revizie adăugată'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showRevisionDetails(BuildContext context, ServiceRevision revision) {
    final days = daysRemainingUntil(revision.nextInspectionDate);
    final status = statusFromDaysRemaining(days);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(revision.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Categorie: ${revision.category}'),
            const SizedBox(height: 8),
            Text('Locație: ${revision.location}'),
            const SizedBox(height: 8),
            Text('Ultima verificare: ${formatDate(revision.lastInspectionDate)}'),
            const SizedBox(height: 8),
            Text(
              'Următoarea verificare: ${formatDate(revision.nextInspectionDate)}',
            ),
            const SizedBox(height: 8),
            Text('Periodicitate: ${revision.recurrenceMonths} luni'),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('Status: '),
                StatusBadge(status: status),
              ],
            ),
            if (revision.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Observații: ${revision.notes}'),
            ],
            if (revision.contacted) ...[
              const SizedBox(height: 12),
              const Text(
                'Contactat ✓',
                style: TextStyle(
                  color: Color(0xFF16A34A),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Închide'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customer = ref.watch(customerByIdProvider(customerId));
    final revisions = ref.watch(revisionsForCustomerProvider(customerId));
    final padding = contentPaddingFor(context);

    if (customer == null) {
      return ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const EmptyState(
                icon: Icons.person_off_outlined,
                title: 'Client negăsit',
                subtitle: 'Clientul nu există în datele locale.',
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/customers'),
                child: const Text('Înapoi la clienți'),
              ),
            ],
          ),
        ),
      );
    }

    final sorted = [...revisions]
      ..sort((a, b) => a.nextInspectionDate.compareTo(b.nextInspectionDate));

    return ColoredBox(
      color: AppColors.surface,
      child: ListView(
        padding: EdgeInsets.all(padding),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Înapoi',
                onPressed: () => context.go('/customers'),
                icon: const Icon(Icons.arrow_back),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: PageHeader(title: customer.companyName),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Date generale',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                _InfoRow(
                  icon: Icons.person_outline,
                  label: 'Persoană de contact',
                  value: customer.contactName,
                ),
                _InfoRow(
                  icon: Icons.phone_outlined,
                  label: 'Telefon',
                  value: customer.phone,
                ),
                _InfoRow(
                  icon: Icons.email_outlined,
                  label: 'Email',
                  value: customer.email,
                ),
                _InfoRow(
                  icon: Icons.location_on_outlined,
                  label: 'Adresă',
                  value: '${customer.address}, ${customer.city}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Servicii / revizii',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _addRevision(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('Adaugă revizie'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (sorted.isEmpty)
            const SectionCard(
              child: EmptyState(
                icon: Icons.fact_check_outlined,
                title: 'Nicio revizie',
                subtitle: 'Adaugă prima revizie pentru acest client.',
              ),
            )
          else
            ...[
              for (final revision in sorted) ...[
                _RevisionCard(
                  revision: revision,
                  onDetails: () => _showRevisionDetails(context, revision),
                ),
                const SizedBox(height: 12),
              ],
            ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RevisionCard extends StatelessWidget {
  const _RevisionCard({
    required this.revision,
    required this.onDetails,
  });

  final ServiceRevision revision;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final days = daysRemainingUntil(revision.nextInspectionDate);
    final status = statusFromDaysRemaining(days);

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  revision.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              StatusBadge(status: status),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            revision.category,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          Text(
            'Ultima verificare: ${formatDate(revision.lastInspectionDate)}',
          ),
          const SizedBox(height: 4),
          Text(
            'Următoarea verificare: ${formatDate(revision.nextInspectionDate)}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (days <= 7)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                days < 0
                    ? daysRemainingLabel(days)
                    : 'Expiră în ${daysRemainingLabel(days)}',
                style: TextStyle(
                  color: status.color,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton(
              onPressed: onDetails,
              child: const Text('Detalii'),
            ),
          ),
        ],
      ),
    );
  }
}
