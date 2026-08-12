import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_formatters.dart';
import '../../../core/utils/revision_status.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../models/customer.dart';
import '../../../models/service_revision.dart';

class AttentionList extends StatelessWidget {
  const AttentionList({
    super.key,
    required this.items,
    required this.customerOf,
    required this.onViewCustomer,
    required this.onMarkContacted,
    required this.onSchedule,
  });

  final List<ServiceRevision> items;
  final Customer? Function(String customerId) customerOf;
  final void Function(String customerId) onViewCustomer;
  final void Function(String revisionId) onMarkContacted;
  final void Function(ServiceRevision revision) onSchedule;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final useTable = constraints.maxWidth >= 900;
        if (useTable) {
          return _AttentionTable(
            items: items,
            customerOf: customerOf,
            onViewCustomer: onViewCustomer,
            onMarkContacted: onMarkContacted,
            onSchedule: onSchedule,
          );
        }
        return _AttentionCards(
          items: items,
          customerOf: customerOf,
          onViewCustomer: onViewCustomer,
          onMarkContacted: onMarkContacted,
          onSchedule: onSchedule,
        );
      },
    );
  }
}

class _AttentionTable extends StatelessWidget {
  const _AttentionTable({
    required this.items,
    required this.customerOf,
    required this.onViewCustomer,
    required this.onMarkContacted,
    required this.onSchedule,
  });

  final List<ServiceRevision> items;
  final Customer? Function(String customerId) customerOf;
  final void Function(String customerId) onViewCustomer;
  final void Function(String revisionId) onMarkContacted;
  final void Function(ServiceRevision revision) onSchedule;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: MediaQuery.sizeOf(context).width > 900
              ? MediaQuery.sizeOf(context).width - 320
              : 900,
        ),
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(
            AppColors.surface.withValues(alpha: 0.8),
          ),
          columnSpacing: 24,
          horizontalMargin: 20,
          columns: const [
            DataColumn(label: Text('Client')),
            DataColumn(label: Text('Locație')),
            DataColumn(label: Text('Tip serviciu')),
            DataColumn(label: Text('Data expirării')),
            DataColumn(label: Text('Zile rămase')),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Acțiuni')),
          ],
          rows: [
            for (final revision in items)
              _buildRow(
                revision,
                customerOf(revision.customerId),
              ),
          ],
        ),
      ),
    );
  }

  DataRow _buildRow(ServiceRevision revision, Customer? customer) {
    final days = daysRemainingUntil(revision.nextInspectionDate);
    final status = statusFromDaysRemaining(days);

    return DataRow(
      cells: [
        DataCell(
          Text(
            customer?.companyName ?? '—',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        DataCell(Text(revision.location)),
        DataCell(Text(revision.category)),
        DataCell(Text(formatDate(revision.nextInspectionDate))),
        DataCell(Text(daysRemainingLabel(days))),
        DataCell(StatusBadge(status: status)),
        DataCell(
          _ActionButtons(
            revision: revision,
            onViewCustomer: () => onViewCustomer(revision.customerId),
            onMarkContacted: () => onMarkContacted(revision.id),
            onSchedule: () => onSchedule(revision),
          ),
        ),
      ],
    );
  }
}

class _AttentionCards extends StatelessWidget {
  const _AttentionCards({
    required this.items,
    required this.customerOf,
    required this.onViewCustomer,
    required this.onMarkContacted,
    required this.onSchedule,
  });

  final List<ServiceRevision> items;
  final Customer? Function(String customerId) customerOf;
  final void Function(String customerId) onViewCustomer;
  final void Function(String revisionId) onMarkContacted;
  final void Function(ServiceRevision revision) onSchedule;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final revision = items[index];
        final customer = customerOf(revision.customerId);
        final days = daysRemainingUntil(revision.nextInspectionDate);
        final status = statusFromDaysRemaining(days);

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(14),
            color: AppColors.surface,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      customer?.companyName ?? '—',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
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
              const SizedBox(height: 4),
              Text(
                '${revision.location} · Expiră ${formatDate(revision.nextInspectionDate)}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Zile rămase: ${daysRemainingLabel(days)}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              _ActionButtons(
                revision: revision,
                onViewCustomer: () => onViewCustomer(revision.customerId),
                onMarkContacted: () => onMarkContacted(revision.id),
                onSchedule: () => onSchedule(revision),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ActionButtons extends StatelessWidget {
  const _ActionButtons({
    required this.revision,
    required this.onViewCustomer,
    required this.onMarkContacted,
    required this.onSchedule,
  });

  final ServiceRevision revision;
  final VoidCallback onViewCustomer;
  final VoidCallback onMarkContacted;
  final VoidCallback onSchedule;

  @override
  Widget build(BuildContext context) {
    if (revision.contacted) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          HoverIconButton(
            icon: Icons.visibility_outlined,
            tooltip: 'Vezi client',
            onPressed: onViewCustomer,
          ),
          const SizedBox(width: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFDCFCE7),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'Contactat ✓',
              style: TextStyle(
                color: Color(0xFF16A34A),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          HoverIconButton(
            icon: Icons.event_available_outlined,
            tooltip: 'Programează',
            onPressed: onSchedule,
          ),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        HoverIconButton(
          icon: Icons.visibility_outlined,
          tooltip: 'Vezi client',
          onPressed: onViewCustomer,
        ),
        HoverIconButton(
          icon: Icons.phone_forwarded_outlined,
          tooltip: 'Marchează ca contactat',
          onPressed: onMarkContacted,
          color: AppColors.primary,
        ),
        HoverIconButton(
          icon: Icons.event_available_outlined,
          tooltip: 'Programează',
          onPressed: onSchedule,
        ),
      ],
    );
  }
}
