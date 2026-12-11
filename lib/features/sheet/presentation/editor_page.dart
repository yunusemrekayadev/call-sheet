import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/sheet.dart';
import 'sheet_cubit.dart';
import 'sheet_pages.dart';

class EditorRoute extends StatelessWidget {
  const EditorRoute({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SheetCubit>().state;
    final plan = state.snapshot.draft?.plan ?? state.snapshot.sheet?.plan;
    if (plan == null || !state.canEdit) return const SheetShell();
    return _EditorPage(plan: plan);
  }
}

class _EditorPage extends StatefulWidget {
  const _EditorPage({required this.plan});
  final CallPlan plan;
  @override
  State<_EditorPage> createState() => _EditorPageState();
}

typedef _Activity = ({TextEditingController time, TextEditingController task});

class _EditorPageState extends State<_EditorPage> {
  late final _title = TextEditingController(text: widget.plan.title);
  late final _date = TextEditingController(text: widget.plan.date);
  late final _venue = TextEditingController(text: widget.plan.venue);
  late final _address = TextEditingController(text: widget.plan.address);
  late final _call = TextEditingController(text: widget.plan.callTime);
  late final _notes = TextEditingController(text: widget.plan.notes);
  late final _activities = widget.plan.blocks
      .map(
        (block) => (
          time: TextEditingController(text: block.time),
          task: TextEditingController(text: block.task),
        ),
      )
      .toList();
  final _removed = <_Activity>[];
  SheetIssue? _issue;

  @override
  void dispose() {
    for (final field in [_title, _date, _venue, _address, _call, _notes]) {
      field.dispose();
    }
    for (final block in [..._activities, ..._removed]) {
      block.time.dispose();
      block.task.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final plan = CallPlan(
      title: _title.text.trim(),
      date: _date.text.trim(),
      venue: _venue.text.trim(),
      address: _address.text.trim(),
      callTime: _call.text.trim(),
      notes: _notes.text.trim(),
      blocks: _activities
          .map(
            (row) => (time: row.time.text.trim(), task: row.task.text.trim()),
          )
          .toList(),
    );
    if (!plan.valid) {
      setState(() => _issue = SheetIssue.invalid);
      return;
    }
    final cubit = context.read<SheetCubit>();
    await cubit.save(plan);
    if (!mounted) return;
    if (cubit.state.notice == SheetNotice.saved) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/draft');
      }
    } else {
      setState(() => _issue = cubit.state.issue ?? SheetIssue.storage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final busy = context.watch<SheetCubit>().state.busy;
    Widget input(
      TextEditingController controller,
      String label,
      int max, {
      Key? key,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        key: key,
        controller: controller,
        enabled: !busy,
        maxLength: max,
        decoration: InputDecoration(labelText: label, counterText: ''),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(text.edit)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              children: [
                _EditorSection(
                  icon: Icons.movie_outlined,
                  title: text.details,
                  children: [
                    input(
                      _title,
                      text.titleLabel,
                      100,
                      key: const Key('draft-title'),
                    ),
                    Row(
                      children: [
                        Expanded(child: input(_date, text.dateLabel, 10)),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 150,
                          child: input(_call, text.callTime, 5),
                        ),
                      ],
                    ),
                    input(_venue, text.venue, 100),
                    input(_address, text.address, 180),
                    input(_notes, text.notes, 500),
                  ],
                ),
                const SizedBox(height: 14),
                _EditorSection(
                  icon: Icons.view_timeline_outlined,
                  title: text.schedule,
                  children: [
                    for (final (index, activity) in _activities.indexed)
                      Padding(
                        key: ObjectKey(activity.time),
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 84,
                              child: input(activity.time, text.itemTime, 5),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: input(activity.task, text.itemTask, 100),
                            ),
                            IconButton(
                              tooltip: text.remove,
                              onPressed: busy || _activities.length == 1
                                  ? null
                                  : () => setState(
                                      () => _removed.add(
                                        _activities.removeAt(index),
                                      ),
                                    ),
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                          ],
                        ),
                      ),
                    TextButton.icon(
                      onPressed: busy || _activities.length >= 12
                          ? null
                          : () => setState(
                              () => _activities.add((
                                time: TextEditingController(
                                  text: _activities.last.time.text,
                                ),
                                task: TextEditingController(),
                              )),
                            ),
                      icon: const Icon(Icons.add),
                      label: Text(text.add),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (_issue case final issue?)
                  Semantics(
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        issueMessage(text, issue),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                FilledButton.icon(
                  onPressed: busy ? null : _save,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(text.save),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EditorSection extends StatelessWidget {
  const _EditorSection({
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
        padding: const EdgeInsets.fromLTRB(16, 16, 12, 10),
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
