import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../balanced_text.dart';
import '../daily_timeline.dart';
import '../delayed_loading.dart';
import '../exam_schedule.dart';
import '../exams/presentation.dart';
import '../expressive.dart';
import '../wiki_motion.dart';
import '../wiki_style.dart';

/// Reserve the same space for loading, an empty week, and the next exam.
// Only the arrow responds visually. The larger row is its touch target.
class _ExamToggle extends StatefulWidget {
  const _ExamToggle({required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_ExamToggle> createState() => _ExamToggleState();
}

class _ExamToggleState extends State<_ExamToggle> {
  final _states = WidgetStatesController();

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    expanded: false,
    button: true,
    child: InkWell(
      onTap: widget.onTap,
      statesController: _states,
      splashFactory: NoSplash.splashFactory,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      child: Row(
        children: [
          Expanded(child: widget.child),
          ValueListenableBuilder(
            valueListenable: _states,
            child: const Icon(
              Icons.keyboard_arrow_down,
              size: _examArrowSize,
              semanticLabel: '展开考试安排',
            ),
            builder: (context, states, icon) {
              final pressed = states.contains(WidgetState.pressed);
              final active =
                  pressed ||
                  states.contains(WidgetState.focused) ||
                  states.contains(WidgetState.hovered);
              return DecoratedBox(
                key: const ValueKey('exam-arrow'),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: active
                      ? IconTheme.of(context).color
                            ?.withValues(alpha: pressed ? .16 : .09)
                      : null,
                ),
                child: icon,
              );
            },
          ),
        ],
      ),
    ),
  );
}

const _examArrowSize = 20.0;

class HomeExamAgenda extends StatefulWidget {
  const HomeExamAgenda({
    required this.now,
    this.filter = const HomeExamFilter(),
    this.known = true,
    required this.exams,
    this.failed = false,
    this.progress,
    this.onRetry,
    required this.syncing,
    super.key,
  });
  final DateTime now;
  final HomeExamFilter filter;
  final bool known;
  final List<ScheduledExam>? exams;
  final bool failed, syncing;
  final VoidCallback? onRetry;
  final Widget? progress;

  @override
  State<HomeExamAgenda> createState() => _HomeExamAgendaState();
}

class _HomeExamAgendaState extends State<HomeExamAgenda>
    with SingleTickerProviderStateMixin {
  late final _reveal = AnimationController(vsync: this);
  bool _hasOpened = false;

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  Duration _duration(int milliseconds) {
    final design = context.design;
    if (WikiMotion.reduced(context) ||
        design.transitions.forScene(MotionScene.cards) == PageEffect.none) {
      return Duration.zero;
    }
    return design.transitions.duration(
      Duration(
        milliseconds: design.motion == MotionChoice.calm ? 170 : milliseconds,
      ),
    );
  }

  void expand() {
    _hasOpened = true;
    _reveal.animateTo(1, duration: _duration(310), curve: WikiMotion.ease);
  }

  void collapse() {
    final duration = _duration(235);
    // When closing from the last exam, the summary may already be above
    // the viewport. Leave a visible summary exactly where it is.
    Scrollable.ensureVisible(
      context,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      duration: duration,
      curve: WikiMotion.ease,
    );
    _reveal.animateBack(0, duration: duration, curve: WikiMotion.ease);
  }

  @override
  void didUpdateWidget(HomeExamAgenda oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.filter.visible(widget.exams ?? const [], widget.now).isEmpty) {
      _hasOpened = false;
      _reveal.reset();
    }
  }

  @override
  Widget build(BuildContext context) {
    final next = widget.filter.visible(widget.exams ?? const [], widget.now);
    final details = Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, exam) in next.indexed) ...[
            if (index > 0) const Divider(height: 1),
            HomeExamRow(
              exam: exam,
              now: widget.now,
              detailed: true,
              countdown: index == 0
                  ? AnimatedBuilder(
                      animation: _reveal,
                      child: ExamTimeBadge(
                        exam.startsAt!.difference(widget.now),
                        zone: ColorZone.exams,
                      ),
                      builder: (_, badge) => Transform.translate(
                        offset:
                            const Offset(-_examArrowSize, 0) *
                            (1 - _reveal.value),
                        child: badge,
                      ),
                    )
                  : null,
            ),
          ],
          Center(
            child: TextButton(onPressed: collapse, child: const Text('收起考试安排')),
          ),
        ],
      ),
    );
    final pendingTime =
        widget.exams?.where((exam) => exam.startsAt == null).length ?? 0;
    final height = 24 + MediaQuery.textScalerOf(context).scale(16) * 3.4;
    final summary = SizedBox(
      height: height,
      child: next.isEmpty
          ? Align(
              alignment: Alignment.centerLeft,
              child: widget.syncing && pendingTime == 0
                  ? widget.progress ??
                        const DelayedLoading(child: ArchiveText('正在同步考试安排…'))
                  : widget.failed && !widget.syncing
                  ? TextButton.icon(
                      onPressed: widget.onRetry,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const ArchiveText('同步失败，点击重试'),
                    )
                  : (widget.exams == null || !widget.known) && pendingTime == 0
                  ? const SizedBox.shrink()
                  : BalancedText(
                      pendingTime > 0
                          ? '$pendingTime 场考试时间待确认'
                          : widget.filter.manual
                          ? '暂无待考的自选考试'
                          : widget.filter.days == 14
                          ? '近两周暂无考试'
                          : '近 ${widget.filter.days} 天暂无考试',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
            )
          : _ExamToggle(
              onTap: expand,
              child: HomeExamRow(
                exam: next.first,
                now: widget.now,
                summaryCount: next.length,
              ),
            ),
    );
    return ArchiveMotionScope(
      animation: kAlwaysCompleteAnimation,
      enabled: false,
      child: AnimatedBuilder(
        animation: _reveal,
        child: details,
        builder: (context, rows) => WikiDisclosure(
          key: const ValueKey('home-exam-content'),
          progress: _reveal.value,
          closedHeight: height,
          summary: summary,
          details: _hasOpened ? rows! : const SizedBox.shrink(),
        ),
      ),
    );
  }
}

