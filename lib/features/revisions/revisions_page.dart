import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/inspection_operational_status.dart';
import '../../models/tracked_service.dart';
import '../../models/tracked_service_overview.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import '../../providers/auth_providers.dart';
import '../../providers/service_types_providers.dart';

enum TemporalFilter {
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
  TemporalFilter _temporal = TemporalFilter.all;
  InspectionOperationalStatus? _operational;
  String _query = '';
  String? _serviceType;

  List<TrackedServiceOverview> _applyFilters(
    List<TrackedServiceOverview> items,
  ) {
    var list = [...items];

    list = list.where((o) {
      final days = o.daysRemaining;
      if (days == null) return _temporal == TemporalFilter.all;
      switch (_temporal) {
        case TemporalFilter.all:
          return true;
        case TemporalFilter.expired:
          return days < 0;
        case TemporalFilter.next7:
          return days >= 0 && days <= 7;
        case TemporalFilter.next30:
          return days >= 0 && days <= 30;
        case TemporalFilter.next90:
          return days >= 0 && days <= 90;
      }
    }).toList();

    if (_operational != null) {
      list = list.where((o) => o.operationalStatus == _operational).toList();
    }

    if (_serviceType != null) {
      list = list
          .where((o) => o.service.serviceTypeName == _serviceType)
          .toList();
    }

    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((o) {
        return o.service.title.toLowerCase().contains(q) ||
            trackedServiceLocationLabel(o.service).toLowerCase().contains(q) ||
            o.service.serviceTypeName.toLowerCase().contains(q) ||
            (o.customer?.companyName.toLowerCase().contains(q) ?? false);
      }).toList();
    }

    list.sort((a, b) {
      final ad = a.dueDate ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bd = b.dueDate ?? DateTime.fromMillisecondsSinceEpoch(0);
      return ad.compareTo(bd);
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final overviews = ref.watch(trackedServiceOverviewsProvider);
    final cloud = ref.watch(supabaseConfiguredProvider);
    final serviceTypes = ref.watch(allServiceTypesProvider);
    final filtered = _applyFilters(overviews);
    final padding = contentPaddingFor(context);

    final typeFilterOptions = <String>{
      if (cloud) ...serviceTypes.map((t) => t.name),
      ...overviews.map((o) => o.service.serviceTypeName),
    }.where((n) => n.trim().isNotEmpty).toList()
      ..sort();

    return ColoredBox(
      color: AppColors.surface,
      child: ListView(
        padding: EdgeInsets.all(padding),
        children: [
          const PageHeader(
            title: 'Revizii',
            subtitle:
                'Scadențele curente ale serviciilor urmărite, cu filtre temporale și operaționale.',
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in TemporalFilter.values)
                ChoiceChip(
                  label: Text(_temporalLabel(f)),
                  selected: _temporal == f,
                  onSelected: (_) => setState(() => _temporal = f),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Toate operațional'),
                selected: _operational == null,
                onSelected: (_) => setState(() => _operational = null),
              ),
              for (final status in [
                InspectionOperationalStatus.toContact,
                InspectionOperationalStatus.contacted,
                InspectionOperationalStatus.scheduled,
                InspectionOperationalStatus.completed,
              ])
                ChoiceChip(
                  label: Text(status.label),
                  selected: _operational == status,
                  onSelected: (_) => setState(() => _operational = status),
                ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 720;
              final search = TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Caută client, serviciu, locație…',
                ),
                onChanged: (v) => setState(() => _query = v),
              );
              final dropdown = DropdownButtonFormField<String?>(
                // ignore: deprecated_member_use
                value: _serviceType,
                decoration: const InputDecoration(
                  labelText: 'Tip serviciu',
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Toate tipurile'),
                  ),
                  for (final name in typeFilterOptions)
                    DropdownMenuItem(value: name, child: Text(name)),
                ],
                onChanged: (v) => setState(() => _serviceType = v),
              );
              if (wide) {
                return Row(
                  children: [
                    Expanded(flex: 2, child: search),
                    const SizedBox(width: 12),
                    Expanded(child: dropdown),
                  ],
                );
              }
              return Column(
                children: [
                  search,
                  const SizedBox(height: 12),
                  dropdown,
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          if (filtered.isEmpty)
            const SectionCard(
              child: EmptyState(
                icon: Icons.fact_check_outlined,
                title: 'Nicio revizie găsită',
                subtitle: 'Ajustează filtrele sau adaugă un serviciu.',
              ),
            )
          else
            SectionCard(
              padding: EdgeInsets.zero,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth >= 900) {
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: constraints.maxWidth,
                        ),
                        child: DataTable(
                          columns: const [
                            DataColumn(label: Text('Client')),
                            DataColumn(label: Text('Serviciu')),
                            DataColumn(label: Text('Scadență')),
                            DataColumn(label: Text('Temporal')),
                            DataColumn(label: Text('Operațional')),
                          ],
                          rows: [
                            for (final item in filtered)
                              DataRow(
                                onSelectChanged: (_) => context.go(
                                  '/customers/${item.service.customerId}/services/${item.service.id}',
                                ),
                                cells: [
                                  DataCell(
                                    Text(item.customer?.companyName ?? '—'),
                                  ),
                                  DataCell(Text(item.service.title)),
                                  DataCell(
                                    Text(
                                      item.dueDate == null
                                          ? '—'
                                          : formatDate(item.dueDate!),
                                    ),
                                  ),
                                  DataCell(
                                    item.temporalStatus == null
                                        ? const Text('—')
                                        : StatusBadge(
                                            status: item.temporalStatus!,
                                          ),
                                  ),
                                  DataCell(
                                    item.operationalStatus == null
                                        ? const Text('—')
                                        : OperationalBadge(
                                            status: item.operationalStatus!,
                                          ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return ListTile(
                        isThreeLine: true,
                        title: Text(item.service.title),
                        subtitle: Text(
                          '${item.customer?.companyName ?? '—'} · '
                          '${item.dueDate == null ? '—' : formatDate(item.dueDate!)}',
                        ),
                        trailing: Wrap(
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (item.temporalStatus != null)
                              StatusBadge(status: item.temporalStatus!),
                            if (item.operationalStatus != null)
                              OperationalBadge(
                                status: item.operationalStatus!,
                              ),
                          ],
                        ),
                        onTap: () => context.go(
                          '/customers/${item.service.customerId}/services/${item.service.id}',
                        ),
                      );
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  String _temporalLabel(TemporalFilter f) {
    switch (f) {
      case TemporalFilter.all:
        return 'Toate';
      case TemporalFilter.expired:
        return 'Expirate';
      case TemporalFilter.next7:
        return '7 zile';
      case TemporalFilter.next30:
        return '30 zile';
      case TemporalFilter.next90:
        return '90 zile';
    }
  }
}
