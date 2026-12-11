import 'package:sqflite/sqflite.dart';
import '../models/card_model.dart';
import 'database_helper.dart';
import 'settings_service.dart';

class ReviewOutcome {
  final CardModel updatedCard;
  final bool isCorrect;
  final String message;

  const ReviewOutcome({
    required this.updatedCard,
    required this.isCorrect,
    required this.message,
  });
}

class LeitnerStats {
  final int box0Count;
  final Map<int, int> boxCounts; // 1..5
  final int dueTodayCount;
  final int newTodayCount;
  final int masteredCount;
  final double correctRatePercent;

  const LeitnerStats({
    required this.box0Count,
    required this.boxCounts,
    required this.dueTodayCount,
    required this.newTodayCount,
    required this.masteredCount,
    required this.correctRatePercent,
  });
}

class LeitnerService {
  static const int _msPerDay = 86400000;

  static int startOfTodayMs(int nowMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(nowMs);
    return DateTime(dt.year, dt.month, dt.day).millisecondsSinceEpoch;
  }

  /// تولید کد یکتا و پایدار برای هر فلش‌کارت با ترکیب درس و پودمان (جلوگیری قطعی از تداخل دروس در SQLite)
  static String resolveCardCode(dynamic item) {
    final book = item.bookName?.toString().trim() ?? '';
    final mod = item.moduleNumber?.toString().trim() ?? '';
    final rawCode = item.code?.toString().trim() ?? '';
    final q = item.front?.toString().trim() ?? '';
    final baseId = rawCode.isNotEmpty ? rawCode : 'Q_${q.hashCode.abs()}';
    if (book.isEmpty && mod.isEmpty) return baseId;
    return '${book}__${mod}__$baseId';
  }

  /// Sync flashcards from KASRA PLUS packages into SQLite starting in Box 0 (unintroduced).
  static Future<void> syncFlashcardsToBox0(
    List<dynamic> rawFlashcards, {
    int? nowOverrideMs,
  }) async {
    if (rawFlashcards.isEmpty) return;
    final db = await DatabaseHelper.database;
    final now = nowOverrideMs ?? DateTime.now().millisecondsSinceEpoch;

    await db.transaction((txn) async {
      for (int i = 0; i < rawFlashcards.length; i++) {
        final item = rawFlashcards[i];
        final code = resolveCardCode(item);
        final question = item.front?.toString().trim() ?? '';
        final answer = item.back?.toString().trim() ?? '';
        if (question.isEmpty || answer.isEmpty) continue;

        final existing = await txn.query(
          'cards',
          columns: ['id'],
          where: 'code = ?',
          whereArgs: [code],
          limit: 1,
        );

        if (existing.isEmpty) {
          await txn.insert(
            'cards',
            {
              'code': code,
              'book_name': item.bookName?.toString().trim() ?? '',
              'module_number': item.moduleNumber?.toString().trim() ?? '',
              'tag': item.tag?.toString().trim() ?? '',
              'question': question,
              'answer': answer,
              'example_en': item.exampleEn?.toString().trim() ?? '',
              'example_fa': item.exampleFa?.toString().trim() ?? '',
              'box': 0,
              'next_review_at': now,
              'created_at': now,
              'correct_streak': 0,
              'is_mastered': 0,
            },
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      }
    });
  }

  static Future<bool> canAddNewCard({int? nowOverrideMs}) async {
    final db = await DatabaseHelper.database;
    final now = nowOverrideMs ?? DateTime.now().millisecondsSinceEpoch;
    final todayStart = startOfTodayMs(now);
    final dailyLimit = await SettingsService.getDailyNewLimit();
    final box1Overflow = await SettingsService.getBox1OverflowLimit();

    final todayRes = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM cards WHERE box >= 1 AND created_at >= ?',
      [todayStart],
    );
    final todayNewCount = (todayRes.first['cnt'] as num?)?.toInt() ?? 0;

    final box1Res = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM cards WHERE box = 1 AND is_mastered = 0',
    );
    final box1Count = (box1Res.first['cnt'] as num?)?.toInt() ?? 0;

    if (todayNewCount >= dailyLimit) return false;
    if (box1Count >= box1Overflow) return false;
    return true;
  }

  static Future<CardModel> addNewCard({
    required String question,
    required String answer,
    String bookName = 'شخصی',
    String moduleNumber = '0',
    String tag = 'کارت جدید',
    int? nowOverrideMs,
  }) async {
    final allowed = await canAddNewCard(nowOverrideMs: nowOverrideMs);
    if (!allowed) {
      throw StateError('Daily limit or Box 1 capacity reached.');
    }
    final db = await DatabaseHelper.database;
    final now = nowOverrideMs ?? DateTime.now().millisecondsSinceEpoch;
    final code = 'USR_${now}_${question.hashCode.abs()}';

    final insertedId = await db.transaction((txn) async {
      return txn.insert('cards', {
        'code': code,
        'book_name': bookName,
        'module_number': moduleNumber,
        'tag': tag,
        'question': question.trim(),
        'answer': answer.trim(),
        'example_en': '',
        'example_fa': '',
        'box': 1,
        'next_review_at': now,
        'created_at': now,
        'correct_streak': 0,
        'is_mastered': 0,
      });
    });

    return CardModel(
      id: insertedId,
      code: code,
      bookName: bookName,
      moduleNumber: moduleNumber,
      tag: tag,
      question: question.trim(),
      answer: answer.trim(),
      box: 1,
      nextReviewAt: now,
      createdAt: now,
      correctStreak: 0,
      isMastered: 0,
    );
  }

