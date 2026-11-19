// Ranks and XP boosts in the UI: the end-of-lesson summary, starting a boost
// and the rank card on the profile.
import 'package:ee_study/content/content_repository.dart';
import 'package:ee_study/lesson/lesson_complete_screen.dart';
import 'package:ee_study/lesson/lesson_session.dart';
import 'package:ee_study/main.dart';
import 'package:ee_study/models/rank.dart';
import 'package:ee_study/state/progress_store.dart';
import 'package:ee_study/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('lesson complete screen shows boost and rank-up on a small phone', (tester) async {
    // Phone width, but short, so the extra rows need scrolling.
    await tester.binding.setSurfaceSize(const Size(360, 600));
    SharedPreferences.setMockInitialValues({});
    late ProgressStore store;
    await tester.runAsync(() async => store = await ProgressStore.load());
    store.awardXp(40); // a streak, so that row shows too
    final session = LessonSession(kind: SessionKind.practice, title: 'Mixed practice', steps: const []);
    final gain = XpGain(base: 20, total: 40, newRank: ranks[2], goalBoost: true, boostsEarned: 2);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: store,
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        home: LessonCompleteScreen(session: session, gain: gain),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('+40'), findsOneWidget);
    expect(find.text('2× boost: +20 extra XP'), findsOneWidget);
    expect(find.text('RANK UP!'), findsOneWidget);
    expect(find.text("You're now an Intern"), findsOneWidget);
    expect(find.text('Daily goal reached: you earned an XP boost!'), findsOneWidget);
    expect(find.text('You earned an XP boost for ranking up!'), findsOneWidget);
    // Everything fits by scrolling; Continue is still reachable.
    await tester.ensureVisible(find.text('CONTINUE'));
    await tester.pumpAndSettle();
    expect(find.text('CONTINUE').hitTestable(), findsOneWidget);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('a boost starts from the Learn tab; the profile shows the rank', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    SharedPreferences.setMockInitialValues({});
    late ContentRepository repo;
    late ProgressStore store;
    await tester.runAsync(() async {
      repo = await ContentRepository.load();
      store = await ProgressStore.load();
    });
    store.dailyGoal = 10000;
    store.awardXp(260); // Freshman -> Intern: two boosts
    await tester.pumpWidget(EeStudyApp(content: repo, progress: store));
    await tester.pumpAndSettle();

    expect(find.text('You have 2 XP boosts'), findsOneWidget);
    await tester.tap(find.text('START'));
    await tester.pump();
    expect(store.boostActive, isTrue);
    expect(store.boosts, 1);
    expect(find.text('2× XP boost active'), findsOneWidget);
    expect(find.text('2×'), findsWidgets, reason: 'boost shows in the top bar');
    expect(find.textContaining('left · 1 more saved'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    expect(find.text('Intern'), findsOneWidget);
    expect(find.text('240 XP to Technician'), findsOneWidget);
    await tester.tap(find.text('Intern'));
    await tester.pumpAndSettle();
    expect(find.text('Ranks'), findsOneWidget);
    await tester.ensureVisible(find.text('Legend'));
    expect(find.text('25,000 XP'), findsOneWidget);

    // Unmount, so the countdown timer stops.
    await tester.pumpWidget(const SizedBox());
    await tester.binding.setSurfaceSize(null);
  });
}
