import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../core/utils/revision_status.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/customer.dart';
import '../../models/tracked_service.dart';
import '../../models/tracked_service_overview.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import 'widgets/add_customer_dialog.dart';

class CustomersPage extends ConsumerStatefulWidget {
  const CustomersPage({super.key});

  @override
  ConsumerState<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends ConsumerState<CustomersPage> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Customer> _filtered(List<Customer> customers) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return customers;
    return customers.where((c) {
      return c.companyName.toLowerCase().contains(q) ||
          c.contactName.toLowerCase().contains(q) ||
          c.city.toLowerCase().contains(q) ||
          c.email.toLowerCase().contains(q) ||
          c.phone.contains(q);
    }).toList();
  }

  DateTime? _nearestExpiry(
    String customerId,
    List<TrackedServiceOverview> overviews,
  ) {
    final list = overviews
        .where((o) => o.service.customerId == customerId && o.dueDate != null)
        .toList()
      ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
    if (list.isEmpty) return null;
    return list.first.dueDate;
  }

  int _serviceCount(String customerId, List<TrackedService> services) {
    return services.where((s) => s.customerId == customerId && s.active).length;
  }

  Future<void> _openAddCustomer() async {
    final created = await showDialog<Customer>(
      context: context,
      builder: (context) => const AddCustomerDialog(),
    );
    if (created == null) return;
    try {
      await ref.read(appStateProvider.notifier).addCustomer(created);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Client adăugat: ${created.companyName}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      // Error snackbar is shown via appStateProvider listener.
    }
  }

  @override
  Widget build(BuildContext context) {
    final customers = ref.watch(customersProvider);
    final services = ref.watch(trackedServicesProvider);
    final overviews = ref.watch(trackedServiceOverviewsProvider);
    final filtered = _filtered(customers);
    final padding = contentPaddingFor(context);

    return ColoredBox(
      color: AppColors.surface,
      child: ListView(
        padding: EdgeInsets.all(padding),
        children: [
          PageHeader(
            title: 'Clienți',
            subtitle: 'Gestionează firmele și contactele asociate.',
            actions: [
              FilledButton.icon(
                onPressed: _openAddCustomer,
                icon: const Icon(Icons.add),
                label: const Text('Adaugă client'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(
              hintText: 'Caută după firmă, contact, oraș...',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 20),
          if (filtered.isEmpty)
            const SectionCard(
              child: EmptyState(
                icon: Icons.people_outline,
                title: 'Niciun client găsit',
                subtitle: 'Încearcă un alt termen de căutare sau adaugă un client.',
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 900;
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
                            DataColumn(label: Text('Firmă')),
                            DataColumn(label: Text('Contact')),
                            DataColumn(label: Text('Telefon')),
                            DataColumn(label: Text('Email')),
                            DataColumn(label: Text('Locație')),
                            DataColumn(label: Text('Servicii')),
                            DataColumn(label: Text('Următoarea expirare')),
                            DataColumn(label: Text('Status')),
                          ],
                          rows: [
                            for (final c in filtered)
                              DataRow(
                                onSelectChanged: (_) =>
                                    context.go('/customers/${c.id}'),
                                cells: [
                                  DataCell(
                                    Text(
                                      c.companyName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  DataCell(Text(c.contactName)),
                                  DataCell(Text(c.phone)),
                                  DataCell(Text(c.email)),
                                  DataCell(Text(c.city)),
                                  DataCell(
                                    Text('${_serviceCount(c.id, services)}'),
                                  ),
                                  DataCell(
                                    Text(
                                      () {
                                        final d =
                                            _nearestExpiry(c.id, overviews);
                                        return d == null ? '—' : formatDate(d);
                                      }(),
                                    ),
                                  ),
                                  DataCell(
                                    () {
                                      final d =
                                          _nearestExpiry(c.id, overviews);
                                      if (d == null) {
                                        return const Text('—');
                                      }
                                      return StatusBadge(
                                        status: statusForDate(d),
                                      );
                                    }(),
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
                    for (final c in filtered) ...[
                      _CustomerCard(
                        customer: c,
                        serviceCount: _serviceCount(c.id, services),
                        nearestExpiry: _nearestExpiry(c.id, overviews),
                        onTap: () => context.go('/customers/${c.id}'),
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

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({
    required this.customer,
    required this.serviceCount,
    required this.nearestExpiry,
    required this.onTap,
  });

  final Customer customer;
  final int serviceCount;
  final DateTime? nearestExpiry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status =
        nearestExpiry == null ? null : statusForDate(nearestExpiry!);

    return Material(
      color: AppColors.surfaceCard,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        hoverColor: AppColors.primary.withValues(alpha: 0.04),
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
                      customer.companyName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (status != null) StatusBadge(status: status),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${customer.contactName} · ${customer.phone}',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 4),
              Text(
                '${customer.city} · $serviceCount servicii',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
              if (nearestExpiry != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Următoarea expirare: ${formatDate(nearestExpiry!)}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