  /// Move cards from Box 0 into Box 1 sequentially up to the chosen daily review count (and limits).
  static Future<int> promoteBox0ToBox1({
    required int requestedCount,
    bool englishOnly = false,
    String bookFilter = 'همه دروس',
    String moduleFilter = 'همه پودمان‌ها',
    Set<String>? allowedCodes,
    int? nowOverrideMs,
  }) async {
    if (requestedCount <= 0) return 0;
    if (allowedCodes != null && allowedCodes.isEmpty) return 0;
    final db = await DatabaseHelper.database;
    final now = nowOverrideMs ?? DateTime.now().millisecondsSinceEpoch;
    final todayStart = startOfTodayMs(now);
    final dailyLimit = await SettingsService.getDailyNewLimit();
    final box1Overflow = await SettingsService.getBox1OverflowLimit();

    return db.transaction((txn) async {
      final todayRes = await txn.rawQuery(
        'SELECT COUNT(*) AS cnt FROM cards WHERE box >= 1 AND created_at >= ?',
        [todayStart],
      );
      final todayNewCount = (todayRes.first['cnt'] as num?)?.toInt() ?? 0;

      final box1Res = await txn.rawQuery(
        'SELECT COUNT(*) AS cnt FROM cards WHERE box = 1 AND is_mastered = 0',
      );
      final box1Count = (box1Res.first['cnt'] as num?)?.toInt() ?? 0;

      final remainingDaily = (dailyLimit - todayNewCount).clamp(0, requestedCount);
      final remainingBox1 = (box1Overflow - box1Count).clamp(0, requestedCount);
      final allowedToPromote = remainingDaily < remainingBox1 ? remainingDaily : remainingBox1;
      if (allowedToPromote <= 0) return 0;

      final candidates = await txn.query(
        'cards',
        where: 'box = 0 AND is_mastered = 0',
        orderBy: 'id ASC',
      );

      final matchingIds = <int>[];
      for (final row in candidates) {
        final model = CardModel.fromMap(row);
        if (allowedCodes != null && !allowedCodes.contains(model.code)) continue;
        final isEn = model.bookName.contains('انگلیسی') ||
            model.bookName.contains('زبان') ||
            model.tag.contains('لغت') ||
            model.tag.contains('انگلیسی');
        if (englishOnly && !isEn) continue;
        if (!englishOnly && bookFilter != 'همه دروس' && model.bookName != bookFilter) continue;
        if (moduleFilter != 'همه پودمان‌ها' && model.moduleNumber != moduleFilter) continue;
        if (model.id != null) {
          matchingIds.add(model.id!);
          if (matchingIds.length >= allowedToPromote) break;
        }
      }

      for (final cardId in matchingIds) {
        await txn.update(
          'cards',
          {
            'box': 1,
            'next_review_at': now,
            'created_at': now,
            'correct_streak': 0,
            'is_mastered': 0,
          },
          where: 'id = ?',
          whereArgs: [cardId],
        );
      }
      return matchingIds.length;
    });
  }

  static Future<List<CardModel>> getDueCards({
    int? nowOverrideMs,
    bool englishOnly = false,
    String bookFilter = 'همه دروس',
    String moduleFilter = 'همه پودمان‌ها',
    Set<String>? allowedCodes,
  }) async {
    if (allowedCodes != null && allowedCodes.isEmpty) return const [];
    final db = await DatabaseHelper.database;
    final now = nowOverrideMs ?? DateTime.now().millisecondsSinceEpoch;

    final rows = await db.query(
      'cards',
      where: 'box >= 1 AND next_review_at <= ? AND is_mastered = 0',
      whereArgs: [now],
      orderBy: 'box ASC, next_review_at ASC, id ASC',
    );

    final result = <CardModel>[];
    for (final r in rows) {
      final model = CardModel.fromMap(r);
      if (allowedCodes != null && !allowedCodes.contains(model.code)) continue;
      final isEn = model.bookName.contains('انگلیسی') ||
          model.bookName.contains('زبان') ||
          model.tag.contains('لغت') ||
          model.tag.contains('انگلیسی');
      if (englishOnly && !isEn) continue;
      if (!englishOnly && bookFilter != 'همه دروس' && model.bookName != bookFilter) continue;
      if (moduleFilter != 'همه پودمان‌ها' && model.moduleNumber != moduleFilter) continue;
      result.add(model);
    }
    return result;
  }

