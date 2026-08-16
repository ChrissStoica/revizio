import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/customer.dart';
import '../../models/service_inspection.dart';
import '../../models/tracked_service.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';

const _weekdayLabels = ['Lu', 'Ma', 'Mi', 'Jo', 'Vi', 'Sâ', 'Du'];

const _monthNamesRo = [
  'Ianuarie',
  'Februarie',
  'Martie',
  'Aprilie',
  'Mai',
  'Iunie',
  'Iulie',
  'August',
  'Septembrie',
  'Octombrie',
  'Noiembrie',
  'Decembrie',
];

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

enum CalendarEventKind { due, scheduled }

class CalendarEvent {
  const CalendarEvent({
    required this.kind,
    required this.date,
    required this.service,
    required this.inspection,
    this.customer,
  });

  final CalendarEventKind kind;
  final DateTime date;
  final TrackedService service;
  final ServiceInspection inspection;
  final Customer? customer;

  String get kindLabel =>
      kind == CalendarEventKind.due ? 'Scadență' : 'Programare';
}

class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  late DateTime _visibleMonth;
  late DateTime _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _visibleMonth = DateTime(now.year, now.month);
    _selectedDay = _dateOnly(now);
  }

  void _previousMonth() {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month - 1);
    });
  }

  void _nextMonth() {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + 1);
    });
  }

  void _goToToday() {
    final now = DateTime.now();
    setState(() {
      _visibleMonth = DateTime(now.year, now.month);
      _selectedDay = _dateOnly(now);
    });
  }

  List<CalendarEvent> _buildEvents({
    required List<TrackedService> services,
    required List<ServiceInspection> inspections,
    required List<Customer> customers,
  }) {
    Customer? customerOf(String? id) {
      if (id == null || id.isEmpty) return null;
      try {
        return customers.firstWhere((c) => c.id == id);
      } catch (_) {
        return null;
      }
    }

    TrackedService? serviceOf(String id) {
      try {
        return services.firstWhere((s) => s.id == id);
      } catch (_) {
        return null;
      }
    }

    final events = <CalendarEvent>[];
    for (final inspection in inspections) {
      if (!inspection.status.isOpen) continue;

      final service = serviceOf(inspection.trackedServiceId);
      if (service == null || !service.active) continue;
      // Workspace filter applied via overviews elsewhere; mirror here.
      final customer = customerOf(service.customerId);

      events.add(
        CalendarEvent(
          kind: CalendarEventKind.due,
          date: _dateOnly(inspection.dueDate),
          service: service,
          inspection: inspection,
          customer: customer,
        ),
      );

      if (inspection.scheduledDate != null) {
        events.add(
          CalendarEvent(
            kind: CalendarEventKind.scheduled,
            date: _dateOnly(inspection.scheduledDate!),
            service: service,
            inspection: inspection,
            customer: customer,
          ),
        );
      }
    }
    return events;
  }

  Map<DateTime, List<CalendarEvent>> _eventsByDay(List<CalendarEvent> events) {
    final map = <DateTime, List<CalendarEvent>>{};
    for (final event in events) {
      map.putIfAbsent(event.date, () => []).add(event);
    }
    for (final list in map.values) {
      list.sort((a, b) {
        final byKind = a.kind.index.compareTo(b.kind.index);
        if (byKind != 0) return byKind;
        return a.service.title.compareTo(b.service.title);
      });
    }
    return map;
  }

  void _showEventDetails(BuildContext context, CalendarEvent event) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(event.service.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (event.customer != null) ...[
              Text('Client: ${event.customer!.companyName}'),
              const SizedBox(height: 8),
            ],
            Text('Tip eveniment: ${event.kindLabel}'),
            const SizedBox(height: 8),
            Text('Data: ${formatDate(event.date)}'),
            if (event.kind == CalendarEventKind.scheduled &&
                event.inspection.scheduledDate != null) ...[
              const SizedBox(height: 8),
              Text(
                'Ora: ${formatDateTime(event.inspection.scheduledDate!)}',
              ),
            ],
            const SizedBox(height: 8),
            Text('Scadență: ${formatDate(event.inspection.dueDate)}'),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('Status: '),
                OperationalBadge(status: event.inspection.status),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              context.go(
                trackedServiceDetailPath(event.service),
              );
            },
            child: const Text('Vezi detalii'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Închide'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final customers = ref.watch(customersProvider);
    final overviews = ref.watch(trackedServiceOverviewsProvider);
    final services = [
      for (final o in overviews) o.service,
    ];
    final inspections = ref.watch(serviceInspectionsProvider);
    final events = _buildEvents(
      services: services,
      inspections: inspections,
      customers: customers,
    );
    final byDay = _eventsByDay(events);
    final selected = byDay[_selectedDay] ?? const <CalendarEvent>[];
    final padding = contentPaddingFor(context);

    return ColoredBox(
      color: AppColors.surface,
      child: ListView(
        padding: EdgeInsets.all(padding),
        children: [
          PageHeader(
            title: 'Calendar',
            subtitle: 'Scadențe și programări pe lună.',
            actions: [
              OutlinedButton(
                onPressed: _goToToday,
                child: const Text('Azi'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: const [
              _LegendDot(
                color: AppColors.primary,
                label: 'Scadență',
              ),
              _LegendDot(
                color: Color(0xFF0D9488),
                label: 'Programare',
              ),
            ],
          ),
          const SizedBox(height: 16),
          SectionCard(
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: _previousMonth,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Text(
                        '${_monthNamesRo[_visibleMonth.month - 1]} ${_visibleMonth.year}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _nextMonth,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.center,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            for (final label in _weekdayLabels)
                              Expanded(
                                child: Center(
                                  child: Text(
                                    label,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        _MonthGrid(
                          visibleMonth: _visibleMonth,
                          selectedDay: _selectedDay,
                          byDay: byDay,
                          onSelect: (day) =>
                              setState(() => _selectedDay = day),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Evenimente pe ${formatDate(_selectedDay)}',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          if (selected.isEmpty)
            const SectionCard(
              child: EmptyState(
                icon: Icons.event_busy_outlined,
                title: 'Niciun eveniment în această zi',
              ),
            )
          else
            ...selected.map(
              (event) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SectionCard(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: event.kind == CalendarEventKind.due
                          ? AppColors.primary.withValues(alpha: 0.15)
                          : const Color(0xFFCCFBF1),
                      child: Icon(
                        event.kind == CalendarEventKind.due
                            ? Icons.flag_outlined
                            : Icons.event_available_outlined,
                        color: event.kind == CalendarEventKind.due
                            ? AppColors.primary
                            : const Color(0xFF0D9488),
                      ),
                    ),
                    title: Text(event.service.title),
                    subtitle: Text(
                      '${event.customer?.companyName ?? '—'} · ${event.kindLabel}',
                    ),
                    trailing: OperationalBadge(status: event.inspection.status),
                    onTap: () => _showEventDetails(context, event),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(color: AppColors.textSecondary)),
      ],
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.visibleMonth,
    required this.selectedDay,
    required this.byDay,
    required this.onSelect,
  });

  final DateTime visibleMonth;
  final DateTime selectedDay;
  final Map<DateTime, List<CalendarEvent>> byDay;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(visibleMonth.year, visibleMonth.month, 1);
    final daysInMonth =
        DateTime(visibleMonth.year, visibleMonth.month + 1, 0).day;
    final startWeekday = first.weekday; // 1=Mon
    final leading = startWeekday - 1;
    final totalCells = ((leading + daysInMonth + 6) ~/ 7) * 7;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: totalCells,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        mainAxisExtent: 52,
      ),
      itemBuilder: (context, index) {
        final dayNum = index - leading + 1;
        if (dayNum < 1 || dayNum > daysInMonth) {
          return const SizedBox.shrink();
        }
        final day = DateTime(visibleMonth.year, visibleMonth.month, dayNum);
        final events = byDay[day] ?? const <CalendarEvent>[];
        final selected = _isSameDay(day, selectedDay);
        final hasDue = events.any((e) => e.kind == CalendarEventKind.due);
        final hasScheduled =
            events.any((e) => e.kind == CalendarEventKind.scheduled);

        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => onSelect(day),
          child: Container(
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.primary.withValues(alpha: 0.1)
                  : null,
              borderRadius: BorderRadius.circular(8),
              border: selected
                  ? Border.all(color: AppColors.primary)
                  : Border.all(color: AppColors.border.withValues(alpha: 0.5)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$dayNum',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    if (hasDue)
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    if (hasDue && hasScheduled) const SizedBox(width: 3),
                    if (hasScheduled)
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFF0D9488),
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
