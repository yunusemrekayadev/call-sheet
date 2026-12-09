import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart' show databaseFactoryMemory;
import 'package:call_sheet/core/bootstrap.dart';
import 'package:call_sheet/core/preferences.dart';
import 'package:call_sheet/features/sheet/data/local_store.dart';
import 'package:call_sheet/features/sheet/data/remote_sheet.dart';
import 'package:call_sheet/features/sheet/presentation/sheet_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:call_sheet/sheet_app.dart';

Future<void> open(WidgetTester tester) async {
  final key = await AesGcm.with256bits().newSecretKey();
  final db = await databaseFactoryMemory.openDatabase(
    'widget-${identityHashCode(tester)}',
  );
  final services = sheetServices(
    DemoRemote(),
    EncryptedSheetStore(db, key),
    DemoTokenStore(),
    const Preferences(null),
  );
  addTearDown(services.reset);
  await tester.pumpWidget(CallSheetApp(services: services));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      target,
      250,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> saveDraft(WidgetTester tester, String title) async {
  await tap(tester, find.text('Draft').first);
  await tap(tester, find.text('Edit draft'));
  await tester.enterText(find.byKey(const Key('draft-title')), title);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tap(tester, find.text('Save draft'));
}

void main() {
  testWidgets(
    'draft edits are separate from the published view and can publish offline later',
    (tester) async {
      tester.view.physicalSize = const Size(375, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await open(tester);
      expect(find.text('The Quiet Hours'), findsOneWidget);
      await saveDraft(tester, 'Morning Pickup');
      expect(find.text('Morning Pickup'), findsOneWidget);

      await tap(tester, find.byTooltip('Settings'));
      await tap(tester, find.text('Simulate an offline connection'));
      await tap(tester, find.byTooltip('Back'));
      await tap(tester, find.text('Published plan'));
      expect(find.text('Showing the last published copy'), findsOneWidget);
      expect(find.text('The Quiet Hours'), findsOneWidget);

      await tap(tester, find.text('Draft').first);
      await tap(tester, find.text('Publish plan'));
      expect(find.textContaining('Could not reach'), findsOneWidget);
      final context = tester.element(find.text('Publish plan'));
      expect(
        context.read<SheetCubit>().state.snapshot.draft?.plan.title,
        'Morning Pickup',
      );

      await tap(tester, find.byTooltip('Settings'));
      await tap(tester, find.text('Simulate an offline connection'));
      await tap(tester, find.byTooltip('Back'));
      await tap(tester, find.text('Publish plan'));
      await tap(tester, find.text('Published plan'));
      expect(find.text('Morning Pickup'), findsOneWidget);
    },
  );

  testWidgets(
    'reviewing the published plan and confirming keeps an outdated draft',
    (tester) async {
      await open(tester);
      await saveDraft(tester, 'Day two rehearsal');
      await tap(tester, find.byTooltip('Settings'));
      await tap(tester, find.text('Simulate another editor publishing'));
      await tap(tester, find.byTooltip('Back'));
      await tap(tester, find.text('Review latest published plan'));
      await tap(tester, find.text('Keep my draft'));
      expect(find.text('Use the latest revision?'), findsOneWidget);
      await tap(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Keep my draft'),
        ),
      );
      expect(find.text('Day two rehearsal'), findsOneWidget);
      expect(find.text('Review latest published plan'), findsNothing);
    },
  );

  testWidgets('settings apply Turkish and both explicit themes', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.byTooltip('Settings'));
    await tap(tester, find.text('System'));
    await tap(tester, find.text('Dark').last);
    expect(
      Theme.of(tester.element(find.text('Settings'))).brightness,
      Brightness.dark,
    );
    await tap(tester, find.text('Dark'));
    await tap(tester, find.text('Light').last);
    expect(
      Theme.of(tester.element(find.text('Settings'))).brightness,
      Brightness.light,
    );
    await tap(tester, find.text('English'));
    await tap(tester, find.text('Türkçe').last);
    await tap(tester, find.byTooltip('Geri'));
    expect(find.text('Set Çağrısı'), findsOneWidget);
  });
}
