import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/notifications/notification_selection.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/notification_outbox_item.dart';
import '../../navigation/app_router.dart';
import '../../providers/notification_providers.dart';

class NotificationsInboxPage extends ConsumerWidget {
  const NotificationsInboxPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final padding = contentPaddingFor(context);
    final async = ref.watch(inAppNotificationsProvider);
    final dateFmt = DateFormat('dd.MM.yyyy');

    return ColoredBox(
      color: AppColors.surface,
      child: RefreshIndicator(
        onRefresh: () async {
          await ref.read(inAppNotificationsProvider.notifier).refresh();
        },
        child: ListView(
          padding: EdgeInsets.all(padding),
          children: [
            const PageHeader(
              title: 'Notificări',
              subtitle: 'Alerte pe scadențele deschise din firma ta.',
            ),
            const SizedBox(height: 16),
            async.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Text(
                'Nu am putut încărca alertele: $e',
                style: const TextStyle(color: AppColors.kpiExpired),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const EmptyState(
                    title: 'Nicio alertă',
                    subtitle:
                        'Nu există scadențe în pragurile de notificare sau '
                        'alertele în aplicație sunt dezactivate.',
                    icon: Icons.notifications_none_outlined,
                  );
                }
                return Column(
                  children: [
                    for (final item in items) ...[
                      _NotificationTile(
                        item: item,
                        dateFmt: dateFmt,
                        onTap: () {
                          // Cloud outbox ids are UUIDs; local synthetic uses
                          // idempotency keys (contain ':').
                          if (item.isUnread && !item.id.contains(':')) {
                            ref
                                .read(inAppNotificationsProvider.notifier)
                                .markRead(item.id);
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.item,
    required this.dateFmt,
    this.onTap,
  });

  final NotificationOutboxItem item;
  final DateFormat dateFmt;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dueRaw = item.payload['due_date'] as String?;
    final due = dueRaw != null ? DateTime.tryParse(dueRaw) : null;
    final days = item.daysRemaining;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                _iconFor(item.kind),
                color: _colorFor(item.kind),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.serviceTitle,
                      style: TextStyle(
                        fontWeight:
                            item.isUnread ? FontWeight.w700 : FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _kindLabel(item.kind),
                      style: TextStyle(
                        color: _colorFor(item.kind),
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (due != null) 'Scadență ${dateFmt.format(due)}',
                        if (days != null) '($days zile)',
                      ].join(' '),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              if (item.isUnread)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 6),
                  decoration: BoxDecoration(
                    color: _colorFor(item.kind),
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _kindLabel(NotificationKind kind) {
    switch (kind) {
      case NotificationKind.expired:
        return 'Expirat';
      case NotificationKind.urgent:
        return 'Urgent';
      case NotificationKind.approaching:
        return 'Se apropie scadența';
    }
  }

  IconData _iconFor(NotificationKind kind) {
    switch (kind) {
      case NotificationKind.expired:
        return Icons.error_outline;
      case NotificationKind.urgent:
        return Icons.warning_amber_outlined;
      case NotificationKind.approaching:
        return Icons.schedule;
    }
  }

  Color _colorFor(NotificationKind kind) {
    switch (kind) {
      case NotificationKind.expired:
        return AppColors.kpiExpired;
      case NotificationKind.urgent:
        return AppColors.kpiUrgent;
      case NotificationKind.approaching:
        return AppColors.kpiSoon;
    }
  }
}
