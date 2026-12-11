import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/content_models.dart';
import 'curriculum_data.dart';
import 'jalali_utils.dart';

class StudentActivitySummary {
  final int totalQuestionsInScope;
  final int totalFlashcardsInScope;
  final int totalNotesInScope;
  final int totalDescriptiveInScope;
  final int totalAnsweredTests;
  final int totalCorrectTests;
  final int totalMasteredCards;
  final int totalReadNotes;
  final int totalLearnedDescriptive;
  final double studyProgressPercent;
  final double leitnerProgressPercent;
  final double notesProgressPercent;
  final double descriptiveProgressPercent;
  final double accuracyPercent;
  final double overallCombinedPercent;

  const StudentActivitySummary({
    required this.totalQuestionsInScope,
    required this.totalFlashcardsInScope,
    required this.totalNotesInScope,
    this.totalDescriptiveInScope = 0,
    required this.totalAnsweredTests,
    required this.totalCorrectTests,
    required this.totalMasteredCards,
    required this.totalReadNotes,
    this.totalLearnedDescriptive = 0,
    required this.studyProgressPercent,
    required this.leitnerProgressPercent,
    required this.notesProgressPercent,
    this.descriptiveProgressPercent = 0.0,
    required this.accuracyPercent,
    this.overallCombinedPercent = 0.0,
  });
}

class ExamHistoryRecord {
  final String id;
  final String title;
  final String dateTimeStr;
  final int totalQuestions;
  final int correct;
  final int wrong;
  final int blank;
  final double konkurPercent;
  final bool isSimulator;

  const ExamHistoryRecord({
    required this.id,
    required this.title,
    required this.dateTimeStr,
    required this.totalQuestions,
    required this.correct,
    required this.wrong,
    required this.blank,
    required this.konkurPercent,
    required this.isSimulator,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'dateTimeStr': dateTimeStr,
        'totalQuestions': totalQuestions,
        'correct': correct,
        'wrong': wrong,
        'blank': blank,
        'konkurPercent': konkurPercent,
        'isSimulator': isSimulator,
      };

  factory ExamHistoryRecord.fromMap(Map<String, dynamic> m) => ExamHistoryRecord(
        id: m['id']?.toString() ?? '',
        title: m['title']?.toString() ?? 'آزمون',
        dateTimeStr: m['dateTimeStr']?.toString() ?? '',
        totalQuestions: (m['totalQuestions'] as num?)?.toInt() ?? 0,
        correct: (m['correct'] as num?)?.toInt() ?? 0,
        wrong: (m['wrong'] as num?)?.toInt() ?? 0,
        blank: (m['blank'] as num?)?.toInt() ?? 0,
        konkurPercent: (m['konkurPercent'] as num?)?.toDouble() ?? 0.0,
        isSimulator: m['isSimulator'] == true,
      );
}

class ModuleReportItem {
  final String courseTitle;
  final String grade;
  final String moduleLabel;
  final int totalQuestions;
  final int answeredQuestions;
  final int correctQuestions;
  final int wrongQuestions;
  final double konkurPercent;
  final double accuracyPercent;

  const ModuleReportItem({
    required this.courseTitle,
    required this.grade,
    required this.moduleLabel,
    required this.totalQuestions,
    required this.answeredQuestions,
    required this.correctQuestions,
    required this.wrongQuestions,
    required this.konkurPercent,
    required this.accuracyPercent,
  });

  String get statusLabel {
    if (answeredQuestions == 0) return 'شروع نشده';
    if (konkurPercent >= 75) return 'تسلط عالی';
    if (konkurPercent >= 50) return 'وضعیت خوب';
    if (konkurPercent >= 25) return 'نیاز به مرور';
    return 'نیاز به مطالعه مجدد';
  }
}

class ProgressService {
  static const String _examHistoryKey = 'kasra_exam_history_v10';
  static const String _heatmapKey = 'kasra_activity_heatmap_v11';

  static SharedPreferences? _cachedPrefs;
  static Map<String, int>? _heatmapCache;

  static Future<SharedPreferences> _getPrefs() async {
    return _cachedPrefs ??= await SharedPreferences.getInstance();
  }

  static String _todayDateKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static Future<Map<String, int>> _ensureHeatmapMap() async {
    if (_heatmapCache != null) return _heatmapCache!;
    final prefs = await _getPrefs();
    final Map<String, int> map = {};
    final raw = prefs.getString(_heatmapKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = json.decode(raw) as Map<String, dynamic>;
        decoded.forEach((k, v) => map[k] = (v as num).toInt());
      } catch (_) {}
    }
    _heatmapCache = map;
    return map;
  }

