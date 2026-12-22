import '../lesson/lesson_session.dart';
import '../state/progress_store.dart';
import 'lis_animator.dart';

/// What Lis does at some moment: a mood and, when he has something to say,
/// one short line.
///
/// His lines are dry and brief. He never scolds and never begs: a missed day
/// is stated as a fact, and the next step is always a small one.
class LisSays {
  const LisSays(this.mood, [this.line]);

  final LisMood mood;
  final String? line;

  @override
  bool operator ==(Object other) => other is LisSays && other.mood == mood && other.line == line;

  @override
  int get hashCode => Object.hash(mood, line);

  @override
  String toString() => 'LisSays($mood, $line)';
}

/// After this many days without studying he is found asleep.
const lisSleepsAfterDays = 3;

/// What the home screen knows when it greets the learner.
class LisHome {
  const LisHome({
    required this.now,
    required this.lastStudied,
    required this.streak,
    required this.todayXp,
    required this.dailyGoal,
    this.dueReviews = 0,
  });

  /// Reads everything from the saved progress.
  factory LisHome.of(ProgressStore store) {
    DateTime? last;
    store.xpByDay.forEach((day, xp) {
      if (xp <= 0) return;
      final d = DateTime.parse(day);
      if (last == null || d.isAfter(last!)) last = d;
    });
    return LisHome(
      now: store.now,
      lastStudied: last,
      streak: store.streak,
      todayXp: store.todayXp,
      dailyGoal: store.dailyGoal,
      dueReviews: store.dueReviewCount,
    );
  }

  final DateTime now;

  /// The last day with XP, or null when nothing was ever studied.
  final DateTime? lastStudied;
  final int streak;
  final int todayXp;
  final int dailyGoal;
  final int dueReviews;

  /// Whole calendar days since the last day with XP: 0 is today.
  int? get daysAway {
    final last = lastStudied;
    if (last == null) return null;
    final today = DateTime.utc(now.year, now.month, now.day);
    return today.difference(DateTime.utc(last.year, last.month, last.day)).inDays;
  }
}

String _hello(DateTime now) => switch (now.hour) {
      < 5 => 'Still up.',
      < 12 => 'Morning.',
      < 18 => 'Afternoon.',
      _ => 'Evening.',
    };

String _reviews(int n) => n == 1 ? '1 review question is due.' : '$n review questions are due.';

/// The greeting on the home screen. [woken] is set once the learner has
/// tapped him awake.
LisSays lisGreeting(LisHome h, {bool woken = false}) {
  final away = h.daysAway;
  if (away == null) {
    return const LisSays(LisMood.idle, "I'm Lis. I'll be around while you study. The first lesson is short.");
  }
  if (away >= lisSleepsAfterDays) {
    if (woken) return const LisSays(LisMood.startled, "Oh. You're back. One short lesson and we're going again.");
    return LisSays(LisMood.asleep, 'Lis nodded off $away days ago. Tap him, or start a lesson.');
  }
  if (away == 0) {
    if (h.todayXp >= h.dailyGoal) {
      return LisSays(
        LisMood.happy,
        h.streak >= 2 ? "Today's goal is done. ${h.streak} days in a row." : "Today's goal is done. Anything more is extra.",
      );
    }
    final left = h.dailyGoal - h.todayXp;
    return LisSays(
      LisMood.idle,
      h.dueReviews > 0 ? "$left XP to today's goal. ${_reviews(h.dueReviews)}" : "$left XP to today's goal. One lesson should do it.",
    );
  }
  final hello = _hello(h.now);
  if (away == 1) {
    final run = h.streak >= 2
        ? '${h.streak} days in a row. Today makes ${h.streak + 1}.'
        : 'Yesterday was a start. Today makes two.';
    return LisSays(LisMood.idle, '$hello $run');
  }
  // A day or two missed, not long enough to fall asleep over.
  return LisSays(
    LisMood.idle,
    h.dueReviews > 0 ? '$hello ${_reviews(h.dueReviews)} A good place to pick it up.' : '$hello A day off happens. The next lesson is right here.',
  );
}

/// His reaction to a checked answer. [run] counts the first-try correct
/// answers in a row, this one included.
LisSays lisAnswer({required bool correct, required bool firstTry, int run = 0}) {
  if (!correct) {
    return LisSays(
      LisMood.startled,
      firstTry ? 'Back later, with new numbers.' : 'It comes round once more. No rush.',
    );
  }
  if (!firstTry) return const LisSays(LisMood.happy, 'That one is fixed.');
  return LisSays(
    LisMood.happy,
    switch (run) {
      3 => 'Three in a row.',
      5 => 'Five in a row.',
      10 => 'Ten in a row. Noted.',
      _ => null,
    },
  );
}

/// What he says at the end of a lesson, review or practice session.
LisSays lisSessionDone({
  required SessionKind kind,
  required double accuracy,
  required int questions,
  required int mistakes,
  required XpGain gain,
  required int streak,
}) {
  final rank = gain.newRank;
  if (rank != null) return LisSays(LisMood.cheer, '${rank.title}. It suits you.');
  if (gain.goalBoost) {
    return LisSays(
      LisMood.cheer,
      streak >= 2 ? "That was today's goal. $streak days in a row." : "That was today's goal. See you tomorrow.",
    );
  }
  if (questions > 0 && accuracy >= 0.999) {
    return const LisSays(LisMood.cheer, 'No mistakes. I have nothing to add.');
  }
  if (kind == SessionKind.review) {
    return const LisSays(LisMood.happy, 'Review done. Those will stick longer now.');
  }
  if (mistakes > 0) {
    return const LisSays(LisMood.happy, 'Done. The ones you missed come back until they stick.');
  }
  return const LisSays(LisMood.happy, 'Done. Same time tomorrow.');
}

/// What he says under an exam result. [score] is 0 to 1. The screen already
/// gives the verdict; he only adds what to do next.
LisSays lisExamDone(double score) {
  if (score >= 0.8) return const LisSays(LisMood.cheer, 'Clean run. Try more questions next time.');
  if (score >= 0.55) return const LisSays(LisMood.happy, 'Passed. Come back to the weak units tomorrow.');
  return const LisSays(LisMood.idle, 'Now you know where to look. That is what a practice exam is for.');
}
