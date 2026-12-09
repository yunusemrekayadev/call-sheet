import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/sheet.dart';
import 'sheet_cubit.dart';

String issueMessage(AppLocalizations text, SheetIssue issue) => switch (issue) {
  SheetIssue.offline => text.network,
  SheetIssue.denied => text.denied,
  SheetIssue.invalid => text.invalid,
  SheetIssue.conflict => text.conflict,
  SheetIssue.storage => text.storage,
};

class SheetShell extends StatelessWidget {
  const SheetShell({this.showDraft = false, super.key});
  final bool showDraft;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final cubit = context.watch<SheetCubit>();
    final state = cubit.state;
    return BlocListener<SheetCubit, SheetState>(
      listenWhen: (previous, next) =>
          next.notice != null && next.notice != previous.notice,
      listener: (context, next) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            next.notice == SheetNotice.saved ? text.saved : text.done,
          ),
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          title: Text(text.app),
          actions: [
            IconButton(
              tooltip: text.refresh,
              onPressed: state.busy ? null : cubit.refresh,
              icon: const Icon(Icons.refresh),
            ),
            IconButton(
              tooltip: text.settings,
              onPressed: () => context.push('/settings'),
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (state.busy)
                LinearProgressIndicator(semanticsLabel: text.loading),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: showDraft && state.canEdit
                        ? const DraftPage()
                        : const PublishedPage(),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: !state.canEdit
            ? null
            : NavigationBar(
                selectedIndex: showDraft ? 1 : 0,
                onDestinationSelected: (index) =>
                    context.go(index == 0 ? '/' : '/draft'),
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.view_timeline_outlined),
                    label: text.published,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.edit_note),
                    label: text.draft,
                  ),
                ],
              ),
      ),
    );
  }
}

class PublishedPage extends StatelessWidget {
  const PublishedPage({super.key});

  Future<void> _keepDraft(BuildContext context) async {
    final text = AppLocalizations.of(context)!;
    final cubit = context.read<SheetCubit>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(text.replaceTitle),
        content: Text(text.replaceBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(text.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(text.keep),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await cubit.rebase();
      if (context.mounted && !cubit.state.needsReview) context.go('/draft');
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final cubit = context.watch<SheetCubit>();
    final state = cubit.state;
    final sheet = state.snapshot.sheet;
    if (sheet == null) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(text.empty),
          const SizedBox(height: 12),
          if (state.issue case final issue?) Text(issueMessage(text, issue)),
          if (!cubit.isDemo)
            FilledButton(
              onPressed: () => context.push('/settings'),
              child: Text(text.connect),
            ),
        ],
      );
    }
    final stamp = DateTime.tryParse(sheet.publishedAt)?.toUtc();
    final date = DateTime.parse(sheet.plan.date);
    final locale = Localizations.localeOf(context).languageCode;
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      children: [
        Semantics(
          liveRegion: true,
          child: Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(
                state.fresh
                    ? Icons.check_circle_outline
                    : Icons.cloud_off_outlined,
                color: colors.primary,
                size: 21,
              ),
              Text(state.fresh ? text.live : text.cached),
              if (cubit.isDemo) Text('· ${text.demo}'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _CallCard(
          plan: sheet.plan,
          date: DateFormat.yMMMMEEEEd(locale).format(date),
        ),
        const SizedBox(height: 18),
        _PlanDetails(sheet.plan),
        if (stamp != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              text.publishedAt(DateFormat.yMMMd(locale).add_Hm().format(stamp)),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        if (state.issue case final issue?)
          if (issue != SheetIssue.offline) _Status(issueMessage(text, issue)),
        if (state.needsReview && state.canEdit)
          _Status(
            text.conflict,
            action: state.fresh && !state.busy
                ? TextButton(
                    onPressed: () => _keepDraft(context),
                    child: Text(text.keep),
                  )
                : null,
          ),
      ],
    );
  }
}

class _CallCard extends StatelessWidget {
  const _CallCard({required this.plan, required this.date});
  final CallPlan plan;
  final String date;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final theme = Theme.of(context).textTheme;
    const ink = Color(0xfff8efd8);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xff1d293a),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              date,
              style: theme.labelLarge?.copyWith(color: const Color(0xffddcaa4)),
            ),
            const SizedBox(height: 6),
            Text(
              plan.title,
              style: theme.headlineMedium?.copyWith(
                color: ink,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.7,
              ),
            ),
            const SizedBox(height: 18),
            Text(text.crewCall, style: theme.titleSmall?.copyWith(color: ink)),
            Text(
              plan.callTime,
              style: theme.displayMedium?.copyWith(
                color: ink,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              text.times,
              style: theme.labelMedium?.copyWith(
                color: const Color(0xffddcaa4),
              ),
            ),
            const Divider(height: 28, color: Color(0xff687287)),
            Text(
              text.location,
              style: theme.labelMedium?.copyWith(
                color: const Color(0xffddcaa4),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${plan.venue} · ${plan.address}',
              style: theme.bodyLarge?.copyWith(color: ink),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanDetails extends StatelessWidget {
  const _PlanDetails(this.plan);
  final CallPlan plan;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          text.schedule,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Card.outlined(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (index, block) in plan.blocks.indexed) ...[
                if (index > 0)
                  const Divider(height: 1, indent: 14, endIndent: 14),
                ListTile(
                  leading: Text(
                    block.time,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  title: Text(block.task),
                ),
              ],
            ],
          ),
        ),
        if (plan.notes.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            text.notes,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(plan.notes),
        ],
      ],
    );
  }
}

class DraftPage extends StatelessWidget {
  const DraftPage({super.key});

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final cubit = context.watch<SheetCubit>();
    final state = cubit.state;
    final draft = state.snapshot.draft;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(text.draft, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 10),
        if (draft == null)
          Text(text.noDraft)
        else ...[
          Text(draft.plan.title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            '${draft.plan.date} · ${draft.plan.callTime}\n${draft.plan.venue} · ${draft.plan.address}',
          ),
          const SizedBox(height: 12),
        ],
        if (state.needsReview)
          _Status(
            text.conflict,
            action: TextButton(
              onPressed: () => context.go('/'),
              child: Text(text.review),
            ),
          )
        else if (state.issue case final issue?)
          _Status(issueMessage(text, issue)),
        if (state.snapshot.sheet != null)
          OutlinedButton.icon(
            onPressed: state.busy ? null : () => context.push('/edit'),
            icon: const Icon(Icons.edit_outlined),
            label: Text(text.edit),
          ),
        if (draft != null)
          FilledButton.icon(
            onPressed: state.busy || state.needsReview ? null : cubit.publish,
            icon: const Icon(Icons.publish_outlined),
            label: Text(text.publish),
          ),
        if (draft != null) ...[
          const SizedBox(height: 18),
          _PlanDetails(draft.plan),
        ],
      ],
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.message, {this.action});
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text(message), ?action],
      ),
    ),
  );
}
