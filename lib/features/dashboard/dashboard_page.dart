import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/breakpoints.dart';
import '../../core/utils/revision_status.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/inspection_operational_status.dart';
import '../../models/tracked_service_overview.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import '../customers/widgets/operational_action_dialogs.dart';
import 'widgets/attention_list.dart';
import 'widgets/kpi_cards.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  Future<void> _primaryAction(
    BuildContext context,
    WidgetRef ref,
    TrackedServiceOverview overview,
  ) async {
    final inspection = overview.currentInspection;
    if (inspection == null) return;
    final notifier = ref.read(appStateProvider.notifier);

    try {
      switch (inspection.status) {
        case InspectionOperationalStatus.toContact:
          final notes = await showDialog<String>(
            context: context,
            builder: (context) => const ContactNotesDialog(),
          );
          if (notes == null) return;
          await notifier.markInspectionContacted(
            inspectionId: inspection.id,
            contactNotes: notes,
          );
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Marcat ca contactat'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        case InspectionOperationalStatus.contacted:
          final result =
              await showDialog<({DateTime scheduledDate, String notes})>(
            context: context,
            builder: (context) => const ScheduleInspectionDialog(),
          );
          if (result == null) return;
          await notifier.scheduleInspection(
            inspectionId: inspection.id,
            scheduledDate: result.scheduledDate,
            notes: result.notes,
          );
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Programare salvată'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        case InspectionOperationalStatus.scheduled:
          final result =
              await showDialog<({DateTime completedDate, String notes})>(
            context: context,
            builder: (context) => const CompleteInspectionDialog(),
          );
          if (result == null) return;
          await notifier.completeInspection(
            inspectionId: inspection.id,
            completedDate: result.completedDate,
            notes: result.notes,
          );
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Revizie efectuată. Următoarea scadență creată.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        case InspectionOperationalStatus.completed:
        case InspectionOperationalStatus.cancelled:
          break;
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customers = ref.watch(customersProvider);
    final overviews = ref.watch(trackedServiceOverviewsProvider);
    final attentionItems = ref.watch(attentionOverviewsProvider);
    final padding = contentPaddingFor(context);

    final openWithDue = overviews.where((o) => o.dueDate != null);
    final expired = openWithDue
        .where((o) => daysRemainingUntil(o.dueDate!) < 0)
        .length;
    final in7 = openWithDue.where((o) {
      final d = daysRemainingUntil(o.dueDate!);
      return d >= 0 && d <= 7;
    }).length;
    final in30 = openWithDue.where((o) {
      final d = daysRemainingUntil(o.dueDate!);
      return d >= 0 && d <= 30;
    }).length;

    return ColoredBox(
      color: AppColors.surface,
      child: ListView(
        padding: EdgeInsets.all(padding),
        children: [
          const PageHeader(
            title: 'Bun venit în Revizio',
            subtitle:
                'Urmărește serviciile recurente și fluxul operațional al reviziilor.',
          ),
          const SizedBox(height: 28),
          KpiCards(
            expired: expired,
            dueIn7Days: in7,
            dueIn30Days: in30,
            activeCustomers: customers.length,
          ),
          const SizedBox(height: 28),
          SectionCard(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Necesită atenție',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.go('/revisions'),
                        child: const Text('Vezi toate'),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                if (attentionItems.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: EmptyState(
                      icon: Icons.check_circle_outline,
                      title: 'Nicio revizie urgentă',
                      subtitle: 'Totul este în regulă pentru moment.',
                    ),
                  )
                else
                  AttentionList(
                    items: attentionItems,
                    onViewCustomer: (customerId) =>
                        context.go('/customers/$customerId'),
                    onPrimaryAction: (overview) =>
                        _primaryAction(context, ref, overview),
                    onOpenDetails: (overview) => context.go(
                      '/customers/${overview.service.customerId}/services/${overview.service.id}',
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: isMobile(context) ? 24 : 8),
        ],
      ),
    );
  }
}