  static Future<ReviewOutcome> processReview({
    required int cardId,
    required bool isCorrect,
    int? nowOverrideMs,
  }) async {
    final db = await DatabaseHelper.database;
    final now = nowOverrideMs ?? DateTime.now().millisecondsSinceEpoch;
    final intervals = SettingsService.intervals;

    return db.transaction((txn) async {
      final rows = await txn.query('cards', where: 'id = ?', whereArgs: [cardId], limit: 1);
      if (rows.isEmpty) {
        throw StateError('Card with id $cardId not found.');
      }

      final current = CardModel.fromMap(rows.first);
      int nextBox;
      int nextStreak;
      int nextMastered;

      if (isCorrect) {
        nextStreak = current.correctStreak + 1;
        if (current.box < 5) {
          nextBox = current.box + 1;
          nextMastered = 0;
        } else {
          nextBox = 5;
          nextMastered = 1;
        }
      } else {
        nextBox = 1;
        nextStreak = 0;
        nextMastered = 0;
      }

      final intervalDays = intervals[(nextBox - 1).clamp(0, intervals.length - 1)];
      final rawNextReview = now + (intervalDays * _msPerDay);
      final safeNextReview = rawNextReview < now ? now : rawNextReview;

      await txn.update(
        'cards',
        {
          'box': nextBox,
          'next_review_at': safeNextReview,
          'correct_streak': nextStreak,
          'is_mastered': nextMastered,
        },
        where: 'id = ?',
        whereArgs: [cardId],
      );

      final updated = current.copyWith(
        box: nextBox,
        nextReviewAt: safeNextReview,
        correctStreak: nextStreak,
        isMastered: nextMastered,
      );

      final msg = isCorrect
          ? (nextMastered == 1
              ? 'کارت به سطح تسلط رسید (خانه ۵ — مرور در $intervalDays روز)'
              : 'منتقل شد به خانه $nextBox — مرور بعدی در $intervalDays روز')
          : 'پاسخ نادرست — بازگشت به خانه ۱ (مرور بعدی در $intervalDays روز)';

      return ReviewOutcome(updatedCard: updated, isCorrect: isCorrect, message: msg);
    });
  }

  static Future<LeitnerStats> getStats({
    int? nowOverrideMs,
    Set<String>? allowedCodes,
  }) async {
    if (allowedCodes != null && allowedCodes.isEmpty) {
      return const LeitnerStats(
        box0Count: 0,
        boxCounts: {1: 0, 2: 0, 3: 0, 4: 0, 5: 0},
        dueTodayCount: 0,
        newTodayCount: 0,
        masteredCount: 0,
        correctRatePercent: 0,
      );
    }

    final db = await DatabaseHelper.database;
    final now = nowOverrideMs ?? DateTime.now().millisecondsSinceEpoch;
    final todayStart = startOfTodayMs(now);

    final rows = await db.query('cards');
    int box0Count = 0;
    final Map<int, int> bCounts = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0};
    int dueTodayCount = 0;
    int newTodayCount = 0;
    int masteredCount = 0;
    int sumStreak = 0;
    int activeCards = 0;

    for (final row in rows) {
      final code = row['code']?.toString() ?? '';
      if (allowedCodes != null && !allowedCodes.contains(code)) continue;

      final box = (row['box'] as num?)?.toInt() ?? 0;
      final nextReviewAt = (row['next_review_at'] as num?)?.toInt() ?? 0;
      final createdAt = (row['created_at'] as num?)?.toInt() ?? 0;
      final streak = (row['correct_streak'] as num?)?.toInt() ?? 0;
      final mastered = (row['is_mastered'] as num?)?.toInt() ?? 0;

      if (box == 0) {
        box0Count++;
      } else if (box >= 1 && box <= 5) {
        bCounts[box] = (bCounts[box] ?? 0) + 1;
        activeCards++;
        sumStreak += streak;
        if (nextReviewAt <= now && mastered == 0) {
          dueTodayCount++;
        }
        if (createdAt >= todayStart) {
          newTodayCount++;
        }
      }
      if (mastered == 1) {
        masteredCount++;
      }
    }

    final rate = activeCards == 0 ? 0.0 : ((sumStreak / activeCards) * 100.0).clamp(0.0, 100.0);

    return LeitnerStats(
      box0Count: box0Count,
      boxCounts: bCounts,
      dueTodayCount: dueTodayCount,
      newTodayCount: newTodayCount,
      masteredCount: masteredCount,
      correctRatePercent: rate,
    );
  }

  static Future<void> resetAllToBox0({
    int? nowOverrideMs,
    Set<String>? allowedCodes,
  }) async {
    if (allowedCodes != null && allowedCodes.isEmpty) return;
    final db = await DatabaseHelper.database;
    final now = nowOverrideMs ?? DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      if (allowedCodes == null) {
        await txn.update(
          'cards',
          {
            'box': 0,
            'next_review_at': now,
            'correct_streak': 0,
            'is_mastered': 0,
          },
        );
      } else {
        for (final code in allowedCodes) {
          await txn.update(
            'cards',
            {
              'box': 0,
              'next_review_at': now,
              'correct_streak': 0,
              'is_mastered': 0,
            },
            where: 'code = ?',
            whereArgs: [code],
          );
        }
      }
    });
  }
}
