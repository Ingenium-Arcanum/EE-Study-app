// Lis, the study companion: what he says and when, how he moves, and that
// he shows up on the screens.
import 'dart:math' as math;

import 'package:ee_study/content/content_repository.dart';
import 'package:ee_study/lesson/lesson_complete_screen.dart';
import 'package:ee_study/lesson/lesson_session.dart';
import 'package:ee_study/lis/lis.dart';
import 'package:ee_study/lis/lis_animator.dart';
import 'package:ee_study/lis/lis_sprite.dart';
import 'package:ee_study/main.dart';
import 'package:ee_study/models/rank.dart';
import 'package:ee_study/state/progress_store.dart';
import 'package:ee_study/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

LisHome _home({
  int hour = 9,
  int? daysAway,
  int streak = 0,
  int todayXp = 0,
  int goal = 30,
  int due = 0,
}) {
  final now = DateTime(2026, 3, 10, hour);
  return LisHome(
    now: now,
    lastStudied: daysAway == null ? null : DateTime(2026, 3, 10 - daysAway),
    streak: streak,
    todayXp: todayXp,
    dailyGoal: goal,
    dueReviews: due,
  );
}

LisPose _poseOf(WidgetTester tester) =>
    tester.widget<LisSprite>(find.byType(LisSprite).first).pose;

