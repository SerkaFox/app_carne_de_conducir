import 'dart:math';

import 'package:autoescuela_tanya/main.dart';
import 'package:flutter_test/flutter_test.dart';

Question testQuestion(String id) => Question(
  id: id,
  question: 'Pregunta $id',
  answers: const ['A', 'B', 'C'],
  correctIndex: 0,
  explanation: 'Explicación',
  image: null,
);

void main() {
  testWidgets('home screen is focused on Tanya and permiso B', (tester) async {
    await tester.pumpWidget(const AutoescuelaApp());

    expect(find.text('Tanya en Coche'), findsOneWidget);
    expect(find.textContaining('permiso B'), findsOneWidget);
    expect(find.text('Мотоциклы'), findsNothing);
    expect(find.text('Грузовые'), findsNothing);
    expect(find.text('Автобусы'), findsNothing);
  });

  test('progress separates first attempts from corrected retries', () {
    final progress = ProgressData();
    progress.recordFirstAnswer('easy', true);
    progress.recordFirstAnswer('hard', false);
    progress.recordRetryWrong('hard');
    progress.recordRetryCorrect('hard');

    expect(progress.questionsPresented, 2);
    expect(progress.questionsFirstCorrect, 1);
    expect(progress.wrongAnswers, 2);
    expect(progress.retryCorrections, 1);
    expect(progress.firstTryAccuracy, .5);
  });

  test('adaptive selection favours questions with repeated errors', () {
    final progress = ProgressData();
    for (var index = 0; index < 5; index++) {
      progress.recordFirstAnswer('hard', false);
      progress.recordFirstAnswer('easy', true);
    }
    final all = [testQuestion('hard'), testQuestion('easy')];
    final random = Random(42);
    var hardSelections = 0;
    for (var index = 0; index < 500; index++) {
      if (adaptiveQuestionSelection(all, progress, 1, random).single.id ==
          'hard') {
        hardSelections++;
      }
    }

    expect(hardSelections, greaterThan(350));
  });

  testWidgets('integrated question bank and textbook assets are complete', (
    tester,
  ) async {
    final nullableData = await tester.runAsync(loadStudyData);
    final data = nullableData!;

    expect(data.currentQuestions, hasLength(2866));
    expect(data.futureQuestions, hasLength(34));
    expect(data.sections, hasLength(19));
    expect(data.lessons, hasLength(108));
    expect(data.glossary, hasLength(276));
    expect(data.modernSigns, hasLength(15));
    expect(data.lessons.where((lesson) => lesson.isFuture), hasLength(9));
  });
}
