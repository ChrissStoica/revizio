import 'package:flutter_test/flutter_test.dart';

import 'package:revizio/data/service_types_repository.dart';
import 'package:revizio/models/service_type.dart';

void main() {
  test('default catalog has five editable starter types', () {
    expect(ServiceTypesRepository.defaultCatalog, hasLength(5));
    expect(
      ServiceTypesRepository.defaultCatalog.map((e) => e.name),
      containsAll([
        'Verificare instalație electrică',
        'Verificare extinctoare',
      ]),
    );
  });

  test('ServiceTypeInUseException exposes usage', () {
    final error = ServiceTypeInUseException('Pompe', 3);
    expect(error.usageCount, 3);
    expect(error.toString(), contains('Pompe'));
  });

  test('ServiceType json roundtrip keeps defaults', () {
    final type = ServiceType.fromJson({
      'id': 't1',
      'company_id': 'c1',
      'name': 'Test',
      'default_recurrence_months': 6,
      'default_notification_days': 14,
      'active': false,
    });
    expect(type.defaultRecurrenceMonths, 6);
    expect(type.active, isFalse);
    expect(type.toSupabaseJson()['name'], 'Test');
  });
}
