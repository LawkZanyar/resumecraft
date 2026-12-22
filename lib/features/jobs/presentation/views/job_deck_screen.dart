import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../viewmodels/swipe_deck_view_model.dart';
import '../widgets/job_card.dart';

/// Job swipe deck: swipe right to save, left to skip, up to open the job.
/// Buttons do the same. Optional "Tilt to swipe" with the gyroscope, and
/// shake the phone to undo the last swipe.
class JobDeckScreen extends ConsumerWidget {
  const JobDeckScreen({super.key});

  Future<void> _swipe(BuildContext context, WidgetRef ref, SwipeAction a) async {
    final r = await ref.read(swipeDeckViewModelProvider.notifier).swipe(a);
    if (r == null || !context.mounted) return;
    HapticFeedback.selectionClick().ignore();
    switch (a) {
      case SwipeAction.open:
        await context.push(Routes.jobDetails(r.job.jobId));
      case SwipeAction.save:
        showAppSnackBar(context, 'Saved "${r.job.title}"');
      case SwipeAction.skip:
        break;
    }
  }

  Future<void> _undo(BuildContext context, WidgetRef ref) async {
    final r = await ref.read(swipeDeckViewModelProvider.notifier).undo();
    if (r != null && context.mounted) showAppSnackBar(context, '"${r.job.title}" is back');
  }

