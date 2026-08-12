import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:revizio/main.dart';

void main() {
  testWidgets('Revizio app shows dashboard welcome', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const ProviderScope(child: RevizioApp()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bun venit în Revizio'), findsOneWidget);
    expect(find.text('Dashboard'), findsWidgets);
  });
}
