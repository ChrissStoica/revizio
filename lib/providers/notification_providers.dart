import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/notifications/notification_selection.dart';
import '../data/notification_outbox_repository.dart';
import '../data/notification_preferences_repository.dart';
import '../models/notification_outbox_item.dart';
import '../models/notification_preferences.dart';
import 'app_providers.dart';
import 'auth_providers.dart';

final notificationPreferencesRepositoryProvider =
    Provider<NotificationPreferencesRepository>((ref) {
  return NotificationPreferencesRepository();
});

final notificationOutboxRepositoryProvider =
    Provider<NotificationOutboxRepository>((ref) {
  return NotificationOutboxRepository();
});

const _localPrefsKey = 'revizio_notification_prefs_v1';

NotificationPreferences _defaultLocalPrefs(String companyId) {
  return NotificationPreferences(
    id: 'local',
    companyId: companyId,
    emailEnabled: false,
    inAppEnabled: true,
    notifyApproaching: true,
    notifyUrgent: true,
    notifyExpired: true,
    urgentDays: 7,
  );
}

final notificationPreferencesProvider =
    AsyncNotifierProvider<
        NotificationPreferencesNotifier,
        NotificationPreferences?>(
  NotificationPreferencesNotifier.new,
);

class NotificationPreferencesNotifier
    extends AsyncNotifier<NotificationPreferences?> {
  @override
  Future<NotificationPreferences?> build() async {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final company = await ref.watch(currentCompanyProvider.future);
    if (company == null) {
      if (!cloud) {
        return _loadLocalPrefs('local');
      }
      return null;
    }

    if (!cloud) {
      return _loadLocalPrefs(company.id);
    }

    final repo = ref.read(notificationPreferencesRepositoryProvider);
    return repo.ensureMine();
  }

  Future<void> save(NotificationPreferences prefs) async {
    final cloud = ref.read(supabaseConfiguredProvider);
    state = const AsyncLoading();
    try {
      if (!cloud || prefs.id == 'local') {
        await _saveLocalPrefs(prefs);
        state = AsyncData(prefs);
        return;
      }
      final updated = await ref
          .read(notificationPreferencesRepositoryProvider)
          .update(prefs);
      state = AsyncData(updated);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<NotificationPreferences> _loadLocalPrefs(String companyId) async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString(_localPrefsKey);
    if (raw == null || raw.isEmpty) {
      return _defaultLocalPrefs(companyId);
    }
    try {
      final parts = raw.split('|');
      // email|inApp|approaching|urgent|expired|urgentDays|leadOverrideOrEmpty
      return NotificationPreferences(
        id: 'local',
        companyId: companyId,
        emailEnabled: parts.elementAtOrNull(0) == '1',
        inAppEnabled: parts.elementAtOrNull(1) != '0',
        notifyApproaching: parts.elementAtOrNull(2) != '0',
        notifyUrgent: parts.elementAtOrNull(3) != '0',
        notifyExpired: parts.elementAtOrNull(4) != '0',
        urgentDays: int.tryParse(parts.elementAtOrNull(5) ?? '') ?? 7,
        leadDaysOverride: () {
          final v = parts.elementAtOrNull(6);
          if (v == null || v.isEmpty) return null;
          return int.tryParse(v);
        }(),
      );
    } catch (_) {
      return _defaultLocalPrefs(companyId);
    }
  }

  Future<void> _saveLocalPrefs(NotificationPreferences prefs) async {
    final sp = await SharedPreferences.getInstance();
    final encoded = [
      prefs.emailEnabled ? '1' : '0',
      prefs.inAppEnabled ? '1' : '0',
      prefs.notifyApproaching ? '1' : '0',
      prefs.notifyUrgent ? '1' : '0',
      prefs.notifyExpired ? '1' : '0',
      '${prefs.urgentDays}',
      prefs.leadDaysOverride?.toString() ?? '',
    ].join('|');
    await sp.setString(_localPrefsKey, encoded);
  }
}

final inAppNotificationsProvider =
    AsyncNotifierProvider<InAppNotificationsNotifier, List<NotificationOutboxItem>>(
  InAppNotificationsNotifier.new,
);

class InAppNotificationsNotifier
    extends AsyncNotifier<List<NotificationOutboxItem>> {
  @override
  Future<List<NotificationOutboxItem>> build() async {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final prefs = await ref.watch(notificationPreferencesProvider.future);
    if (prefs == null || !prefs.inAppEnabled) {
      return const [];
    }

    if (!cloud) {
      return _localSyntheticInbox(prefs);
    }

    final company = await ref.watch(currentCompanyProvider.future);
    if (company == null) return const [];

    return ref
        .read(notificationOutboxRepositoryProvider)
        .listInAppForCompany(company.id);
  }

  Future<void> markRead(String id) async {
    final cloud = ref.read(supabaseConfiguredProvider);
    if (!cloud) return;
    await ref.read(notificationOutboxRepositoryProvider).markRead(id);
    ref.invalidateSelf();
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
  }

  List<NotificationOutboxItem> _localSyntheticInbox(
    NotificationPreferences prefs,
  ) {
    final overviews = ref.read(trackedServiceOverviewsProvider);
    final asOf = DateTime.now();
    final items = <NotificationOutboxItem>[];

    for (final overview in overviews) {
      final inspection = overview.currentInspection;
      if (inspection == null) continue;

      final candidates = candidatesForInspection(
        inspection: OpenInspectionCandidate(
          inspectionId: inspection.id,
          trackedServiceId: overview.service.id,
          companyId: overview.service.companyId ?? prefs.companyId,
          dueDate: inspection.dueDate,
          notificationDays: overview.service.notificationDays,
          active: overview.service.active,
          openStatus: inspection.status.isOpen,
        ),
        prefs: prefs.flags,
        asOf: asOf,
      );

      for (final c in candidates) {
        if (c.channel != NotificationChannel.inApp) continue;
        items.add(
          NotificationOutboxItem(
            id: c.idempotencyKey,
            companyId: c.companyId,
            serviceInspectionId: c.inspectionId,
            trackedServiceId: c.trackedServiceId,
            channel: c.channel,
            kind: c.kind,
            idempotencyKey: c.idempotencyKey,
            status: NotificationOutboxStatus.sent,
            payload: {
              'service_title': overview.service.title,
              'days_remaining': c.daysRemaining,
              'due_date':
                  inspection.dueDate.toIso8601String().split('T').first,
            },
            createdAt: asOf,
          ),
        );
      }
    }

    items.sort((a, b) {
      final da = a.daysRemaining ?? 9999;
      final db = b.daysRemaining ?? 9999;
      return da.compareTo(db);
    });
    return items;
  }
}

final unreadInAppCountProvider = Provider<int>((ref) {
  final async = ref.watch(inAppNotificationsProvider);
  return async.maybeWhen(
    data: (items) => items.where((e) => e.isUnread).length,
    orElse: () => 0,
  );
});
