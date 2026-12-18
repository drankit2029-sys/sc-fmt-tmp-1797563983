import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_companion/core/question/question.dart';
import 'package:study_companion/data/db/app_database.dart';
import 'package:study_companion/data/repositories/question_repository.dart';
import 'package:study_companion/feature/practice/practice_session.dart';
import 'package:study_companion/feature/practice/question_pack_loader.dart';

import 'practice_fixtures.dart';

void main() {
  late AppDatabase db;
  late QuestionRepository repo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = QuestionRepository(db);
    await QuestionPackLoader(repository: repo, bundle: FakePackBundle()).load();
  });

  tearDown(() async {
    await db.close();
  });

  test('questionFromRow rebuilds the domain question', () async {
    final row = await repo.getQuestion('t_phy_mcq_1');
    final question = questionFromRow(row!)!;
    expect(question.id, 't_phy_mcq_1');
    expect(question.type, QuestionType.mcqSingle);
    expect(question.options.length, 4);
    expect((question.answer as OptionAnswer).keys, ['A']);
    expect(question.solutionSteps, hasLength(1));
    expect(question.explanation, 'Newton is the SI unit of force.');
    expect(question.difficulty, 2);
  });

  test('questionFromRow returns null for corrupt rows', () async {
    final row = await repo.getQuestion('t_phy_mcq_1');
    final corrupt = row!.copyWith(stemJson: '{not json', answerJson: 'x');
    expect(questionFromRow(corrupt), isNull);
  });

  test(
    'selection is deterministic for a seed and skips corrupt rows',
    () async {
      final rows = await repo.listQuestions();
      final a = selectPracticeQuestions(rows, seed: 7);
      final b = selectPracticeQuestions(rows, seed: 7);
      expect(a.map((q) => q.id), b.map((q) => q.id));
      expect(a.length, 2);

      final corrupt = [
        ...rows,
        rows.first.copyWith(id: 'broken', stemJson: 'nope'),
      ];
      final selected = selectPracticeQuestions(corrupt, seed: 7, count: 10);
      expect(selected.any((q) => q.id == 'broken'), isFalse);
    },
  );

  test('selection clamps and handles an empty bank', () {
    expect(selectPracticeQuestions(const []), isEmpty);
  });

  test('tally counts attempts and rounds accuracy', () {
    const zero = PracticeTally(attempted: 0, correct: 0, partiallyCorrect: 0);
    expect(zero.accuracyPercent, 0);

    final one = zero.plus(
      const QuestionGrade(correct: true, partiallyCorrect: false, score: 1),
    );
    final two = one.plus(
      const QuestionGrade(correct: false, partiallyCorrect: true, score: 0.5),
    );
    final three = two.plus(
      const QuestionGrade(correct: false, partiallyCorrect: false, score: 0),
    );
    expect(three.attempted, 3);
    expect(three.correct, 1);
    expect(three.partiallyCorrect, 1);
    expect(three.wrong, 2);
    expect(three.accuracyPercent, 33);
  });
}