  /// ثبت فعالیت روزانه (سریع و بدون مسدود کردن رابط کاربری)
  static Future<void> recordDailyActivity({int weight = 1}) async {
    final map = await _ensureHeatmapMap();
    final key = _todayDateKey();
    map[key] = (map[key] ?? 0) + weight;
    final prefs = await _getPrefs();
    // ذخیره سبک بدون توقف رابط کاربری
    prefs.setString(_heatmapKey, json.encode(map));
  }

  /// محاسبه زنجیره مطالعه (تعداد روزهای متوالی فعالیت و بهترین رکورد)
  static Future<({int currentStreak, int bestStreak, bool activeToday})> computeStudyStreak() async {
    final map = await _ensureHeatmapMap();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    String keyOf(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    final bool activeToday = (map[keyOf(today)] ?? 0) > 0;
    int current = 0;
    DateTime cursor = activeToday ? today : today.subtract(const Duration(days: 1));
    while ((map[keyOf(cursor)] ?? 0) > 0) {
      current++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    int best = current;
    final activeDates = map.entries
        .where((e) => e.value > 0)
        .map((e) => DateTime.tryParse(e.key))
        .whereType<DateTime>()
        .toList()
      ..sort();

    int run = 0;
    DateTime? prev;
    for (final d in activeDates) {
      if (prev != null && d.difference(prev).inDays == 1) {
        run++;
      } else {
        run = 1;
      }
      if (run > best) best = run;
      prev = d;
    }

    return (currentStreak: current, bestStreak: best, activeToday: activeToday);
  }

  /// دریافت نقشه فعالیت ۸۴ روز اخیر (۱۲ هفته)
  static Future<List<({DateTime date, int count})>> loadHeatmap84Days() async {
    final map = await _ensureHeatmapMap();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final List<({DateTime date, int count})> days = [];
    for (int i = 83; i >= 0; i--) {
      final d = today.subtract(Duration(days: i));
      final k = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      days.add((date: d, count: map[k] ?? 0));
    }
    return days;
  }

  /// محاسبه درصد تسلط واقعی یک مجموعه محتوا (میانگین هم‌وزن ۴ بخش: تست صحیح، خانه ۵ لایتنر، خلاصه، تشریحی)
  static Future<double> computeSliceProgressPercent({
    required List<ExamQuestion> questions,
    required List<SmartFlashcard> flashcards,
    required List<GoldenNote> notes,
    List<DescriptiveQuestion> descriptive = const [],
  }) async {
    final prefs = await _getPrefs();
    double sumPct = 0.0;
    int activePillars = 0;

    if (questions.isNotEmpty) {
      int correct = 0;
      for (final q in questions) {
        final ans = prefs.getInt('quiz_ans_${q.code}');
        if (ans != null && ans == q.correctIndex) correct++;
      }
      sumPct += (correct / questions.length) * 100.0;
      activePillars++;
    }

    if (flashcards.isNotEmpty) {
      int box5 = 0;
      for (final c in flashcards) {
        if ((prefs.getInt('leitner_${c.code}') ?? 1) >= 5) box5++;
      }
      sumPct += (box5 / flashcards.length) * 100.0;
      activePillars++;
    }

    if (notes.isNotEmpty) {
      int read = 0;
      for (final n in notes) {
        if (prefs.getBool('note_read_${n.code}') == true) read++;
      }
      sumPct += (read / notes.length) * 100.0;
      activePillars++;
    }

    if (descriptive.isNotEmpty) {
      int learned = 0;
      for (final d in descriptive) {
        if (prefs.getBool('desc_done_${d.code}') == true) learned++;
      }
      sumPct += (learned / descriptive.length) * 100.0;
      activePillars++;
    }

    if (activePillars == 0) return 0.0;
    return (sumPct / activePillars).clamp(0.0, 100.0);
  }

  static Future<bool> isDarkMode() async {
    final prefs = await _getPrefs();
    return prefs.getBool('kasra_dark_mode') ?? true;
  }

  static Future<void> setDarkMode(bool isDark) async {
    final prefs = await _getPrefs();
    await prefs.setBool('kasra_dark_mode', isDark);
  }

  static Future<void> saveQuizAnswer(String questionCode, int chosenIndex, bool isCorrect) async {
    final prefs = await _getPrefs();
    prefs.setInt('quiz_ans_$questionCode', chosenIndex);
    prefs.setBool('quiz_ok_$questionCode', isCorrect);
    recordDailyActivity(weight: 1);
  }

  static Future<Map<String, int>> loadAllQuizAnswers(List<ExamQuestion> questions) async {
    final prefs = await _getPrefs();
    final Map<String, int> answers = {};
    for (final q in questions) {
      final saved = prefs.getInt('quiz_ans_${q.code}');
      if (saved != null) {
        answers[q.code] = saved;
      }
    }
    return answers;
  }

  static Future<void> resetAllTests() async {
    final prefs = await _getPrefs();
    final keys = prefs.getKeys().where((k) => k.startsWith('quiz_ans_') || k.startsWith('quiz_ok_')).toList();
    for (final k in keys) {
      await prefs.remove(k);
    }
  }

  static Future<void> resetAllLeitner() async {
    final prefs = await _getPrefs();
    final keys = prefs.getKeys().where((k) => k.startsWith('leitner_')).toList();
    for (final k in keys) {
      await prefs.remove(k);
    }
  }

  static Future<void> saveExamHistory({
    required String title,
    required int totalQuestions,
    required int correct,
    required int wrong,
    required int blank,
    required double konkurPercent,
    required bool isSimulator,
  }) async {
    final prefs = await _getPrefs();
    final existing = await loadExamHistory();
    final record = ExamHistoryRecord(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      dateTimeStr: CurriculumData.toFaDigits(JalaliUtils.formatNowJalaliWithTime()),
      totalQuestions: totalQuestions,
      correct: correct,
      wrong: wrong,
      blank: blank,
      konkurPercent: konkurPercent,
      isSimulator: isSimulator,
    );
    final updated = [record, ...existing];
    await prefs.setString(_examHistoryKey, json.encode(updated.map((e) => e.toMap()).toList()));
  }

  static Future<List<ExamHistoryRecord>> loadExamHistory() async {
    final prefs = await _getPrefs();
    final raw = prefs.getString(_examHistoryKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = json.decode(raw) as List<dynamic>;
      return list.map((e) => ExamHistoryRecord.fromMap(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> clearExamHistory() async {
    final prefs = await _getPrefs();
    await prefs.remove(_examHistoryKey);
  }

  static Future<void> toggleNoteRead(String noteCode, bool isRead) async {
    final prefs = await _getPrefs();
    prefs.setBool('note_read_$noteCode', isRead);
    if (isRead) recordDailyActivity(weight: 1);
  }

  static Future<Set<String>> loadReadNotes(List<GoldenNote> notes) async {
    final prefs = await _getPrefs();
    final Set<String> readSet = {};
    for (final n in notes) {
      if (prefs.getBool('note_read_${n.code}') == true) {
        readSet.add(n.code);
      }
    }
    return readSet;
  }

  static Future<String> getSelectedGrade() async {
    final prefs = await _getPrefs();
    return prefs.getString('student_selected_grade') ?? 'همه دروس';
  }

  static Future<void> setSelectedGrade(String grade) async {
    final prefs = await _getPrefs();
    await prefs.setString('student_selected_grade', grade);
  }

  static bool _matchesProgressScope(String bookName, String scopeType, String scopeValue) {
    if (scopeType == 'all') return true;
    if (scopeType == 'grade') {
      final gradeCourses = CurriculumData.courses.where((c) => c.grade == scopeValue);
      return gradeCourses.any((c) => CurriculumData.matchesCourse(bookName, c));
    }
    if (scopeType == 'course') {
      final matches = CurriculumData.courses.where((c) => c.id == scopeValue);
      if (matches.isEmpty) return false;
      return CurriculumData.matchesCourse(bookName, matches.first);
    }
    return true;
  }

  /// محاسبه تک‌گذری آمار کلی + درصد تسلط واقعی (میانگین مساوی ۴ بخش: تست صحیح، خانه ۵ لایتنر، خلاصه، تشریحی)
  static Future<StudentActivitySummary> computeSummary(
    List<ExamQuestion> questions,
    List<SmartFlashcard> flashcards,
    List<GoldenNote> notes, {
    List<DescriptiveQuestion> descriptive = const [],
    String scopeType = 'all',
    String scopeValue = '',
  }) async {
    final prefs = await _getPrefs();

    final scopedQ = scopeType == 'all'
        ? questions
        : questions.where((q) => _matchesProgressScope(q.bookName, scopeType, scopeValue)).toList();
    final scopedC = scopeType == 'all'
        ? flashcards
        : flashcards.where((c) => _matchesProgressScope(c.bookName, scopeType, scopeValue)).toList();
    final scopedN = scopeType == 'all'
        ? notes
        : notes.where((n) => _matchesProgressScope(n.bookName, scopeType, scopeValue)).toList();
    final scopedD = scopeType == 'all'
        ? descriptive
        : descriptive.where((d) => _matchesProgressScope(d.bookName, scopeType, scopeValue)).toList();

    int answered = 0;
    int correct = 0;
    for (final q in scopedQ) {
      final ans = prefs.getInt('quiz_ans_${q.code}');
      if (ans != null) {
        answered++;
        if (ans == q.correctIndex) correct++;
      }
    }

    int box5Cards = 0;
    for (final c in scopedC) {
      if ((prefs.getInt('leitner_${c.code}') ?? 1) >= 5) box5Cards++;
    }

    int readNotes = 0;
    for (final n in scopedN) {
      if (prefs.getBool('note_read_${n.code}') == true) readNotes++;
    }

    int learnedDesc = 0;
    for (final d in scopedD) {
      if (prefs.getBool('desc_done_${d.code}') == true) learnedDesc++;
    }

    final studyPct = scopedQ.isEmpty ? 0.0 : (correct / scopedQ.length) * 100.0;
    final leitnerPct = scopedC.isEmpty ? 0.0 : (box5Cards / scopedC.length) * 100.0;
    final notesPct = scopedN.isEmpty ? 0.0 : (readNotes / scopedN.length) * 100.0;
    final descPct = scopedD.isEmpty ? 0.0 : (learnedDesc / scopedD.length) * 100.0;
    final accPct = answered == 0 ? 0.0 : (correct / answered) * 100.0;

    double sumPct = 0.0;
    int activePillars = 0;
    if (scopedQ.isNotEmpty) {
      sumPct += studyPct;
      activePillars++;
    }
    if (scopedC.isNotEmpty) {
      sumPct += leitnerPct;
      activePillars++;
    }
    if (scopedN.isNotEmpty) {
      sumPct += notesPct;
      activePillars++;
    }
    if (scopedD.isNotEmpty) {
      sumPct += descPct;
      activePillars++;
    }

    final combinedPct = activePillars == 0 ? 0.0 : (sumPct / activePillars).clamp(0.0, 100.0);

    return StudentActivitySummary(
      totalQuestionsInScope: scopedQ.length,
      totalFlashcardsInScope: scopedC.length,
      totalNotesInScope: scopedN.length,
      totalDescriptiveInScope: scopedD.length,
      totalAnsweredTests: answered,
      totalCorrectTests: correct,
      totalMasteredCards: box5Cards,
      totalReadNotes: readNotes,
      totalLearnedDescriptive: learnedDesc,
      studyProgressPercent: studyPct.clamp(0.0, 100.0),
      leitnerProgressPercent: leitnerPct.clamp(0.0, 100.0),
      notesProgressPercent: notesPct.clamp(0.0, 100.0),
      descriptiveProgressPercent: descPct.clamp(0.0, 100.0),
      accuracyPercent: accPct.clamp(0.0, 100.0),
      overallCombinedPercent: combinedPct,
    );
  }

  static Future<List<ModuleReportItem>> buildModuleReports(List<ExamQuestion> questions) async {
    final prefs = await _getPrefs();
    final List<ModuleReportItem> items = [];

    for (final course in CurriculumData.courses) {
      if (course.isCounseling) continue;
      final cQuestions = questions.where((q) => CurriculumData.matchesCourse(q.bookName, course)).toList();
      if (cQuestions.isEmpty) continue;

      if (course.isPastKonkur) {
        int answered = 0, correct = 0, wrong = 0;
        for (final q in cQuestions) {
          final ans = prefs.getInt('quiz_ans_${q.code}');
          if (ans != null) {
            answered++;
            if (ans == q.correctIndex) {
              correct++;
            } else {
              wrong++;
            }
          }
        }
        final konkur = ((correct * 3) - wrong) / (cQuestions.length * 3) * 100.0;
        final acc = answered == 0 ? 0.0 : (correct / answered) * 100.0;
        items.add(ModuleReportItem(
          courseTitle: course.title,
          grade: course.grade,
          moduleLabel: 'مجموعه شبیه‌ساز و کنکورها',
          totalQuestions: cQuestions.length,
          answeredQuestions: answered,
          correctQuestions: correct,
          wrongQuestions: wrong,
          konkurPercent: konkur,
          accuracyPercent: acc,
        ));
        continue;
      }

      for (final spec in course.modules) {
        final mQuestions = cQuestions.where((q) => CurriculumData.matchesModuleSpec(q.bookName, q.moduleNumber, spec)).toList();
        if (mQuestions.isEmpty) continue;

        int answered = 0, correct = 0, wrong = 0;
        for (final q in mQuestions) {
          final ans = prefs.getInt('quiz_ans_${q.code}');
          if (ans != null) {
            answered++;
            if (ans == q.correctIndex) {
              correct++;
            } else {
              wrong++;
            }
          }
        }

        final konkur = ((correct * 3) - wrong) / (mQuestions.length * 3) * 100.0;
        final acc = answered == 0 ? 0.0 : (correct / answered) * 100.0;

        items.add(ModuleReportItem(
          courseTitle: course.title,
          grade: course.grade,
          moduleLabel: spec.label,
          totalQuestions: mQuestions.length,
          answeredQuestions: answered,
          correctQuestions: correct,
          wrongQuestions: wrong,
          konkurPercent: konkur,
          accuracyPercent: acc,
        ));
      }
    }
    return items;
  }
}
