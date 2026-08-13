import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:revizio/core/utils/date_math.dart';
import 'package:revizio/core/utils/revision_status.dart';
import 'package:revizio/data/legacy_revision_converter.dart';
import 'package:revizio/data/local_store.dart';
import 'package:revizio/models/inspection_operational_status.dart';
import 'package:revizio/models/service_inspection.dart';
import 'package:revizio/models/service_revision.dart';
import 'package:revizio/models/tracked_service.dart';

void main() {
  group('addCalendarMonths', () {
    test('12.08.2026 + 12 months = 12.08.2027', () {
      final next = addCalendarMonths(DateTime(2026, 8, 12), 12);
      expect(next, DateTime(2026 + 1, 8, 12));
    });

    test('clamps end-of-month days', () {
      final next = addCalendarMonths(DateTime(2026, 1, 31), 1);
      expect(next, DateTime(2026, 2, 28));
    });
  });

  group('temporal status', () {
    final now = DateTime(2026, 8, 12);

    test('past due → expired', () {
      expect(
        statusForDate(DateTime(2026, 8, 1), now: now),
        RevisionStatus.expired,
      );
    });

    test('0–7 → urgent', () {
      expect(
        statusForDate(DateTime(2026, 8, 15), now: now),
        RevisionStatus.urgent,
      );
    });

    test('8–30 → soon', () {
      expect(
        statusForDate(DateTime(2026, 9, 1), now: now),
        RevisionStatus.soon,
      );
    });

    test('31–90 → upcoming', () {
      expect(
        statusForDate(DateTime(2026, 10, 1), now: now),
        RevisionStatus.upcoming,
      );
    });

    test('>90 → active', () {
      expect(
        statusForDate(DateTime(2027, 1, 1), now: now),
        RevisionStatus.active,
      );
    });
  });

  group('complete inspection locally', () {
    test('keeps completed row and creates next due date', () async {
      SharedPreferences.setMockInitialValues({});
      final store = await LocalStore.create();

      final service = TrackedService(
        id: 'ts1',
        customerId: 'c1',
        title: 'Împământare',
        location: 'Depozit',
        recurrenceMonths: 12,
        serviceTypeName: 'Verificare instalație împământare',
      );
      final open = ServiceInspection(
        id: 'i1',
        trackedServiceId: 'ts1',
        dueDate: DateTime(2026, 8, 12),
        status: InspectionOperationalStatus.scheduled,
        scheduledDate: DateTime(2026, 8, 10, 10),
      );

      await store.saveWorkflow(
        customers: const [],
        trackedServices: [service],
        inspections: [open],
      );

      final completedDate = DateTime(2026, 8, 12);
      final completed = open.copyWith(
        status: InspectionOperationalStatus.completed,
        completedDate: completedDate,
      );
      final next = ServiceInspection(
        id: 'i2',
        trackedServiceId: 'ts1',
        dueDate: addCalendarMonths(completedDate, service.recurrenceMonths),
        status: InspectionOperationalStatus.toContact,
      );

      await store.saveInspections([completed, next]);
      final loaded = store.loadInspectionsRaw();

      expect(loaded, hasLength(2));
      final done = loaded.firstWhere((i) => i.id == 'i1');
      final created = loaded.firstWhere((i) => i.id == 'i2');
      expect(done.status, InspectionOperationalStatus.completed);
      expect(done.completedDate, completedDate);
      expect(created.status, InspectionOperationalStatus.toContact);
      expect(created.dueDate, DateTime(2027, 8, 12));
    });
  });

  group('legacy conversion', () {
    test('maps revision to tracked service + history/current inspections', () {
      final revision = ServiceRevision(
        id: 'r1',
        customerId: 'c1',
        title: 'Test',
        category: 'Verificare pompe',
        location: 'Sibiu',
        lastInspectionDate: DateTime(2025, 8, 12),
        nextInspectionDate: DateTime(2026, 8, 12),
        recurrenceMonths: 12,
        contacted: true,
      );

      final converted = LegacyRevisionConverter.fromRevisions([revision]);
      expect(converted.services, hasLength(1));
      expect(converted.services.first.id, 'r1');
      expect(converted.inspections.length, greaterThanOrEqualTo(2));
      expect(
        converted.inspections.any(
          (i) => i.status == InspectionOperationalStatus.completed,
        ),
        isTrue,
      );
      expect(
        converted.inspections.any(
          (i) => i.status == InspectionOperationalStatus.contacted,
        ),
        isTrue,
      );
    });
  });

  group('company isolation contract', () {
    test('supabase payloads include company_id from caller, not from UI-only fields',
        () {
      final draft = ServiceInspection(
        id: 'x',
        companyId: 'company-from-profile',
        trackedServiceId: 'ts1',
        dueDate: DateTime(2026, 8, 12),
        status: InspectionOperationalStatus.toContact,
      );
      final json = draft.toSupabaseJson();
      expect(json['company_id'], 'company-from-profile');
      expect(json.containsKey('customer_id'), isFalse);
    });
  });
}
