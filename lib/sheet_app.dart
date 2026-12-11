import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import 'core/preferences.dart';
import 'core/theme.dart';
import 'features/sheet/domain/sheet_repository.dart';
import 'features/sheet/presentation/editor_page.dart';
import 'features/sheet/presentation/settings_page.dart';
import 'features/sheet/presentation/sheet_cubit.dart';
import 'features/sheet/presentation/sheet_pages.dart';
import 'l10n/app_localizations.dart';

class CallSheetApp extends StatefulWidget {
  const CallSheetApp({required this.services, super.key});
  final GetIt services;

  @override
  State<CallSheetApp> createState() => _CallSheetAppState();
}

class _CallSheetAppState extends State<CallSheetApp> {
  late final _router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const SheetShell()),
      GoRoute(
        path: '/draft',
        builder: (_, _) => const SheetShell(showDraft: true),
      ),
      GoRoute(path: '/edit', builder: (_, _) => const EditorRoute()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsPage()),
    ],
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) => PreferencesCubit(widget.services<Preferences>()),
      ),
      BlocProvider(
        create: (_) => SheetCubit(
          widget.services<SheetRemote>(),
          widget.services<SheetStore>(),
          widget.services<TokenStore>(),
        )..start(),
      ),
    ],
    child: BlocBuilder<PreferencesCubit, Preferences>(
      builder: (context, settings) => MaterialApp.router(
        debugShowCheckedModeBanner: false,
        routerConfig: _router,
        onGenerateTitle: (context) => AppLocalizations.of(context)!.app,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(settings.language),
        themeMode: settings.theme,
        theme: buildSheetTheme(Brightness.light),
        darkTheme: buildSheetTheme(Brightness.dark),
      ),
    ),
  );
}
