import 'package:ee_study/models/rank.dart';
import 'package:ee_study/state/progress_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late DateTime now;

  Future<ProgressStore> store() async {
    final prefs = await SharedPreferences.getInstance();
    return ProgressStore(prefs, clock: () => now);
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 3, 10, 12);
  });

  test('streak counts consecutive days with XP', () async {
    final s = await store();
    expect(s.streak, 0);
    s.awardXp(10);
    expect(s.streak, 1);
    now = DateTime(2026, 3, 11, 9);
    expect(s.streak, 1, reason: 'yesterday still counts until today ends');
    s.awardXp(5);
    expect(s.streak, 2);
    now = DateTime(2026, 3, 13, 9);
    expect(s.streak, 0);
    expect(s.longestStreak, 2);
  });

  test('lessons and XP persist', () async {
    final s = await store();
    final xp = s.completeLesson('l1', accuracy: 1, questions: 6).total;
    expect(xp, ProgressStore.xpFor(accuracy: 1, questions: 6));
    expect(s.isCompleted('l1'), isTrue);
    // Saving is async; let it finish, then reload from preferences.
    await Future<void>.delayed(Duration.zero);
    final reloaded = await store();
    expect(reloaded.isCompleted('l1'), isTrue);
    expect(reloaded.xp, xp);
    expect(reloaded.todayXp, xp);
  });

  test('spaced repetition moves items through the boxes', () async {
    final s = await store();
    s.recordAnswer('l1/q1', correct: false);
    expect(s.reviewCount, 1);
    expect(s.dueReviewCount, 1);
    // Retrying in the same lesson (not a first try) does not promote.
    s.recordAnswer('l1/q1', correct: true, firstTry: false);
    expect(s.reviews['l1/q1']!.box, 0);
    // Correct review: box 1, due tomorrow.
    s.recordAnswer('l1/q1', correct: true);
    expect(s.reviews['l1/q1']!.box, 1);
    expect(s.dueReviewCount, 0);
    // Answering early (not due) changes nothing.
    s.recordAnswer('l1/q1', correct: true);
    expect(s.reviews['l1/q1']!.box, 1);
    // Walk through all boxes until mastered.
    for (final days in ProgressStore.reviewIntervals) {
      now = now.add(Duration(days: days));
      expect(s.dueReviewCount, 1);
      s.recordAnswer('l1/q1', correct: true);
    }
    expect(s.reviewCount, 0);
    expect(s.masteredCount, 1);
    // A mistake on a mastered-then-wrong item starts over.
    s.recordAnswer('l1/q1', correct: false);
    expect(s.reviews['l1/q1']!.box, 0);
    expect(s.reviews['l1/q1']!.lapses, 1);
  });

  test('old saves with a streak field are migrated', () async {
    SharedPreferences.setMockInitialValues({
      'progress.v1': '{"xp":5,"mistakes":{"a/b":{"n":2,"t":"2026-03-09T10:00:00.000","s":1}}}',
    });
    final s = await store();
    expect(s.reviews['a/b']!.box, 1);
    expect(s.dueReviewCount, 1, reason: 'migrated items are due immediately');
  });

  test('backup round trip and invalid files', () async {
    final s = await store();
    s.completeLesson('l1', accuracy: 0.5, questions: 4);
    s.recordAnswer('l1/q1', correct: false);
    final backup = s.exportBackup();

    await s.reset();
    expect(s.xp, 0);
    await s.importBackup(backup);
    expect(s.isCompleted('l1'), isTrue);
    expect(s.reviewCount, 1);

    expect(() => s.importBackup('{"app":"other"}'), throwsA(isA<BackupException>()));
    expect(() => s.importBackup('not json'), throwsA(isA<BackupException>()));
    expect(s.isCompleted('l1'), isTrue, reason: 'a failed import keeps progress');
  });

  test('ranks follow total XP', () {
    expect(rankFor(0).title, 'Freshman');
    expect(rankFor(99).level, 0);
    expect(rankFor(100).title, 'Lab Assistant');
    expect(rankFor(1000000), ranks.last);
    for (var i = 1; i < ranks.length; i++) {
      expect(ranks[i].minXp, greaterThan(ranks[i - 1].minXp));
      expect(ranks[i].level, i);
    }
    final intern = rankFor(300);
    expect(intern.title, 'Intern');
    expect(intern.progress(300), closeTo(50 / 250, 1e-9));
    expect(intern.xpToNext(300), 200);
    expect(ranks.last.progress(99999), 1);
    expect(ranks.last.xpToNext(99999), 0);
    expect(rankFor(1000).withArticle, 'a Junior Engineer');
    expect(rankFor(1750).withArticle, 'an Engineer');
  });

  test('a rank-up earns one boost per rank, only once', () async {
    final s = await store();
    s.dailyGoal = 10000; // keep the daily-goal boost out of this test
    var g = s.awardXp(99);
    expect(g.newRank, isNull);
    expect(s.boosts, 0);
    g = s.awardXp(1);
    expect(g.newRank!.title, 'Lab Assistant');
    expect(g.boostsEarned, 1);
    expect(s.boosts, 1);
    // Jumping two ranks at once gives two boosts.
    g = s.awardXp(500 - 100);
    expect(g.newRank!.title, 'Technician');
    expect(g.boostsEarned, 2);
    expect(s.boosts, 3);
    g = s.awardXp(10);
    expect(g.newRank, isNull);
    expect(g.boostsEarned, 0);
  });

  test('reaching the daily goal earns a boost once a day', () async {
    final s = await store();
    s.dailyGoal = 30;
    expect(s.awardXp(20).goalBoost, isFalse);
    final g = s.awardXp(15);
    expect(g.goalBoost, isTrue);
    expect(s.boosts, 1);
    expect(s.awardXp(15).goalBoost, isFalse, reason: 'already past the goal');
    // Raising the goal and reaching it again the same day gives nothing more.
    s.dailyGoal = 80;
    expect(s.awardXp(40).goalBoost, isFalse);
    expect(s.boosts, 1);
    // A new day, a new chance (small goal, so no rank-up mixes in).
    now = DateTime(2026, 3, 11, 9);
    s.dailyGoal = 5;
    expect(s.awardXp(5).goalBoost, isTrue);
    expect(s.boosts, 2);
    expect(s.rank.level, 0);
  });

  test('a running boost doubles XP until it ends', () async {
    final s = await store();
    s.dailyGoal = 10000;
    expect(s.startBoost(), isFalse, reason: 'no boost saved');
    s.awardXp(100); // rank-up: one boost
    expect(s.boosts, 1);
    expect(s.startBoost(), isTrue);
    expect(s.boosts, 0);
    expect(s.boostActive, isTrue);
    expect(s.boostRemaining, ProgressStore.boostDuration);

    var g = s.awardXp(12);
    expect(g.boosted, isTrue);
    expect(g.base, 12);
    expect(g.total, 24);
    expect(s.xp, 124);
    expect(s.todayXp, 124);

    // A lesson started during the boost but finished after it still counts.
    final started = now.add(const Duration(minutes: 10));
    now = now.add(const Duration(minutes: 20));
    expect(s.boostActive, isFalse);
    g = s.awardXp(10, started: started);
    expect(g.total, 20);
    // One started after the boost ended does not.
    g = s.awardXp(10, started: now.subtract(const Duration(minutes: 1)));
    expect(g.boosted, isFalse);
    expect(s.awardXp(10).total, 10);
  });

  test('starting a boost while one runs adds its time', () async {
    final s = await store();
    s.dailyGoal = 10000;
    s.awardXp(250); // Freshman -> Intern: two boosts
    expect(s.boosts, 2);
    s.startBoost();
    now = now.add(const Duration(minutes: 5));
    s.startBoost();
    expect(s.boostRemaining, ProgressStore.boostDuration * 2 - const Duration(minutes: 5));
  });

  test('boosts persist, and old saves get no boosts for past ranks', () async {
    final s = await store();
    s.dailyGoal = 10000;
    s.awardXp(600); // up to Technician: three boosts
    s.startBoost();
    await Future<void>.delayed(Duration.zero);
    final reloaded = await store();
    expect(reloaded.boosts, 2);
    expect(reloaded.boostActive, isTrue);
    expect(reloaded.rank.title, 'Technician');
    // No new boost for a rank already rewarded.
    expect(reloaded.awardXp(10).boostsEarned, 0);

    final backup = s.exportBackup();
    await s.reset();
    expect(s.boosts, 0);
    expect(s.boostActive, isFalse);
    await s.importBackup(backup);
    expect(s.boosts, 2);

    SharedPreferences.setMockInitialValues({'progress.v1': '{"xp":1200}'});
    final old = await store();
    expect(old.rank.title, 'Junior Engineer');
    expect(old.boosts, 0);
    old.dailyGoal = 10000;
    expect(old.awardXp(100).boostsEarned, 0, reason: 'still Junior Engineer');
    expect(old.awardXp(500).newRank!.title, 'Engineer');
    expect(old.boosts, 1);
  });
}
