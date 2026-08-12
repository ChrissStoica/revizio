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

  Map<DateTime, List<ServiceRevision>> _revisionsByDay(
    List<ServiceRevision> revisions,
  ) {
    final map = <DateTime, List<ServiceRevision>>{};
    for (final revision in revisions) {
      final key = _dateOnly(revision.nextInspectionDate);
      map.putIfAbsent(key, () => []).add(revision);
    }
    for (final list in map.values) {
      list.sort((a, b) => a.title.compareTo(b.title));
    }
    return map;
  }

  List<ServiceRevision> _forSelectedDay(
    Map<DateTime, List<ServiceRevision>> byDay,
  ) {
    return byDay[_selectedDay] ?? const [];
  }

  void _showRevisionDetails(
    BuildContext context,
    ServiceRevision revision,
    Customer? customer,
  ) {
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
            if (customer != null) ...[
              Text('Client: ${customer.companyName}'),
              const SizedBox(height: 8),
            ],
            Text('Categorie: ${revision.category}'),
            const SizedBox(height: 8),
            Text('Locație: ${revision.location}'),
            const SizedBox(height: 8),
            Text(
              'Ultima verificare: ${formatDate(revision.lastInspectionDate)}',
            ),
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
          ],
        ),
        actions: [
          if (customer != null)
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                context.go('/customers/${customer.id}');
              },
              child: const Text('Vezi client'),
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
    final revisions = ref.watch(revisionsProvider);
    final customers = ref.watch(customersProvider);
    final byDay = _revisionsByDay(revisions);
    final selectedRevisions = _forSelectedDay(byDay);
    final padding = contentPaddingFor(context);

    Customer? customerOf(String id) {
      try {
        return customers.firstWhere((c) => c.id == id);
      } catch (_) {
        return null;
      }
    }

    return ColoredBox(
      color: AppColors.surface,
      child: ListView(
        padding: EdgeInsets.all(padding),
        children: [
          PageHeader(
            title: 'Calendar',
            subtitle: 'Revizii programate pe zile, pe baza datelor salvate.',
            actions: [
              OutlinedButton.icon(
                onPressed: _goToToday,
                icon: const Icon(Icons.today_outlined),
                label: const Text('Azi'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SectionCard(
            child: Column(
              children: [
                _MonthHeader(
                  month: _visibleMonth,
                  onPrevious: _previousMonth,
                  onNext: _nextMonth,
                ),
                const SizedBox(height: 16),
                _WeekdayHeader(),
                const SizedBox(height: 8),
                _MonthGrid(
                  visibleMonth: _visibleMonth,
                  selectedDay: _selectedDay,
                  revisionsByDay: byDay,
                  onSelectDay: (day) {
                    setState(() {
                      _selectedDay = day;
                      if (day.month != _visibleMonth.month ||
                          day.year != _visibleMonth.year) {
                        _visibleMonth = DateTime(day.year, day.month);
                      }
                    });
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Revizii pe ${formatDate(_selectedDay)}',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          if (selectedRevisions.isEmpty)
            const SectionCard(
              child: EmptyState(
                icon: Icons.event_available_outlined,
                title: 'Nicio revizie în această zi',
                subtitle:
                    'Selectează o zi marcată pe calendar pentru a vedea programările.',
              ),
            )
          else
            ...[
              for (final revision in selectedRevisions) ...[
                _CalendarRevisionCard(
                  revision: revision,
                  customer: customerOf(revision.customerId),
                  onDetails: () => _showRevisionDetails(
                    context,
                    revision,
                    customerOf(revision.customerId),
                  ),
                  onOpenCustomer: () {
                    final customer = customerOf(revision.customerId);
                    if (customer == null) return;
                    context.go('/customers/${customer.id}');
                  },
                ),
                const SizedBox(height: 12),
              ],
            ],
        ],
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final label = '${_monthNamesRo[month.month - 1]} ${month.year}';
    return Row(
      children: [
        IconButton(
          tooltip: 'Luna anterioară',
          onPressed: onPrevious,
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Luna următoare',
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

class _WeekdayHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final label in _weekdayLabels)
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
      ],
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.visibleMonth,
    required this.selectedDay,
    required this.revisionsByDay,
    required this.onSelectDay,
  });

  final DateTime visibleMonth;
  final DateTime selectedDay;
  final Map<DateTime, List<ServiceRevision>> revisionsByDay;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final firstOfMonth = DateTime(visibleMonth.year, visibleMonth.month);
    // Monday = 1 ... Sunday = 7 in DateTime.weekday
    final leadingEmpty = firstOfMonth.weekday - 1;
    final daysInMonth =
        DateTime(visibleMonth.year, visibleMonth.month + 1, 0).day;
    final totalCells = leadingEmpty + daysInMonth;
    final rows = ((totalCells + 6) ~/ 7);

    final today = _dateOnly(DateTime.now());

    return Column(
      children: [
        for (var row = 0; row < rows; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final index = row * 7 + col;
                        final dayNumber = index - leadingEmpty + 1;
                        if (dayNumber < 1 || dayNumber > daysInMonth) {
                          return const SizedBox(height: 48);
                        }
                        final day = DateTime(
                          visibleMonth.year,
                          visibleMonth.month,
                          dayNumber,
                        );
                        final count = revisionsByDay[day]?.length ?? 0;
                        final selected = _isSameDay(day, selectedDay);
                        final isToday = _isSameDay(day, today);

                        return _DayCell(
                          day: dayNumber,
                          selected: selected,
                          isToday: isToday,
                          revisionCount: count,
                          onTap: () => onSelectDay(day),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.selected,
    required this.isToday,
    required this.revisionCount,
    required this.onTap,
  });

  final int day;
  final bool selected;
  final bool isToday;
  final int revisionCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasRevisions = revisionCount > 0;

    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: selected
            ? AppColors.primary
            : hasRevisions
                ? AppColors.primary.withValues(alpha: 0.08)
                : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 48,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$day',
                  style: TextStyle(
                    fontWeight: selected || isToday
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: selected
                        ? Colors.white
                        : isToday
                            ? AppColors.primary
                            : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 6,
                  child: hasRevisions
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < revisionCount.clamp(1, 3); i++)
                              Container(
                                width: 5,
                                height: 5,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 1),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: selected
                                      ? Colors.white
                                      : AppColors.primary,
                                ),
                              ),
                          ],
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarRevisionCard extends StatelessWidget {
  const _CalendarRevisionCard({
    required this.revision,
    required this.customer,
    required this.onDetails,
    required this.onOpenCustomer,
  });

  final ServiceRevision revision;
  final Customer? customer;
  final VoidCallback onDetails;
  final VoidCallback onOpenCustomer;

  @override
  Widget build(BuildContext context) {
    final status = statusForDate(revision.nextInspectionDate);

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
          if (customer != null) ...[
            const SizedBox(height: 4),
            Text(
              customer!.companyName,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: onDetails,
                  child: const Text('Detalii'),
                ),
                if (customer != null)
                  OutlinedButton.icon(
                    onPressed: onOpenCustomer,
                    icon: const Icon(Icons.business_outlined, size: 18),
                    label: const Text('Client'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
