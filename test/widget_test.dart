import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:revizio/data/local_store.dart';
import 'package:revizio/main.dart';
import 'package:revizio/providers/app_providers.dart';

void main() {
  testWidgets('Revizio app shows dashboard welcome', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await LocalStore.create();
    await store.loadOrSeed();

    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
        ],
        child: const RevizioApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bun venit în Revizio'), findsOneWidget);
    expect(find.text('Dashboard'), findsWidgets);
  });
}