void main() {
  group('greeting', () {
    test('introduces himself before the first lesson', () {
      final says = lisGreeting(_home());
      expect(says.mood, LisMood.idle);
      expect(says.line, startsWith("I'm Lis."));
    });

    test('counts what is left of the daily goal, and mentions reviews', () {
      expect(lisGreeting(_home(daysAway: 0, todayXp: 12)).line,
          "18 XP to today's goal. One lesson should do it.");
      expect(lisGreeting(_home(daysAway: 0, todayXp: 12, due: 1)).line,
          "18 XP to today's goal. 1 review question is due.");
      expect(lisGreeting(_home(daysAway: 0, todayXp: 12, due: 4)).line,
          "18 XP to today's goal. 4 review questions are due.");
    });

    test('is happy once the goal is reached', () {
      expect(lisGreeting(_home(daysAway: 0, todayXp: 30, streak: 1)),
          const LisSays(LisMood.happy, "Today's goal is done. Anything more is extra."));
      expect(lisGreeting(_home(daysAway: 0, todayXp: 45, streak: 6)),
          const LisSays(LisMood.happy, "Today's goal is done. 6 days in a row."));
    });

    test('notices the streak and the time of day', () {
      expect(lisGreeting(_home(daysAway: 1, streak: 4)).line,
          'Morning. 4 days in a row. Today makes 5.');
      expect(lisGreeting(_home(daysAway: 1, streak: 1, hour: 20)).line,
          'Evening. Yesterday was a start. Today makes two.');
      expect(lisGreeting(_home(daysAway: 1, streak: 2, hour: 14)).line, startsWith('Afternoon.'));
      expect(lisGreeting(_home(daysAway: 1, streak: 2, hour: 2)).line, startsWith('Still up.'));
    });

    test('a missed day is no drama', () {
      final says = lisGreeting(_home(daysAway: 2));
      expect(says.mood, LisMood.idle);
      expect(says.line, 'Morning. A day off happens. The next lesson is right here.');
      expect(lisGreeting(_home(daysAway: 2, due: 3)).line,
          'Morning. 3 review questions are due. A good place to pick it up.');
    });

    test('falls asleep after days away, and wakes on a tap', () {
      final asleep = lisGreeting(_home(daysAway: lisSleepsAfterDays));
      expect(asleep.mood, LisMood.asleep);
      expect(asleep.line, 'Lis nodded off 3 days ago. Tap him, or start a lesson.');
      expect(lisGreeting(_home(daysAway: 40)).mood, LisMood.asleep);
      final woken = lisGreeting(_home(daysAway: 40), woken: true);
      expect(woken.mood, LisMood.startled);
      expect(woken.line, startsWith("Oh. You're back."));
    });

    test('no line shouts', () {
      final all = [
        for (final away in [null, 0, 1, 2, 3, 9])
          for (final xp in [0, 10, 30])
            for (final due in [0, 2])
              for (final woken in [false, true])
                lisGreeting(_home(daysAway: away, todayXp: away == 0 ? xp : 0, streak: 3, due: due),
                    woken: woken),
      ];
      for (final says in all) {
        expect(says.line, isNotNull);
        expect(says.line, isNot(contains('!')));
        expect(says.line!.length, lessThan(80));
      }
    });

    test('reads the last study day from saved progress', () async {
      SharedPreferences.setMockInitialValues({});
      var now = DateTime(2026, 3, 10, 12);
      final store = ProgressStore(await SharedPreferences.getInstance(), clock: () => now);
      expect(LisHome.of(store).daysAway, isNull);
      store.awardXp(10);
      expect(LisHome.of(store).daysAway, 0);
      // Across the change to summer time, days are still whole days.
      now = DateTime(2026, 3, 30, 0, 30);
      final home = LisHome.of(store);
      expect(home.daysAway, 20);
      expect(lisGreeting(home).mood, LisMood.asleep);
      store.awardXp(10);
      expect(lisGreeting(LisHome.of(store)).mood, LisMood.idle);
    });
  });

  group('answers', () {
    test('a right answer makes him happy; only a run gets a line', () {
      expect(lisAnswer(correct: true, firstTry: true, run: 1), const LisSays(LisMood.happy));
      expect(lisAnswer(correct: true, firstTry: true, run: 3).line, 'Three in a row.');
      expect(lisAnswer(correct: true, firstTry: true, run: 4).line, isNull);
      expect(lisAnswer(correct: true, firstTry: true, run: 5).line, 'Five in a row.');
      expect(lisAnswer(correct: true, firstTry: true, run: 10).line, 'Ten in a row. Noted.');
    });

    test('a wrong answer startles him, and he says what happens next', () {
      expect(lisAnswer(correct: false, firstTry: true),
          const LisSays(LisMood.startled, 'Back later, with new numbers.'));
      expect(lisAnswer(correct: false, firstTry: false),
          const LisSays(LisMood.startled, 'It comes round once more. No rush.'));
    });

    test('a mistake put right is noted', () {
      expect(lisAnswer(correct: true, firstTry: false, run: 3),
          const LisSays(LisMood.happy, 'That one is fixed.'));
    });
  });

  group('end of a session', () {
    LisSays done({
      SessionKind kind = SessionKind.lesson,
      double accuracy = 0.8,
      int mistakes = 1,
      XpGain gain = const XpGain(base: 15, total: 15),
      int streak = 1,
    }) =>
        lisSessionDone(
            kind: kind, accuracy: accuracy, questions: 5, mistakes: mistakes, gain: gain, streak: streak);

    test('a new rank comes first, then the daily goal, then a perfect score', () {
      expect(
          done(accuracy: 1, mistakes: 0, gain: XpGain(base: 15, total: 15, newRank: ranks[2], goalBoost: true)),
          const LisSays(LisMood.cheer, 'Intern. It suits you.'));
      expect(done(accuracy: 1, mistakes: 0, gain: const XpGain(base: 15, total: 15, goalBoost: true), streak: 4),
          const LisSays(LisMood.cheer, "That was today's goal. 4 days in a row."));
      expect(done(gain: const XpGain(base: 15, total: 15, goalBoost: true)).line,
          "That was today's goal. See you tomorrow.");
      expect(done(accuracy: 1, mistakes: 0), const LisSays(LisMood.cheer, 'No mistakes. I have nothing to add.'));
    });

    test('an ordinary finish is a quiet one', () {
      expect(done(kind: SessionKind.review).line, 'Review done. Those will stick longer now.');
      expect(done(), const LisSays(LisMood.happy, 'Done. The ones you missed come back until they stick.'));
      expect(done(kind: SessionKind.practice, mistakes: 0).line, 'Done. Same time tomorrow.');
    });

    test('an exam gets a next step, never a telling-off', () {
      expect(lisExamDone(0.9).mood, LisMood.cheer);
      expect(lisExamDone(0.8).mood, LisMood.cheer);
      expect(lisExamDone(0.6), const LisSays(LisMood.happy, 'Passed. Come back to the weak units tomorrow.'));
      expect(lisExamDone(0), isNot(const LisSays(LisMood.startled)));
      expect(lisExamDone(0).mood, LisMood.idle);
      expect(lisExamDone(0).line, startsWith('Now you know where to look.'));
    });
  });

  group('sprite', () {
    int area(LisPose pose, LisInk ink) =>
        lisRects(pose).where((r) => r.$5 == ink).fold(0, (n, r) => n + r.$3 * r.$4);

    test('the body is the 20 by 16 fleur-de-lis block', () {
      expect(lisBody, hasLength(14));
      expect(lisBody.every((row) => row.length == lisWidth), isTrue);
      final letters = lisBody.join();
      expect(area(const LisPose(), LisInk.body), 'a'.allMatches(letters).length);
      // The shade, plus two feet of 2 by 2.
      expect(area(const LisPose(), LisInk.shade), 's'.allMatches(letters).length + 8);
      // The middle point is the tallest.
      expect(lisBody[1].indexOf('a'), 9);
      expect(lisBody[3].indexOf('a'), 3);
    });

    test('eyes: open 2x3, wide 2x4, happy an arc, shut a 4x1 dash', () {
      expect(area(const LisPose(), LisInk.eye), 12);
      expect(area(const LisPose(eyes: LisEyes.wide), LisInk.eye), 16);
      expect(area(const LisPose(eyes: LisEyes.happy), LisInk.eye), 8);
      expect(area(const LisPose(eyes: LisEyes.dash), LisInk.eye), 8);
      expect(lisRects(const LisPose()), contains((5, 8, 2, 3, LisInk.eye)));
      expect(lisRects(const LisPose(lookX: -1, lookY: 1)), contains((12, 9, 2, 3, LisInk.eye)));
      expect(lisRects(const LisPose(eyes: LisEyes.dash)), contains((4, 9, 4, 1, LisInk.eye)));
    });

    test('feet dangle in the air, and sleep adds z\'s', () {
      expect(lisRects(const LisPose()), contains((4, 14, 2, 2, LisInk.shade)));
      expect(lisRects(const LisPose(feet: LisFeet.dangle)), contains((5, 14, 1, 3, LisInk.shade)));
      expect(area(const LisPose(), LisInk.sleep), 0);
      expect(area(const LisPose(zzz: 1), LisInk.sleep), 7);
      expect(area(const LisPose(zzz: 3), LisInk.sleep), 21);
    });
  });

  group('movement', () {
    List<LisPose> run(LisAnimator a, int steps) => [
          a.pose,
          for (var i = 0; i < steps; i++) (a..advance()).pose,
        ];

    test('idle: stands, blinks and glances, never leaves the ground', () {
      final poses = run(LisAnimator(random: math.Random(1)), 600);
      expect(poses.first, const LisPose());
      expect(poses.every((p) => p.lift == 0 && p.feet == LisFeet.stand && p.zzz == 0), isTrue);
      expect(poses.any((p) => p.eyes == LisEyes.dash), isTrue, reason: 'blinks');
      expect(poses.any((p) => p.eyes == LisEyes.open && p.lookX != 0), isTrue, reason: 'glances');
      expect(poses.where((p) => p.eyes == LisEyes.open).length, greaterThan(500));
    });

    test('happy: one small hop with happy eyes, then back to normal', () {
      final poses = run(LisAnimator(mood: LisMood.happy, random: math.Random(1)), 80);
      expect(poses.take(LisAnimator.hop.length).map((p) => p.lift), LisAnimator.hop);
      expect(poses.take(LisAnimator.hop.length).every((p) => p.feet == LisFeet.dangle), isTrue);
      expect(poses.first.eyes, LisEyes.happy);
      expect(poses.skip(LisAnimator.hop.length).every((p) => p.lift == 0), isTrue);
      expect(poses.last.eyes, isNot(LisEyes.happy));
    });

    test('cheer: three hops', () {
      final poses = run(LisAnimator(mood: LisMood.cheer, random: math.Random(1)), 80);
      var takeoffs = 0;
      for (var i = 1; i < poses.length; i++) {
        if (poses[i].lift > 0 && poses[i - 1].lift == 0) takeoffs++;
      }
      // The first hop starts on the very first pose.
      expect(takeoffs + 1, 3);
      expect(poses.last.lift, 0);
    });

    test('startled: wide eyes, then a look down, never a hop', () {
      final poses = run(LisAnimator(mood: LisMood.startled, random: math.Random(1)), 40);
      expect(poses.first.eyes, LisEyes.wide);
      expect(poses.every((p) => p.lift == 0), isTrue);
      final after = poses.firstWhere((p) => p.eyes == LisEyes.open);
      expect((after.lookX, after.lookY), (0, 1));
    });

    test('asleep: eyes shut, z\'s rising; a tap does not move him', () {
      final a = LisAnimator(mood: LisMood.asleep, random: math.Random(1));
      a.poke();
      final poses = run(a, 60);
      expect(poses.every((p) => p.eyes == LisEyes.dash && p.lift == 0), isTrue);
      expect(poses.map((p) => p.zzz).toSet(), {1, 2, 3});
    });

    test('a tap makes him hop; a new mood starts over', () {
      final a = LisAnimator(random: math.Random(1))..poke();
      expect(a.pose.lift, LisAnimator.hop.first);
      a.setMood(LisMood.startled);
      expect(a.pose, const LisPose(eyes: LisEyes.wide));
    });
  });

  group('on screen', () {
    Widget host(Widget child, {bool still = false}) => MaterialApp(
          theme: buildTheme(Brightness.light),
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: Scaffold(body: Center(child: child)),
          ),
        );

    testWidgets('he renders at his size, reacts to a mood and settles', (tester) async {
      final mood = ValueNotifier(LisMood.idle);
      await tester.pumpWidget(host(ValueListenableBuilder(
        valueListenable: mood,
        builder: (_, m, _) => Lis(mood: m, scale: 3, random: math.Random(1)),
      )));
      expect(tester.getSize(find.byType(Lis)), const Size(60, 48));
      expect(find.byType(CustomPaint), findsWidgets);
      expect(_poseOf(tester), const LisPose());

      mood.value = LisMood.happy;
      await tester.pump();
      expect(_poseOf(tester).lift, greaterThan(0));
      expect(_poseOf(tester).eyes, LisEyes.happy);
      await tester.pump(const Duration(seconds: 1));
      expect(_poseOf(tester).lift, 0);
      await tester.pump(const Duration(seconds: 2));
      expect(_poseOf(tester).eyes, isNot(LisEyes.happy));

      await tester.tap(find.byType(Lis));
      await tester.pump();
      expect(_poseOf(tester).lift, greaterThan(0));
      await tester.pump(const Duration(seconds: 1));
      expect(_poseOf(tester).lift, 0);
      // He runs on a timer, not on frames, so screens with him on still settle.
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('with animations off he stands still', (tester) async {
      await tester.pumpWidget(host(const Lis(mood: LisMood.cheer), still: true));
      expect(_poseOf(tester), const LisPose(eyes: LisEyes.happy));
      await tester.tap(find.byType(Lis));
      await tester.pump(const Duration(seconds: 5));
      expect(_poseOf(tester), const LisPose(eyes: LisEyes.happy));
    });

    testWidgets('the home screen greets, and wakes him after days away', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 740));
      SharedPreferences.setMockInitialValues({});
      late ContentRepository repo;
      await tester.runAsync(() async => repo = await ContentRepository.load());
      var now = DateTime(2026, 3, 10, 9);
      final store = ProgressStore(await SharedPreferences.getInstance(), clock: () => now);
      await tester.pumpWidget(EeStudyApp(content: repo, progress: store));
      await tester.pumpAndSettle();
      expect(find.textContaining("I'm Lis."), findsOneWidget);

      store.awardXp(10);
      await tester.pumpAndSettle();
      expect(find.text("20 XP to today's goal. One lesson should do it."), findsOneWidget);

      now = DateTime(2026, 3, 15, 9);
      store.dailyGoal = 20; // any change, so the screen rebuilds on the new day
      await tester.pump();
      expect(find.text('Lis nodded off 5 days ago. Tap him, or start a lesson.'), findsOneWidget);
      expect(_poseOf(tester).eyes, LisEyes.dash);
      expect(_poseOf(tester).zzz, greaterThan(0));

      await tester.tap(find.byType(Lis).first);
      await tester.pump();
      expect(find.textContaining("Oh. You're back."), findsOneWidget);
      expect(_poseOf(tester).eyes, LisEyes.wide);
      await tester.pumpAndSettle();
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('he closes a lesson with a line', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 600));
      SharedPreferences.setMockInitialValues({});
      late ProgressStore store;
      await tester.runAsync(() async => store = await ProgressStore.load());
      final session = LessonSession(kind: SessionKind.practice, title: 'Mixed practice', steps: const []);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: LessonCompleteScreen(session: session, gain: const XpGain(base: 10, total: 10)),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.byType(Lis), findsOneWidget);
      expect(find.text('Done. Same time tomorrow.'), findsOneWidget);
      await tester.ensureVisible(find.text('CONTINUE'));
      await tester.pumpAndSettle();
      expect(find.text('CONTINUE').hitTestable(), findsOneWidget);
      await tester.binding.setSurfaceSize(null);
    });
  });
}