class HomeExamRow extends StatelessWidget {
  const HomeExamRow({
    required this.exam,
    required this.now,
    this.summaryCount,
    this.detailed = false,
    this.countdown,
    super.key,
  });
  final int? summaryCount;
  final bool detailed;
  final Widget? countdown;

  final ScheduledExam exam;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tones = context.design.resolve(
      ColorZone.exams,
      theme.colorScheme,
      fill: WikiStyle.classic(context)
          ? theme.colorScheme.surface
          : theme.colorScheme.panel,
    );
    if (detailed) {
      return Padding(
        padding: EdgeInsets.only(top: countdown == null ? 8 : 4, bottom: 8),
        child: ExamDetails(
          exam: exam,
          now: now,
          tones: tones,
          zone: ColorZone.exams,
          countdown: countdown,
        ),
      );
    }
    final start = exam.startsAt!;
    final compact = summaryCount != null;
    final large =
        !compact &&
        (MediaQuery.textScalerOf(context).scale(14) > 19 ||
            MediaQuery.textScalerOf(context).scale(16) *
                    exam.name.runes.length >
                (MediaQuery.sizeOf(context).width - 78) * .6);
    final local = start.toUtc().add(const Duration(hours: 8));
    final date = '${local.month}月${local.day}日';
    final time = clockLabel(local.hour * 60 + local.minute);
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BalancedText(
          exam.name,
          maxLines: compact ? 1 : null,
          overflow: compact ? TextOverflow.ellipsis : null,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (exam.room.isNotEmpty)
          BalancedText(
            exam.room,
            style: secondary,
            maxLines: compact ? 1 : null,
            overflow: compact ? TextOverflow.ellipsis : null,
          ),
        if (compact && summaryCount! > 1)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: ArchiveText(
              '共 $summaryCount 场',
              style: secondary,
              maxLines: 1,
            ),
          ),
      ],
    );
    final badge = FittedBox(
      fit: BoxFit.scaleDown,
      child: ExamTimeBadge(start.difference(now), zone: ColorZone.exams),
    );
    final dateLabel = ArchiveText(
      '$date $time',
      textAlign: TextAlign.end,
      style: tones.accentChanged
          ? secondary?.copyWith(
              color: tones.emphasis,
              fontWeight: FontWeight.w700,
            )
          : secondary,
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 4 : 8),
      child: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                details,
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [badge, dateLabel],
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: details),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      badge,
                      const SizedBox(height: 4),
                      FittedBox(fit: BoxFit.scaleDown, child: dateLabel),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
