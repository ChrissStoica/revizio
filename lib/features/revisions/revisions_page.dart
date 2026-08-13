import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../core/utils/revision_status.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/customer.dart';
import '../../models/service_revision.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import '../../providers/auth_providers.dart';
import '../../providers/service_types_providers.dart';

enum RevisionFilter {
  all,
  expired,
  next7,
  next30,
  next90,
}

class RevisionsPage extends ConsumerStatefulWidget {
  const RevisionsPage({super.key});

  @override
  ConsumerState<RevisionsPage> createState() => _RevisionsPageState();
}

class _RevisionsPageState extends ConsumerState<RevisionsPage> {
  RevisionFilter _filter = RevisionFilter.all;
  String _query = '';
  String? _category;

  List<ServiceRevision> _applyFilters(
    List<ServiceRevision> revisions,
    List<Customer> customers,
  ) {
    var list = [...revisions];

    list = list.where((r) {
      final days = daysRemainingUntil(r.nextInspectionDate);
      switch (_filter) {
        case RevisionFilter.all:
          return true;
        case RevisionFilter.expired:
          return days < 0;
        case RevisionFilter.next7:
          return days >= 0 && days <= 7;
        case RevisionFilter.next30:
          return days >= 0 && days <= 30;
        case RevisionFilter.next90:
          return days >= 0 && days <= 90;
      }
    }).toList();

    if (_category != null) {
      list = list.where((r) => r.category == _category).toList();
    }

    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((r) {
        final customer = _customerOf(customers, r.customerId);
        return r.title.toLowerCase().contains(q) ||
            r.category.toLowerCase().contains(q) ||
            r.location.toLowerCase().contains(q) ||
            (customer?.companyName.toLowerCase().contains(q) ?? false);
      }).toList();
    }

    list.sort((a, b) => a.nextInspectionDate.compareTo(b.nextInspectionDate));
    return list;
  }

  Customer? _customerOf(List<Customer> customers, String id) {
    try {
      return customers.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final customers = ref.watch(customersProvider);
    final revisions = ref.watch(revisionsProvider);
    final cloud = ref.watch(supabaseConfiguredProvider);
    final serviceTypes = ref.watch(allServiceTypesProvider);
    final filtered = _applyFilters(revisions, customers);
    final padding = contentPaddingFor(context);

    final typeFilterOptions = <String>{
      if (cloud)
        ...serviceTypes.map((t) => t.name)
      else
        ...revisions.map((r) => r.category),
      ...revisions.map((r) => r.category),
    }.where((n) => n.trim().isNotEmpty).toList()
      ..sort();

    return ColoredBox(
      color: AppColors.surface,
      child: ListView(
        padding: EdgeInsets.all(padding),
        children: [
          const PageHeader(
            title: 'Revizii',
            subtitle: 'Filtrează și urmărește toate verificările periodice.',
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in {
                RevisionFilter.all: 'Toate',
                RevisionFilter.expired: 'Expirate',
                RevisionFilter.next7: 'Următoarele 7 zile',
                RevisionFilter.next30: 'Următoarele 30 zile',
                RevisionFilter.next90: 'Următoarele 90 zile',
              }.entries)
                FilterChip(
                  label: Text(entry.value),
                  selected: _filter == entry.key,
                  onSelected: (_) => setState(() => _filter = entry.key),
                  selectedColor: AppColors.primary.withValues(alpha: 0.15),
                  checkmarkColor: AppColors.primary,
                ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final stack = constraints.maxWidth < 700;
              final search = TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: 'Caută revizie, client, locație...',
                  prefixIcon: Icon(Icons.search),
                ),
              );
              final dropdown = DropdownButtonFormField<String?>(
                // ignore: deprecated_member_use
                value: _category,
                decoration: const InputDecoration(
                  labelText: 'Tip serviciu',
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Toate tipurile'),
                  ),
                  for (final c in typeFilterOptions)
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (v) => setState(() => _category = v),
              );

              if (stack) {
                return Column(
                  children: [
                    search,
                    const SizedBox(height: 12),
                    dropdown,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(flex: 2, child: search),
                  const SizedBox(width: 12),
                  Expanded(child: dropdown),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          if (filtered.isEmpty)
            const SectionCard(
              child: EmptyState(
                icon: Icons.filter_alt_outlined,
                title: 'Nicio revizie pentru filtrele selectate',
                subtitle: 'Modifică filtrele sau caută alt termen.',
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 960;
                if (wide) {
                  return SectionCard(
                    padding: EdgeInsets.zero,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: constraints.maxWidth,
                        ),
                        child: DataTable(
                          headingRowColor: WidgetStateProperty.all(
                            AppColors.surface.withValues(alpha: 0.8),
                          ),
                          columns: const [
                            DataColumn(label: Text('Client')),
                            DataColumn(label: Text('Serviciu')),
                            DataColumn(label: Text('Locație')),
                            DataColumn(label: Text('Ultima verificare')),
                            DataColumn(label: Text('Data expirării')),
                            DataColumn(label: Text('Zile rămase')),
                            DataColumn(label: Text('Status')),
                          ],
                          rows: [
                            for (final r in filtered)
                              DataRow(
                                onSelectChanged: (_) =>
                                    context.go('/customers/${r.customerId}'),
                                cells: [
                                  DataCell(
                                    Text(
                                      _customerOf(customers, r.customerId)
                                              ?.companyName ??
                                          '—',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  DataCell(Text(r.title)),
                                  DataCell(Text(r.location)),
                                  DataCell(
                                    Text(formatDate(r.lastInspectionDate)),
                                  ),
                                  DataCell(
                                    Text(formatDate(r.nextInspectionDate)),
                                  ),
                                  DataCell(
                                    Text(
                                      daysRemainingLabel(
                                        daysRemainingUntil(r.nextInspectionDate),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    StatusBadge(
                                      status: statusForDate(
                                        r.nextInspectionDate,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return Column(
                  children: [
                    for (final r in filtered) ...[
                      _RevisionListCard(
                        revision: r,
                        customerName:
                            _customerOf(customers, r.customerId)?.companyName ??
                                '—',
                        onTap: () => context.go('/customers/${r.customerId}'),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _RevisionListCard extends StatelessWidget {
  const _RevisionListCard({
    required this.revision,
    required this.customerName,
    required this.onTap,
  });

  final ServiceRevision revision;
  final String customerName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final days = daysRemainingUntil(revision.nextInspectionDate);
    final status = statusFromDaysRemaining(days);

    return Material(
      color: AppColors.surfaceCard,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      customerName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  StatusBadge(status: status),
                ],
              ),
              const SizedBox(height: 6),
              Text(revision.title),
              const SizedBox(height: 4),
              Text(
                '${revision.location} · Expiră ${formatDate(revision.nextInspectionDate)}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Ultima: ${formatDate(revision.lastInspectionDate)} · ${daysRemainingLabel(days)}',
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
