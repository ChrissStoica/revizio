import 'package:flutter_test/flutter_test.dart';

import 'package:revizio/core/notifications/notification_selection.dart';
import 'package:revizio/models/notification_outbox_item.dart';
import 'package:revizio/models/notification_preferences.dart';

void main() {
  final asOf = DateTime(2026, 8, 16);

  OpenInspectionCandidate open({
    required String id,
    required DateTime due,
    int notificationDays = 30,
    bool active = true,
    bool openStatus = true,
    String companyId = 'co-1',
  }) {
    return OpenInspectionCandidate(
      inspectionId: id,
      trackedServiceId: 'ts-$id',
      companyId: companyId,
      dueDate: due,
      notificationDays: notificationDays,
      active: active,
      openStatus: openStatus,
    );
  }

  group('resolveNotificationKind', () {
    test('expired when past due', () {
      expect(
        resolveNotificationKind(
          daysRemaining: -1,
          leadDays: 30,
          urgentDays: 7,
        ),
        NotificationKind.expired,
      );
    });

    test('urgent within urgentDays', () {
      expect(
        resolveNotificationKind(
          daysRemaining: 0,
          leadDays: 30,
          urgentDays: 7,
        ),
        NotificationKind.urgent,
      );
      expect(
        resolveNotificationKind(
          daysRemaining: 7,
          leadDays: 30,
          urgentDays: 7,
        ),
        NotificationKind.urgent,
      );
    });

    test('approaching between urgent and lead', () {
      expect(
        resolveNotificationKind(
          daysRemaining: 8,
          leadDays: 30,
          urgentDays: 7,
        ),
        NotificationKind.approaching,
      );
      expect(
        resolveNotificationKind(
          daysRemaining: 30,
          leadDays: 30,
          urgentDays: 7,
        ),
        NotificationKind.approaching,
      );
    });

    test('null outside lead window', () {
      expect(
        resolveNotificationKind(
          daysRemaining: 31,
          leadDays: 30,
          urgentDays: 7,
        ),
        isNull,
      );
    });
  });

  group('candidatesForInspection', () {
    const prefs = NotificationPreferenceFlags(
      emailEnabled: true,
      inAppEnabled: true,
    );

    test('selects provider open inspection in threshold', () {
      final list = candidatesForInspection(
        inspection: open(
          id: 'insp-1',
          due: DateTime(2026, 8, 26), // 10 days
        ),
        prefs: prefs,
        asOf: asOf,
      );
      expect(list, hasLength(2));
      expect(list.every((c) => c.kind == NotificationKind.approaching), isTrue);
      expect(
        list.map((c) => c.channel).toSet(),
        {
          NotificationChannel.email,
          NotificationChannel.inApp,
        },
      );
    });

    test('selects beneficiary-owned obligation (same selection rules)', () {
      final list = candidatesForInspection(
        inspection: open(
          id: 'insp-own',
          due: DateTime(2026, 8, 10), // expired
          companyId: 'beneficiary-co',
        ),
        prefs: prefs,
        asOf: asOf,
      );
      expect(list, isNotEmpty);
      expect(list.first.kind, NotificationKind.expired);
      expect(list.first.companyId, 'beneficiary-co');
    });

    test('skips future inspections outside threshold', () {
      final list = candidatesForInspection(
        inspection: open(
          id: 'insp-far',
          due: DateTime(2026, 12, 1),
        ),
        prefs: prefs,
        asOf: asOf,
      );
      expect(list, isEmpty);
    });

    test('skips completed/cancelled (openStatus false)', () {
      final list = candidatesForInspection(
        inspection: open(
          id: 'insp-done',
          due: DateTime(2026, 8, 10),
          openStatus: false,
        ),
        prefs: prefs,
        asOf: asOf,
      );
      expect(list, isEmpty);
    });

    test('skips inactive tracked services', () {
      final list = candidatesForInspection(
        inspection: open(
          id: 'insp-inactive',
          due: DateTime(2026, 8, 10),
          active: false,
        ),
        prefs: prefs,
        asOf: asOf,
      );
      expect(list, isEmpty);
    });

    test('respects preference flags (email off, expired off)', () {
      const gated = NotificationPreferenceFlags(
        emailEnabled: false,
        inAppEnabled: true,
        notifyExpired: false,
        notifyUrgent: true,
        notifyApproaching: true,
      );
      final expired = candidatesForInspection(
        inspection: open(id: 'e1', due: DateTime(2026, 8, 1)),
        prefs: gated,
        asOf: asOf,
      );
      expect(expired, isEmpty);

      final urgent = candidatesForInspection(
        inspection: open(id: 'u1', due: DateTime(2026, 8, 18)),
        prefs: gated,
        asOf: asOf,
      );
      expect(urgent, hasLength(1));
      expect(urgent.single.channel, NotificationChannel.inApp);
      expect(urgent.single.kind, NotificationKind.urgent);
    });

    test('leadDaysOverride shortens window', () {
      const gated = NotificationPreferenceFlags(
        emailEnabled: false,
        inAppEnabled: true,
        leadDaysOverride: 10,
      );
      final outside = candidatesForInspection(
        inspection: open(
          id: 'lead',
          due: DateTime(2026, 8, 30), // 14 days, service lead 30
          notificationDays: 30,
        ),
        prefs: gated,
        asOf: asOf,
      );
      expect(outside, isEmpty);
    });
  });

  group('idempotency', () {
    test('keys are unique per inspection+kind+channel', () {
      final a = notificationIdempotencyKey(
        inspectionId: 'i1',
        kind: NotificationKind.urgent,
        channel: NotificationChannel.email,
      );
      final b = notificationIdempotencyKey(
        inspectionId: 'i1',
        kind: NotificationKind.urgent,
        channel: NotificationChannel.inApp,
      );
      final c = notificationIdempotencyKey(
        inspectionId: 'i1',
        kind: NotificationKind.expired,
        channel: NotificationChannel.email,
      );
      expect({a, b, c}, hasLength(3));
      expect(a, 'i1:urgent:email');
    });

    test('re-enqueue does not duplicate; retry after failure keeps one row', () {
      final sim = IdempotentOutboxSimulator();
      final candidate = candidatesForInspection(
        inspection: open(id: 'insp-dup', due: DateTime(2026, 8, 18)),
        prefs: const NotificationPreferenceFlags(
          emailEnabled: true,
          inAppEnabled: false,
        ),
        asOf: asOf,
      ).single;

      expect(sim.enqueue(candidate, status: 'pending'), isTrue);
      expect(sim.enqueue(candidate, status: 'pending'), isFalse);
      expect(sim.size, 1);

      expect(sim.markFailedForRetry(candidate.idempotencyKey), isTrue);
      expect(sim.statusOf(candidate.idempotencyKey), 'pending');
      expect(sim.enqueue(candidate, status: 'pending'), isFalse);
      expect(sim.size, 1);

      expect(sim.markSent(candidate.idempotencyKey), isTrue);
      expect(sim.enqueue(candidate, status: 'pending'), isFalse);
      expect(sim.markFailedForRetry(candidate.idempotencyKey), isFalse);
      expect(sim.statusOf(candidate.idempotencyKey), 'sent');
    });

    test('dedupeByIdempotencyKey collapses duplicates', () {
      final c = candidatesForInspection(
        inspection: open(id: 'insp-d', due: DateTime(2026, 8, 20)),
        prefs: const NotificationPreferenceFlags(inAppEnabled: true),
        asOf: asOf,
      );
      final merged = dedupeByIdempotencyKey([...c, ...c, ...c]);
      expect(merged, hasLength(c.length));
    });
  });

  group('models', () {
    test('NotificationPreferences JSON round-trip snake_case', () {
      final prefs = NotificationPreferences.fromJson({
        'id': 'p1',
        'company_id': 'c1',
        'email_enabled': true,
        'in_app_enabled': true,
        'notify_approaching': false,
        'notify_urgent': true,
        'notify_expired': true,
        'urgent_days': 5,
        'lead_days_override': 14,
      });
      expect(prefs.emailEnabled, isTrue);
      expect(prefs.notifyApproaching, isFalse);
      expect(prefs.urgentDays, 5);
      expect(prefs.toSupabaseUpdateJson()['lead_days_override'], 14);
    });

    test('NotificationOutboxItem parses payload and unread', () {
      final item = NotificationOutboxItem.fromJson({
        'id': 'o1',
        'company_id': 'c1',
        'service_inspection_id': 'si1',
        'tracked_service_id': 'ts1',
        'channel': 'in_app',
        'kind': 'urgent',
        'idempotency_key': 'si1:urgent:in_app',
        'status': 'sent',
        'payload': {
          'service_title': 'Extinctoare',
          'days_remaining': 3,
        },
        'read_at': null,
      });
      expect(item.isUnread, isTrue);
      expect(item.serviceTitle, 'Extinctoare');
      expect(item.daysRemaining, 3);
      expect(item.kind, NotificationKind.urgent);
    });
  });

  group('tenant isolation contract', () {
    test('candidates carry company_id from inspection owner', () {
      final provider = candidatesForInspection(
        inspection: open(
          id: 'p',
          due: DateTime(2026, 8, 18),
          companyId: 'provider-a',
        ),
        prefs: const NotificationPreferenceFlags(inAppEnabled: true),
        asOf: asOf,
      );
      final beneficiary = candidatesForInspection(
        inspection: open(
          id: 'b',
          due: DateTime(2026, 8, 18),
          companyId: 'beneficiary-b',
        ),
        prefs: const NotificationPreferenceFlags(inAppEnabled: true),
        asOf: asOf,
      );
      expect(provider.single.companyId, 'provider-a');
      expect(beneficiary.single.companyId, 'beneficiary-b');
      expect(
        provider.single.idempotencyKey,
        isNot(beneficiary.single.idempotencyKey),
      );
    });
  });
}