  Future<void> _toggleTilt(BuildContext context, WidgetRef ref, bool on) async {
    final vm = ref.read(swipeDeckViewModelProvider.notifier);
    await vm.setTiltMode(on);
    if (!context.mounted) return;
    if (on && ref.read(swipeDeckViewModelProvider).tiltSupport == TiltSupport.unavailable) {
      showAppSnackBar(
        context,
        'This device has no gyroscope, so tilt to swipe is not available. '
        'Swipe the card or use the buttons instead.',
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(swipeDeckViewModelProvider);
    ref.listen(swipeDeckViewModelProvider.select((s) => s.event), (prev, next) {
      if (next == null || next.id == prev?.id) return;
      HapticFeedback.mediumImpact().ignore();
      showAppSnackBar(context, next.message);
    });
    final controls = _DeckControls(
      canUndo: s.canUndo,
      enabled: s.top != null,
      onSkip: () => _swipe(context, ref, SwipeAction.skip),
      onOpen: () => _swipe(context, ref, SwipeAction.open),
      onSave: () => _swipe(context, ref, SwipeAction.save),
      onUndo: () => _undo(context, ref),
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Swipe jobs'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: FilterChip(
              key: const Key('tilt_toggle'),
              avatar: const Icon(Icons.screen_rotation_alt_rounded, size: 18),
              label: const Text('Tilt to swipe'),
              selected: s.tiltMode,
              onSelected: (v) => _toggleTilt(context, ref, v),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: s.loading
            ? const LoadingView()
            : s.top == null
            ? EmptyView(
                icon: Icons.style_outlined,
                title: s.error ?? 'You have seen every job',
                message: 'Saved jobs are in Jobs > Saved. Shake the phone or tap Undo to go back.',
                action: Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    if (s.canUndo)
                      OutlinedButton.icon(
                        onPressed: () => _undo(context, ref),
                        icon: const Icon(Icons.undo_rounded),
                        label: const Text('Undo'),
                      ),
                    FilledButton.icon(
                      onPressed: () => ref.read(swipeDeckViewModelProvider.notifier).load(),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Start again'),
                    ),
                  ],
                ),
              )
            : LayoutBuilder(
                builder: (context, c) {
                  final wide = c.maxWidth > c.maxHeight;
                  final deck = Column(
                    children: [
                      if (s.tiltMode) _TiltIndicator(progress: s.tiltProgress),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: _CardStack(
                            cards: s.cards,
                            onSwiped: (a) => _swipe(context, ref, a),
                          ),
                        ),
                      ),
                    ],
                  );
                  if (wide) {
                    return Row(
                      children: [
                        Expanded(child: deck),
                        SizedBox(width: 120, child: Center(child: controls.vertical())),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      Expanded(child: deck),
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: controls,
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

/// Shows how far the phone is tilted, and which way saves or skips.
class _TiltIndicator extends StatelessWidget {
  const _TiltIndicator({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme.labelMedium;
    return Padding(
      key: const Key('tilt_indicator'),
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 0),
      child: Row(
        children: [
          Text('◀ Skip', style: text?.copyWith(color: scheme.error)),
          AppSpacing.gapSm,
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) => Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  Align(
                    alignment: Alignment(progress, 0),
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: progress >= 0 ? scheme.secondary : scheme.error,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AppSpacing.gapSm,
          Text('Save ▶', style: text?.copyWith(color: scheme.secondary)),
        ],
      ),
    );
  }
}

/// The top card follows the finger; the next card waits behind it.
class _CardStack extends StatelessWidget {
  const _CardStack({required this.cards, required this.onSwiped});

  final List<Job> cards;
  final ValueChanged<SwipeAction> onSwiped;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (cards.length > 1)
          Positioned.fill(
            child: Transform.scale(
              scale: 0.95,
              child: IgnorePointer(child: _DeckCard(job: cards[1])),
            ),
          ),
        Positioned.fill(
          child: _SwipeableCard(
            key: ValueKey(cards.first.jobId),
            job: cards.first,
            onSwiped: onSwiped,
          ),
        ),
      ],
    );
  }
}

class _SwipeableCard extends StatefulWidget {
  const _SwipeableCard({super.key, required this.job, required this.onSwiped});

  final Job job;
  final ValueChanged<SwipeAction> onSwiped;

  @override
  State<_SwipeableCard> createState() => _SwipeableCardState();
}

class _SwipeableCardState extends State<_SwipeableCard> {
  static const _distance = 110.0;
  static const _speed = 900.0;
  Offset _drag = Offset.zero;

  void _end(DragEndDetails d) {
    final v = d.velocity.pixelsPerSecond;
    final SwipeAction? action;
    if (_drag.dx > _distance || v.dx > _speed) {
      action = SwipeAction.save;
    } else if (_drag.dx < -_distance || v.dx < -_speed) {
      action = SwipeAction.skip;
    } else if (_drag.dy < -_distance || v.dy < -_speed) {
      action = SwipeAction.open;
    } else {
      action = null;
    }
    setState(() => _drag = Offset.zero);
    if (action != null) widget.onSwiped(action);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final save = (_drag.dx / _distance).clamp(0.0, 1.0);
    final skip = (-_drag.dx / _distance).clamp(0.0, 1.0);
    return GestureDetector(
      key: const Key('deck_top_card'),
      onPanUpdate: (d) => setState(() => _drag += d.delta),
      onPanEnd: _end,
      child: Transform.translate(
        offset: _drag,
        child: Transform.rotate(
          angle: _drag.dx / 900,
          child: Stack(
            children: [
              Positioned.fill(child: _DeckCard(job: widget.job)),
              Positioned(
                top: 24,
                left: 24,
                child: Opacity(opacity: save, child: _Stamp('SAVE', scheme.secondary)),
              ),
              Positioned(
                top: 24,
                right: 24,
                child: Opacity(opacity: skip, child: _Stamp('SKIP', scheme.error)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      border: Border.all(color: color, width: 3),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 22),
    ),
  );
}

class _DeckCard extends StatelessWidget {
  const _DeckCard({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      elevation: 3,
      clipBehavior: Clip.antiAlias,
      // A short card (landscape) cuts off the end of the description instead
      // of overflowing; swiping up opens the full job.
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            JobSourceLabel(job: job),
            AppSpacing.gapSm,
            Text(
              job.title,
              style: text.headlineSmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            Text(job.company, style: text.titleMedium),
            AppSpacing.gapXs,
            Text(
              [job.location, job.employmentType].where((t) => t.isNotEmpty).join(' · '),
              style: text.bodyMedium,
            ),
            if (job.salaryText != null) Text(job.salaryText!, style: text.bodyMedium),
            AppSpacing.gapMd,
            if (job.requirements.isNotEmpty) ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final r in job.requirements.take(5))
                    Chip(label: Text(r), visualDensity: VisualDensity.compact),
                ],
              ),
              AppSpacing.gapSm,
            ],
            Text(job.description, style: text.bodyMedium),
          ],
        ),
      ),
    );
  }
}

/// Skip, undo, open and save buttons (also used without gestures, for
/// accessibility).
class _DeckControls extends StatelessWidget {
  const _DeckControls({
    required this.canUndo,
    required this.enabled,
    required this.onSkip,
    required this.onOpen,
    required this.onSave,
    required this.onUndo,
    this.axis = Axis.horizontal,
  });

  final bool canUndo;
  final bool enabled;
  final VoidCallback onSkip;
  final VoidCallback onOpen;
  final VoidCallback onSave;
  final VoidCallback onUndo;
  final Axis axis;

  _DeckControls vertical() => _DeckControls(
    canUndo: canUndo,
    enabled: enabled,
    onSkip: onSkip,
    onOpen: onOpen,
    onSave: onSave,
    onUndo: onUndo,
    axis: Axis.vertical,
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget button(Key key, String tip, IconData icon, Color color, VoidCallback? onTap) => Padding(
      padding: const EdgeInsets.all(6),
      child: IconButton.filledTonal(
        key: key,
        tooltip: tip,
        iconSize: 28,
        onPressed: onTap,
        icon: Icon(icon, color: onTap == null ? null : color),
      ),
    );
    return Flex(
      direction: axis,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        button(
          const Key('deck_skip'),
          'Skip',
          Icons.close_rounded,
          scheme.error,
          enabled ? onSkip : null,
        ),
        button(
          const Key('deck_undo'),
          'Undo',
          Icons.undo_rounded,
          scheme.onSurfaceVariant,
          canUndo ? onUndo : null,
        ),
        button(
          const Key('deck_open'),
          'Open details',
          Icons.arrow_upward_rounded,
          scheme.primary,
          enabled ? onOpen : null,
        ),
        button(
          const Key('deck_save'),
          'Save',
          Icons.bookmark_add_rounded,
          scheme.secondary,
          enabled ? onSave : null,
        ),
      ],
    );
  }
}
