import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/rank.dart';
import '../state/progress_store.dart';
import '../ui/theme.dart';
import '../widgets/chunky_button.dart';
import 'common.dart';

const boostColor = Color(0xFFCE82FF);

String _plural(int n, String word) => '$n $word${n == 1 ? '' : 's'}';

String formatXp(int xp) {
  final s = xp.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// A round badge with the rank's icon in its colour.
class RankBadge extends StatelessWidget {
  const RankBadge(this.rank, {super.key, this.size = 56, this.locked = false});

  final Rank rank;
  final double size;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final color = locked ? AppColors.greyDark : rank.color;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border(bottom: BorderSide(color: AppColors.darken(color), width: size / 14)),
      ),
      child: Icon(locked ? Icons.lock_rounded : rank.icon, color: Colors.white, size: size * 0.55),
    );
  }
}

/// The current rank with progress towards the next; tap for the full ladder.
class RankCard extends StatelessWidget {
  const RankCard({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ProgressStore>();
    final rank = store.rank;
    final next = rank.next;
    return ChunkyCard(
      onTap: () => showRanksSheet(context),
      child: Row(children: [
        RankBadge(rank, size: 64),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('RANK ${rank.level + 1}',
                style: context.text.labelMedium
                    ?.copyWith(color: AppColors.greyDark, fontWeight: FontWeight.w800, letterSpacing: 0.6)),
            Text(rank.title, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            ProgressPill(value: rank.progress(store.xp), color: rank.color, height: 8),
            const SizedBox(height: 4),
            Text(
              next == null
                  ? '${formatXp(store.xp)} XP · top rank reached'
                  : '${formatXp(rank.xpToNext(store.xp))} XP to ${next.title}',
              style: context.text.bodySmall,
            ),
          ]),
        ),
        const SizedBox(width: 4),
        const Icon(Icons.chevron_right_rounded, color: AppColors.greyDark),
      ]),
    );
  }
}

/// Bottom sheet with every rank and how much XP it needs.
Future<void> showRanksSheet(BuildContext context) {
  final store = context.read<ProgressStore>();
  final current = store.rank;
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Ranks', style: ctx.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('Earn XP to climb the ladder. Every rank-up also gives you an XP boost.',
                style: ctx.text.bodyMedium),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(children: [
                  for (final r in ranks)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        RankBadge(r, size: 40, locked: r.level > current.level),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(r.title,
                              style: ctx.text.titleMedium?.copyWith(
                                fontWeight: r == current ? FontWeight.w900 : FontWeight.w600,
                                color: r == current ? r.color : null,
                              )),
                        ),
                        Text(r.minXp == 0 ? 'Start' : '${formatXp(r.minXp)} XP',
                            style: ctx.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                      ]),
                    ),
                ]),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Rebuilds every second while a boost runs, so countdowns stay current and
/// the UI notices when the boost ends.
class BoostTicker extends StatefulWidget {
  const BoostTicker({super.key, required this.builder});

  final Widget Function(BuildContext context, ProgressStore store) builder;

  @override
  State<BoostTicker> createState() => _BoostTickerState();
}

class _BoostTickerState extends State<BoostTicker> {
  Timer? _timer;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ProgressStore>();
    if (store.boostActive) {
      _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else {
      _timer?.cancel();
      _timer = null;
    }
    return widget.builder(context, store);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

String formatCountdown(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// Shows a running boost with its countdown, or the saved boosts with a
/// button to start one. With [alwaysShow] off it hides when there is nothing
/// to show.
class BoostCard extends StatelessWidget {
  const BoostCard({super.key, this.alwaysShow = false});

  final bool alwaysShow;

  @override
  Widget build(BuildContext context) {
    return BoostTicker(builder: (context, store) {
      final active = store.boostActive;
      final saved = store.boosts;
      if (!active && saved == 0 && !alwaysShow) return const SizedBox.shrink();
      final mult = ProgressStore.boostMultiplier;
      final minutes = ProgressStore.boostDuration.inMinutes;
      final String title;
      final String subtitle;
      if (active) {
        title = '$mult× XP boost active';
        subtitle = '${formatCountdown(store.boostRemaining)} left'
            '${saved > 0 ? ' · $saved more saved' : ''}';
      } else if (saved > 0) {
        title = 'You have ${_plural(saved, 'XP boost')}';
        subtitle = 'Start one for $minutes minutes of $mult× XP.';
      } else {
        title = 'XP boosts';
        subtitle = 'Reach your daily goal or rank up to earn $minutes minutes of $mult× XP.';
      }
      return ChunkyCard(
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: boostColor.withValues(alpha: 0.18), shape: BoxShape.circle),
            child: Icon(Icons.rocket_launch_rounded, color: AppColors.darken(boostColor, 0.1)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(subtitle, style: context.text.bodyMedium),
            ]),
          ),
          if (!active && saved > 0) ...[
            const SizedBox(width: 10),
            SizedBox(
              width: 96,
              child: ChunkyButton(label: 'Start', color: boostColor, onPressed: store.startBoost),
            ),
          ],
        ]),
      );
    });
  }
}

/// Boost, rank-up and earned-boost notes for the end of a lesson or exam.
class XpGainSummary extends StatelessWidget {
  const XpGainSummary(this.gain, {super.key});

  final XpGain gain;

  @override
  Widget build(BuildContext context) {
    final rank = gain.newRank;
    final rankBoosts = gain.boostsEarned - (gain.goalBoost ? 1 : 0);
    final notes = <String>[
      if (gain.goalBoost) 'Daily goal reached: you earned an XP boost!',
      if (rankBoosts > 0)
        'You earned ${rankBoosts == 1 ? 'an XP boost' : '$rankBoosts XP boosts'} for ranking up!',
    ];
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (gain.boosted)
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.rocket_launch_rounded, color: AppColors.darken(boostColor, 0.1), size: 20),
          const SizedBox(width: 6),
          Flexible(
            child: Text('${ProgressStore.boostMultiplier}× boost: +${gain.total - gain.base} extra XP',
                textAlign: TextAlign.center,
                style: context.text.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800, color: AppColors.darken(boostColor, 0.1))),
          ),
        ]),
      if (rank != null) ...[
        const SizedBox(height: 12),
        _RankUpBanner(rank),
      ],
      for (final n in notes) ...[
        const SizedBox(height: 8),
        Text(n,
            textAlign: TextAlign.center,
            style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
      ],
    ]);
  }
}

class _RankUpBanner extends StatelessWidget {
  const _RankUpBanner(this.rank);

  final Rank rank;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.elasticOut,
      builder: (_, v, child) => Transform.scale(scale: v, child: child),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: rank.color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: rank.color, width: 2),
        ),
        child: Row(children: [
          RankBadge(rank, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('RANK UP!',
                  style: TextStyle(
                      color: AppColors.darken(rank.color), fontWeight: FontWeight.w900, letterSpacing: 0.8)),
              Text("You're now ${rank.withArticle}",
                  style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ]),
          ),
        ]),
      ),
    );
  }
}
