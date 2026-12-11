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
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              children: [
                _Section(
                  icon: Icons.tune_rounded,
                  title: text.preferences,
                  children: [
                    DropdownMenu<ThemeMode>(
                      key: ValueKey(preferences.theme),
                      expandedInsets: EdgeInsets.zero,
                      label: Text(text.appearance),
                      leadingIcon: const Icon(Icons.palette_outlined),
                      initialSelection: preferences.theme,
                      dropdownMenuEntries: [
                        DropdownMenuEntry(
                          value: ThemeMode.system,
                          label: text.system,
                          leadingIcon: const Icon(
                            Icons.brightness_auto_outlined,
                          ),
                        ),
                        DropdownMenuEntry(
                          value: ThemeMode.light,
                          label: text.light,
                          leadingIcon: const Icon(Icons.light_mode_outlined),
                        ),
                        DropdownMenuEntry(
                          value: ThemeMode.dark,
                          label: text.dark,
                          leadingIcon: const Icon(Icons.dark_mode_outlined),
                        ),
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
                      leadingIcon: const Icon(Icons.translate_rounded),
                      initialSelection: preferences.language,
                      dropdownMenuEntries: const [
                        DropdownMenuEntry(value: 'en', label: 'English'),
                        DropdownMenuEntry(value: 'tr', label: 'Türkçe'),
                      ],
                      onSelected: (locale) {
                        if (locale != null) save(prefs.setLanguage(locale));
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (cubit.isDemo)
                  _Section(
                    icon: Icons.science_outlined,
                    title: text.demoTools,
                    children: [
                      SwitchListTile(
                        title: Text(text.demoOffline),
                        secondary: const Icon(Icons.wifi_off_rounded),
                        contentPadding: EdgeInsets.zero,
                        value: cubit.demoOffline,
                        onChanged: state.busy ? null : cubit.setOffline,
                      ),
                      const SizedBox(height: 6),
                      OutlinedButton.icon(
                        onPressed: state.busy || cubit.demoOffline
                            ? null
                            : cubit.simulatePublish,
                        icon: const Icon(Icons.group_outlined),
                        label: Text(text.demoEdit),
                      ),
                    ],
                  )
                else
                  _Section(
                    icon: Icons.key_rounded,
                    title: text.access,
                    children: [
                      if (state.snapshot.role case final role?) ...[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Chip(
                            avatar: Icon(
                              role == Access.editor
                                  ? Icons.edit_note_rounded
                                  : Icons.groups_outlined,
                              size: 18,
                            ),
                            label: Text(
                              role == Access.editor ? text.editor : text.crew,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        text.editorHint,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 10),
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
                          prefixIcon: const Icon(Icons.vpn_key_outlined),
                          errorText: _invalid ? text.denied : null,
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: state.busy ? null : _connect,
                        child: Text(text.connect),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: state.busy ? null : _forget,
                        child: Text(text.forget),
                      ),
                    ],
                  ),
                if (state.busy) ...[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(semanticsLabel: text.loading),
                ],
                if (state.issue case final issue?)
                  Semantics(
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        issueMessage(text, issue),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.children,
  });
  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(title, style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}
