import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/common.dart';
import '../state/progress_store.dart';
import '../ui/theme.dart';
import 'lis_animator.dart';
import 'lis_lines.dart';
import 'lis_sprite.dart';

export 'lis_animator.dart' show LisMood;
export 'lis_lines.dart';
export 'lis_sprite.dart' show LisSprite, LisPose, LisEyes;

/// Lis, alive: give him a mood and he animates himself. A new mood plays its
/// reaction once (a hop, wide eyes); a tap makes him hop.
///
/// The widget is the size of his body, 20 by 16 sprite pixels times [scale].
/// A hop and the z's of sleep are drawn outside it, so leave some room above
/// and to the right. With animations switched off he stands still in one
/// pose that fits the mood.
class Lis extends StatefulWidget {
  const Lis({
    super.key,
    this.mood = LisMood.idle,
    this.scale = 2,
    this.lookX = 0,
    this.lookY = 0,
    this.onTap,
    this.random,
  });

  final LisMood mood;

  /// Screen pixels per sprite pixel.
  final double scale;

  /// Where he looks while idle, -1, 0 or 1 sprite pixel each way.
  final int lookX;
  final int lookY;

  /// Called on a tap, after his own hop.
  final VoidCallback? onTap;
  final math.Random? random;

  @override
  State<Lis> createState() => _LisState();
}

class _LisState extends State<Lis> {
  late final LisAnimator _animator = LisAnimator(
    mood: widget.mood,
    lookX: widget.lookX,
    lookY: widget.lookY,
    random: widget.random,
  );
  Timer? _timer;
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    // No stepping while animations are off or he is on a hidden tab.
    if (_still || !TickerMode.valuesOf(context).enabled) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(LisAnimator.tick, (_) => _step());
    }
  }

  @override
  void didUpdateWidget(Lis old) {
    super.didUpdateWidget(old);
    _animator
      ..lookX = widget.lookX
      ..lookY = widget.lookY;
    if (old.mood != widget.mood) _animator.setMood(widget.mood);
  }

  void _step() {
    final before = _animator.pose;
    _animator.advance();
    // Most steps change nothing; only a new pose is worth a frame.
    if (_animator.pose != before) setState(() {});
  }

  void _tap() {
    if (!_still) setState(_animator.poke);
    widget.onTap?.call();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pose = _still
        ? LisAnimator.still(widget.mood, lookX: widget.lookX, lookY: widget.lookY)
        : _animator.pose;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _tap,
      child: LisSprite(pose: pose, scale: widget.scale),
    );
  }
}

/// Lis greeting the learner on the home screen: how long they have been
/// away, the streak, today's goal and waiting reviews decide what he says.
class LisHomeCard extends StatefulWidget {
  const LisHomeCard({super.key});

  @override
  State<LisHomeCard> createState() => _LisHomeCardState();
}

class _LisHomeCardState extends State<LisHomeCard> {
  bool _woken = false;

  @override
  Widget build(BuildContext context) {
    final home = LisHome.of(context.watch<ProgressStore>());
    final says = lisGreeting(home, woken: _woken);
    return ChunkyCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          Padding(
            // Room for a hop and for the z's of sleep.
            padding: const EdgeInsets.only(top: 14, right: 22),
            child: Lis(
              mood: says.mood,
              scale: 3,
              onTap: says.mood == LisMood.asleep ? () => setState(() => _woken = true) : null,
            ),
          ),
          Expanded(
            child: Text(
              says.line ?? '',
              style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lis with a line next to him, centred: for result screens.
class LisLine extends StatelessWidget {
  const LisLine(this.says, {super.key});

  final LisSays says;

  @override
  Widget build(BuildContext context) {
    final line = says.line;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Lis(mood: says.mood),
          if (line != null) ...[
            const SizedBox(width: 12),
            Flexible(
              child: Text(line, style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
            ),
          ],
        ],
      ),
    );
  }
}

/// A small, still Lis in front of one of his lines, for tight places.
class LisCaption extends StatelessWidget {
  const LisCaption(this.line, {super.key, this.style});

  final String line;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const LisSprite(scale: 1),
        const SizedBox(width: 8),
        Flexible(child: Text(line, style: style)),
      ],
    );
  }
}
