import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:kasra_pe_konkur/models/card_model.dart';
import 'package:kasra_pe_konkur/services/database_helper.dart';
import 'package:kasra_pe_konkur/services/leitner_service.dart';
import 'package:kasra_pe_konkur/services/settings_service.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  const int baseNow = 1796800000000;
  const int msPerDay = 86400000;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      SettingsService.keyDailyNewLimit: 10,
      SettingsService.keyBox1OverflowLimit: 30,
      SettingsService.keyDailyReviewCount: 15,
    });
    await DatabaseHelper.close();
    final db = await DatabaseHelper.database;
    await db.delete('cards');
  });

  tearDown(() async {
    await DatabaseHelper.close();
  });

  test('CardModel serialization round-trip preserves all fields', () {
    const model = CardModel(
      id: 7,
      code: 'C007',
      bookName: 'زبان تخصصی',
      moduleNumber: '1',
      tag: 'لغات زبان',
      question: 'agility',
      answer: 'چابکی',
      box: 2,
      nextReviewAt: baseNow + msPerDay,
      createdAt: baseNow,
      correctStreak: 1,
      isMastered: 0,
    );
    final roundTrip = CardModel.fromMap(model.toMap());
    expect(roundTrip.id, 7);
    expect(roundTrip.code, 'C007');
    expect(roundTrip.question, 'agility');
    expect(roundTrip.answer, 'چابکی');
    expect(roundTrip.box, 2);
    expect(roundTrip.nextReviewAt, baseNow + msPerDay);
    expect(roundTrip.createdAt, baseNow);
    expect(roundTrip.correctStreak, 1);
    expect(roundTrip.isMastered, 0);
  });

  test('addNewCard enforces daily_new_limit and box1_overflow_limit', () async {
    await SettingsService.setDailyNewLimit(2);
    await SettingsService.setBox1OverflowLimit(2);

    await LeitnerService.addNewCard(question: 'q1', answer: 'a1', nowOverrideMs: baseNow);
    await LeitnerService.addNewCard(question: 'q2', answer: 'a2', nowOverrideMs: baseNow);
    expect(await LeitnerService.canAddNewCard(nowOverrideMs: baseNow), isFalse);

    expect(
      () => LeitnerService.addNewCard(question: 'q3', answer: 'a3', nowOverrideMs: baseNow),
      throwsStateError,
    );
  });

  test('getDueCards returns only cards with next_review_at <= now and is_mastered = 0 in order', () async {
    final db = await DatabaseHelper.database;
    await db.insert('cards', {
      'code': 'DUE_B2',
      'question': 'q_due_2',
      'answer': 'a_due_2',
      'box': 2,
      'next_review_at': baseNow - 1000,
      'created_at': baseNow - msPerDay * 2,
      'correct_streak': 1,
      'is_mastered': 0,
    });
    await db.insert('cards', {
      'code': 'DUE_B1',
      'question': 'q_due_1',
      'answer': 'a_due_1',
      'box': 1,
      'next_review_at': baseNow,
      'created_at': baseNow - msPerDay,
      'correct_streak': 0,
      'is_mastered': 0,
    });
    await db.insert('cards', {
      'code': 'FUTURE_B1',
      'question': 'q_future',
      'answer': 'a_future',
      'box': 1,
      'next_review_at': baseNow + msPerDay,
      'created_at': baseNow,
      'correct_streak': 0,
      'is_mastered': 0,
    });
    await db.insert('cards', {
      'code': 'MASTERED_B5',
      'question': 'q_mastered',
      'answer': 'a_mastered',
      'box': 5,
      'next_review_at': baseNow - 500,
      'created_at': baseNow - msPerDay * 20,
      'correct_streak': 5,
      'is_mastered': 1,
    });
    await db.insert('cards', {
      'code': 'BOX0_UNSEEN',
      'question': 'q_box0',
      'answer': 'a_box0',
      'box': 0,
      'next_review_at': baseNow,
      'created_at': baseNow,
      'correct_streak': 0,
      'is_mastered': 0,
    });

    final due = await LeitnerService.getDueCards(nowOverrideMs: baseNow);
    expect(due.length, 2);
    expect(due.first.code, 'DUE_B1');
    expect(due.last.code, 'DUE_B2');
  });

  test('processReview covers box 1->2, box 5 mastered, wrong from box 3->1, and wrong from box 5->1', () async {
    final c1 = await LeitnerService.addNewCard(question: 'w1', answer: 'm1', nowOverrideMs: baseNow);
    final res1 = await LeitnerService.processReview(cardId: c1.id!, isCorrect: true, nowOverrideMs: baseNow);
    expect(res1.updatedCard.box, 2);
    expect(res1.updatedCard.correctStreak, 1);
    expect(res1.updatedCard.isMastered, 0);
    expect(res1.updatedCard.nextReviewAt, baseNow + (2 * msPerDay));

    final db = await DatabaseHelper.database;
    await db.insert('cards', {
      'code': 'B5_CARD',
      'question': 'w5',
      'answer': 'm5',
      'box': 5,
      'next_review_at': baseNow,
      'created_at': baseNow - msPerDay * 30,
      'correct_streak': 4,
      'is_mastered': 0,
    });
    final b5Row = (await db.query('cards', where: 'code = ?', whereArgs: ['B5_CARD'])).first;
    final res5Ok = await LeitnerService.processReview(
      cardId: (b5Row['id'] as int),
      isCorrect: true,
      nowOverrideMs: baseNow,
    );
    expect(res5Ok.updatedCard.box, 5);
    expect(res5Ok.updatedCard.isMastered, 1);
    expect(res5Ok.updatedCard.correctStreak, 5);
    expect(res5Ok.updatedCard.nextReviewAt, baseNow + (16 * msPerDay));

    final res5Wrong = await LeitnerService.processReview(
      cardId: (b5Row['id'] as int),
      isCorrect: false,
      nowOverrideMs: baseNow,
    );
    expect(res5Wrong.updatedCard.box, 1);
    expect(res5Wrong.updatedCard.isMastered, 0);
    expect(res5Wrong.updatedCard.correctStreak, 0);
    expect(res5Wrong.updatedCard.nextReviewAt, baseNow + msPerDay);

    await db.insert('cards', {
      'code': 'B3_CARD',
      'question': 'w3',
      'answer': 'm3',
      'box': 3,
      'next_review_at': baseNow,
      'created_at': baseNow - msPerDay * 7,
      'correct_streak': 2,
      'is_mastered': 0,
    });
    final b3Row = (await db.query('cards', where: 'code = ?', whereArgs: ['B3_CARD'])).first;
    final res3Wrong = await LeitnerService.processReview(
      cardId: (b3Row['id'] as int),
      isCorrect: false,
      nowOverrideMs: baseNow,
    );
    expect(res3Wrong.updatedCard.box, 1);
    expect(res3Wrong.updatedCard.correctStreak, 0);
    expect(res3Wrong.updatedCard.isMastered, 0);
  });

  test('promoteBox0ToBox1 moves cards sequentially into box 1 and getStats computes counts accurately', () async {
    final db = await DatabaseHelper.database;
    for (int i = 1; i <= 5; i++) {
      await db.insert('cards', {
        'code': 'INIT_$i',
        'book_name': 'زبان تخصصی',
        'module_number': '1',
        'tag': 'لغات زبان',
        'question': 'word_$i',
        'answer': 'meaning_$i',
        'box': 0,
        'next_review_at': baseNow,
        'created_at': baseNow,
        'correct_streak': 0,
        'is_mastered': 0,
      });
    }

    final promoted = await LeitnerService.promoteBox0ToBox1(
      requestedCount: 3,
      englishOnly: true,
      nowOverrideMs: baseNow,
    );
    expect(promoted, 3);

    final stats = await LeitnerService.getStats(nowOverrideMs: baseNow);
    expect(stats.box0Count, 2);
    expect(stats.boxCounts[1], 3);
    expect(stats.dueTodayCount, 3);
    expect(stats.newTodayCount, 3);
    expect(stats.masteredCount, 0);
  });
}
