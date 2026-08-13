import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/breakpoints.dart';
import '../../core/utils/revision_status.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/customer.dart';
import '../../navigation/app_router.dart';
import '../../providers/app_providers.dart';
import 'widgets/attention_list.dart';
import 'widgets/kpi_cards.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customers = ref.watch(customersProvider);
    final revisions = ref.watch(revisionsProvider);
    final padding = contentPaddingFor(context);

    final expired = revisions
        .where((r) => daysRemainingUntil(r.nextInspectionDate) < 0)
        .length;
    final in7 = revisions.where((r) {
      final d = daysRemainingUntil(r.nextInspectionDate);
      return d >= 0 && d <= 7;
    }).length;
    final in30 = revisions.where((r) {
      final d = daysRemainingUntil(r.nextInspectionDate);
      return d >= 0 && d <= 30;
    }).length;

    final attention = [...revisions]
      ..sort((a, b) => a.nextInspectionDate.compareTo(b.nextInspectionDate));
    final attentionItems = attention
        .where((r) => daysRemainingUntil(r.nextInspectionDate) <= 30)
        .toList();

    Customer? findCustomer(String id) {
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
          const PageHeader(
            title: 'Bun venit în Revizio',
            subtitle:
                'Urmărește reviziile clienților și nu mai pierde lucrări recurente.',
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
                    customerOf: findCustomer,
                    onViewCustomer: (customerId) =>
                        context.go('/customers/$customerId'),
                    onMarkContacted: (revisionId) async {
                      try {
                        await ref
                            .read(appStateProvider.notifier)
                            .markRevisionContacted(revisionId);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Revizie marcată ca contactată ✓'),
                            behavior: SnackBarBehavior.floating,
                            duration: Duration(seconds: 2),
                          ),
                        );
                      } catch (_) {}
                    },
                    onSchedule: (revision) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Programare: ${revision.title} (demo)',
                          ),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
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
