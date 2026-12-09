import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/preferences.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/sheet.dart';
import 'sheet_cubit.dart';
import 'sheet_pages.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _token = TextEditingController();
  bool _invalid = false;

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final value = _token.text.trim();
    setState(() => _invalid = !validToken(value));
    if (_invalid) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final cubit = context.read<SheetCubit>();
    await cubit.connect(value);
    if (mounted && cubit.state.issue == null) _token.clear();
  }

  Future<void> _forget() async {
    final text = AppLocalizations.of(context)!;
    final cubit = context.read<SheetCubit>();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(text.forget),
        content: Text(text.forgetBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(text.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(text.forget),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) await cubit.forget();
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final preferences = context.watch<PreferencesCubit>().state;
    final prefs = context.read<PreferencesCubit>();
    final cubit = context.watch<SheetCubit>();
    final state = cubit.state;
    Future<void> save(Future<bool> change) async {
      if (await change || !context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(text.saveSetting)));
    }

    return Scaffold(
      appBar: AppBar(title: Text(text.settings)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                DropdownMenu<ThemeMode>(
                  key: ValueKey(preferences.theme),
                  expandedInsets: EdgeInsets.zero,
                  label: Text(text.appearance),
                  initialSelection: preferences.theme,
                  dropdownMenuEntries: [
                    DropdownMenuEntry(
                      value: ThemeMode.system,
                      label: text.system,
                    ),
                    DropdownMenuEntry(
                      value: ThemeMode.light,
                      label: text.light,
                    ),
                    DropdownMenuEntry(value: ThemeMode.dark, label: text.dark),
                  ],
                  onSelected: (theme) {
                    if (theme != null) save(prefs.setTheme(theme));
                  },
                ),
                const SizedBox(height: 14),
                DropdownMenu<String>(
                  key: ValueKey(preferences.language),
                  expandedInsets: EdgeInsets.zero,
                  label: Text(text.language),
                  initialSelection: preferences.language,
                  dropdownMenuEntries: const [
                    DropdownMenuEntry(value: 'en', label: 'English'),
                    DropdownMenuEntry(value: 'tr', label: 'Türkçe'),
                  ],
                  onSelected: (locale) {
                    if (locale != null) save(prefs.setLanguage(locale));
                  },
                ),
                const SizedBox(height: 22),
                if (cubit.isDemo) ...[
                  SwitchListTile(
                    title: Text(text.demoOffline),
                    contentPadding: EdgeInsets.zero,
                    value: cubit.demoOffline,
                    onChanged: state.busy ? null : cubit.setOffline,
                  ),
                  OutlinedButton(
                    onPressed: state.busy || cubit.demoOffline
                        ? null
                        : cubit.simulatePublish,
                    child: Text(text.demoEdit),
                  ),
                ] else ...[
                  if (state.snapshot.role case final role?)
                    Text(role == Access.editor ? text.editor : text.crew),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('access-token'),
                    controller: _token,
                    enabled: !state.busy,
                    onSubmitted: (_) => _connect(),
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: text.token,
                      errorText: _invalid ? text.denied : null,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: state.busy ? null : _connect,
                    child: Text(text.connect),
                  ),
                  OutlinedButton(
                    onPressed: state.busy ? null : _forget,
                    child: Text(text.forget),
                  ),
                ],
                if (state.busy)
                  LinearProgressIndicator(semanticsLabel: text.loading),
                if (state.issue case final issue?)
                  Semantics(
                    liveRegion: true,
                    child: Text(issueMessage(text, issue)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
