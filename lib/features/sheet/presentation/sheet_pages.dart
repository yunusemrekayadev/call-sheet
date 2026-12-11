import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme.dart';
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
          titleSpacing: 16,
          title: Row(
            children: [
              const SlateMark(),
              const SizedBox(width: 10),
              Flexible(child: Text(text.app, overflow: TextOverflow.ellipsis)),
            ],
          ),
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
                    selectedIcon: const Icon(Icons.view_timeline),
                    label: text.published,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.edit_note_outlined),
                    selectedIcon: const Icon(Icons.edit_note),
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
        padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
        children: [
          const Center(child: SlateMark(size: 76)),
          const SizedBox(height: 20),
          Text(
            text.empty,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          if (state.issue case final issue?) _Status(issueMessage(text, issue)),
          if (!cubit.isDemo) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () => context.push('/settings'),
              icon: const Icon(Icons.key_rounded),
              label: Text(text.connect),
            ),
          ],
        ],
      );
    }
    final stamp = DateTime.tryParse(sheet.publishedAt)?.toUtc();
    final date = DateTime.parse(sheet.plan.date);
    final locale = Localizations.localeOf(context).languageCode;
    final palette = context.slate;
    final tone = state.fresh ? palette.live : palette.cached;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        Semantics(
          liveRegion: true,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Badge(
                icon: state.fresh
                    ? Icons.check_circle_rounded
                    : Icons.cloud_off_rounded,
                label: state.fresh ? text.live : text.cached,
                color: tone,
              ),
              if (cubit.isDemo)
                _Badge(
                  icon: Icons.movie_filter_outlined,
                  label: text.demo,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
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
            padding: const EdgeInsets.only(top: 16),
            child: Row(
              children: [
                Icon(
                  Icons.schedule_send_outlined,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    text.publishedAt(
                      DateFormat.yMMMd(locale).add_Hm().format(stamp),
                    ),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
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
    final palette = context.slate;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: palette.slate,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: palette.slateStart.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ClapperStripe(color: palette.ink),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  date.toUpperCase(),
                  style: theme.labelMedium?.copyWith(
                    color: palette.inkMuted,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  plan.title,
                  style: theme.headlineMedium?.copyWith(color: palette.ink),
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            text.crewCall,
                            style: theme.titleSmall?.copyWith(
                              color: palette.tungsten,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            plan.callTime,
                            style: theme.displayMedium?.copyWith(
                              color: palette.ink,
                              height: 1.05,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.campaign_outlined,
                      color: palette.tungsten,
                      size: 40,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  text.times,
                  style: theme.labelMedium?.copyWith(color: palette.inkMuted),
                ),
                const SizedBox(height: 18),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.ink.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.place_outlined,
                          color: palette.tungsten,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                text.location,
                                style: theme.labelMedium?.copyWith(
                                  color: palette.inkMuted,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${plan.venue} · ${plan.address}',
                                style: theme.bodyLarge?.copyWith(
                                  color: palette.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Diagonal black-and-white band that echoes a film clapperboard.
class _ClapperStripe extends StatelessWidget {
  const _ClapperStripe({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 14,
      child: CustomPaint(painter: _StripePainter(color)),
    ),
  );
}

class _StripePainter extends CustomPainter {
  const _StripePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: 0.9);
    const step = 28.0;
    for (var x = -size.height; x < size.width + step; x += step) {
      final path = Path()
        ..moveTo(x, size.height)
        ..lineTo(x + size.height, 0)
        ..lineTo(x + size.height + step / 2, 0)
        ..lineTo(x + step / 2, size.height)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_StripePainter oldDelegate) => oldDelegate.color != color;
}

class _PlanDetails extends StatelessWidget {
  const _PlanDetails(this.plan);
  final CallPlan plan;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final palette = context.slate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(text.schedule, style: theme.textTheme.titleLarge),
            ),
            Text(
              text.scheduleCount(plan.blocks.length),
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                for (final (index, block) in plan.blocks.indexed)
                  _TimelineRow(
                    time: block.time,
                    task: block.task,
                    first: index == 0,
                    last: index == plan.blocks.length - 1,
                    color: palette.timeline,
                  ),
              ],
            ),
          ),
        ),
        if (plan.notes.isNotEmpty) ...[
          const SizedBox(height: 16),
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.tertiaryContainer.withValues(
                alpha: 0.55,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.sticky_note_2_outlined,
                    color: theme.colorScheme.onTertiaryContainer,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          text.notes,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onTertiaryContainer,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          plan.notes,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onTertiaryContainer,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.time,
    required this.task,
    required this.first,
    required this.last,
    required this.color,
  });
  final String time;
  final String task;
  final bool first;
  final bool last;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final line = theme.colorScheme.outlineVariant;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 72,
            child: Padding(
              padding: const EdgeInsets.only(left: 16, top: 12),
              child: Text(
                time,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: color,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          SizedBox(
            width: 20,
            child: Column(
              children: [
                Container(
                  width: 2,
                  height: 14,
                  color: first ? Colors.transparent : line,
                ),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: first ? color : theme.colorScheme.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: color, width: 2.5),
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: last ? Colors.transparent : line,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 16, 14),
              child: Text(task, style: theme.textTheme.bodyLarge),
            ),
          ),
        ],
      ),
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
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        Text(text.draft, style: theme.textTheme.headlineMedium),
        const SizedBox(height: 4),
        Text(
          text.draftHint,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        if (draft == null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(
                    Icons.note_add_outlined,
                    color: theme.colorScheme.primary,
                    size: 28,
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Text(text.noDraft)),
                ],
              ),
            ),
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(draft.plan.title, style: theme.textTheme.titleLarge),
                  const SizedBox(height: 12),
                  _InfoLine(
                    icon: Icons.event_outlined,
                    label: '${draft.plan.date} · ${draft.plan.callTime}',
                  ),
                  const SizedBox(height: 6),
                  _InfoLine(
                    icon: Icons.place_outlined,
                    label: '${draft.plan.venue} · ${draft.plan.address}',
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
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
        Row(
          children: [
            if (state.snapshot.sheet != null)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: state.busy ? null : () => context.push('/edit'),
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(text.edit),
                ),
              ),
            if (state.snapshot.sheet != null && draft != null)
              const SizedBox(width: 10),
            if (draft != null)
              Expanded(
                child: FilledButton.icon(
                  onPressed: state.busy || state.needsReview
                      ? null
                      : cubit.publish,
                  icon: const Icon(Icons.publish_outlined),
                  label: Text(text.publish),
                ),
              ),
          ],
        ),
        if (draft != null) ...[
          const SizedBox(height: 22),
          _PlanDetails(draft.plan),
        ],
      ],
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The app mark: a clapperboard on a midnight slate tile.
class SlateMark extends StatelessWidget {
  const SlateMark({this.size = 34, super.key});
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.slate;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: palette.slate,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(
        Icons.movie_creation_outlined,
        color: palette.tungsten,
        size: size * 0.58,
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.message, {this.action});
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.errorContainer.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 20,
                      color: colors.onErrorContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        message,
                        style: TextStyle(color: colors.onErrorContainer),
                      ),
                    ),
                  ],
                ),
                if (action case final action?)
                  Align(alignment: Alignment.centerRight, child: action)
                else
                  const SizedBox(height: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
