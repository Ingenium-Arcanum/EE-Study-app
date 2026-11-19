import 'package:flutter/material.dart';

/// A rank on the XP ladder. Ranks go up with total XP and never go down.
class Rank {
  const Rank(this.level, this.title, this.minXp, this.icon, this.color);

  /// 0 for the first rank, 1 for the next, ...
  final int level;
  final String title;

  /// Total XP needed to reach this rank.
  final int minXp;
  final IconData icon;
  final Color color;

  bool get isLast => level == ranks.length - 1;

  /// The rank after this one, or null for the top rank.
  Rank? get next => isLast ? null : ranks[level + 1];

  /// Progress from this rank to the next, 0..1 (1 for the top rank).
  double progress(int xp) {
    final n = next;
    if (n == null) return 1;
    return ((xp - minXp) / (n.minXp - minXp)).clamp(0.0, 1.0);
  }

  /// XP still needed for the next rank (0 for the top rank).
  int xpToNext(int xp) {
    final n = next;
    return n == null ? 0 : (n.minXp - xp).clamp(0, n.minXp);
  }

  /// "a Technician" / "an Engineer".
  String get withArticle => '${'AEIOU'.contains(title[0]) ? 'an' : 'a'} $title';
}

const _green = Color(0xFF58CC02);
const _blue = Color(0xFF1CB0F6);
const _purple = Color(0xFFCE82FF);
const _orange = Color(0xFFFF9600);
const _red = Color(0xFFFF4B4B);
const _gold = Color(0xFFFFC800);

/// The full ladder. Completing every lesson once is worth about 15 000 XP, so
/// the top ranks need practice, reviews and exams on top of that.
const ranks = [
  Rank(0, 'Freshman', 0, Icons.lightbulb_rounded, _green),
  Rank(1, 'Lab Assistant', 100, Icons.science_rounded, _green),
  Rank(2, 'Intern', 250, Icons.badge_rounded, _blue),
  Rank(3, 'Technician', 500, Icons.handyman_rounded, _blue),
  Rank(4, 'Junior Engineer', 1000, Icons.electrical_services_rounded, _purple),
  Rank(5, 'Engineer', 1750, Icons.engineering_rounded, _purple),
  Rank(6, 'Senior Engineer', 3000, Icons.memory_rounded, _orange),
  Rank(7, 'Lead Engineer', 5000, Icons.hub_rounded, _orange),
  Rank(8, 'Principal Engineer', 8000, Icons.architecture_rounded, _red),
  Rank(9, 'Chief Engineer', 12000, Icons.military_tech_rounded, _red),
  Rank(10, 'Professor', 17500, Icons.school_rounded, _gold),
  Rank(11, 'Legend', 25000, Icons.auto_awesome_rounded, _gold),
];

/// The rank for [xp] total XP.
Rank rankFor(int xp) => ranks.lastWhere((r) => xp >= r.minXp, orElse: () => ranks.first);
