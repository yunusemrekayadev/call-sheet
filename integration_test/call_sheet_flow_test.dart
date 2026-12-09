import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:call_sheet/main.dart' as app;

Future<void> waitFor(WidgetTester tester, Finder finder) async {
  final deadline = Stopwatch()..start();
  while (finder.evaluate().isEmpty &&
      deadline.elapsed < const Duration(seconds: 16)) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsOneWidget);
}

Future<void> tap(
  WidgetTester tester,
  Finder finder, {
  bool scroll = false,
}) async {
  if (scroll && finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      240,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await waitFor(tester, finder);
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 450));
}

Future<void> access(WidgetTester tester, String value, String role) async {
  await tap(tester, find.byTooltip('Settings'));
  await tester.enterText(find.byKey(const Key('access-token')), value);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump(const Duration(milliseconds: 350));
  await tap(tester, find.widgetWithText(FilledButton, 'Connect'));
  await waitFor(tester, find.text(role));
  await tap(tester, find.byTooltip('Back'));
  await waitFor(tester, find.text('Crew call'));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const mode = String.fromEnvironment(
    'CALL_SHEET_BACKEND',
    defaultValue: 'demo',
  );

  if (mode == 'couchdb') {
    testWidgets(
      'an editor publishes through CouchDB and a crew key opens the new plan read-only',
      (tester) async {
        await app.main();
        await waitFor(tester, find.byTooltip('Settings'));
        await access(
          tester,
          'local-fixture-editor-access-key',
          'Editor access',
        );
        await tap(tester, find.text('Draft').first);
        await tap(tester, find.text('Edit draft'));
        final item =
            'Android shooting plan ${DateTime.now().millisecondsSinceEpoch}';
        await tester.enterText(find.byKey(const Key('draft-title')), item);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump(const Duration(milliseconds: 350));
        await tap(tester, find.text('Save draft'), scroll: true);
        await tap(tester, find.text('Publish plan'), scroll: true);
        await waitFor(tester, find.text('Plan published.'));
        await tap(tester, find.text('Published plan'));
        await waitFor(tester, find.text(item));
        await access(tester, 'local-fixture-crew-access-key', 'Crew access');
        expect(find.text(item), findsOneWidget);
        expect(find.text('Draft'), findsNothing);
      },
    );
  } else {
    testWidgets(
      'the Android demo lets crew read the last schedule when offline',
      (tester) async {
        await app.main();
        await waitFor(tester, find.text('Crew call'));
        await tap(tester, find.byTooltip('Settings'));
        await tap(tester, find.text('Simulate an offline connection'));
        await tap(tester, find.byTooltip('Back'));
        await waitFor(tester, find.text('Showing the last published copy'));
        expect(find.text('Crew call'), findsOneWidget);
      },
    );
  }
}
