import 'package:flutter/material.dart';

import 'core/bootstrap.dart';
import 'core/preferences.dart';
import 'features/sheet/domain/sheet.dart';
import 'features/sheet/presentation/sheet_pages.dart';
import 'l10n/app_localizations.dart';
import 'sheet_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await Preferences.load();
  try {
    runApp(CallSheetApp(services: await bootstrapSheet(settings)));
  } on Exception catch (error) {
    runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: Locale(settings.language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Builder(
                builder: (context) => Text(
                  issueMessage(
                    AppLocalizations.of(context)!,
                    error is SheetException ? error.issue : SheetIssue.storage,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
