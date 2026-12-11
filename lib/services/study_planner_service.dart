import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/curriculum_data.dart';
import '../core/jalali_utils.dart';
import '../core/progress_service.dart';
import '../models/content_models.dart';

class EbbinghausNoteItem {
  final String noteCode;
  final String bookName;
  final String moduleNumber;
  final String title;
  final int firstReadAtMs;
  final int stageIndex; // 0: 24h, 1: 7d, 2: 30d, 3: 120d, 4: mastered
  final int nextReviewAtMs;

  const EbbinghausNoteItem({
    required this.noteCode,
    required this.bookName,
    required this.moduleNumber,
    required this.title,
    required this.firstReadAtMs,
    required this.stageIndex,
    required this.nextReviewAtMs,
  });

  bool isDue(int nowMs) => stageIndex < 4 && nextReviewAtMs <= nowMs;

  String get stageLabel {
    switch (stageIndex) {
      case 0:
        return 'مرور اول (۲۴ ساعت بعد)';
      case 1:
        return 'مرور دوم (۷ روز بعد)';
      case 2:
        return 'مرور سوم (۱ ماه بعد)';
      case 3:
        return 'مرور چهارم (۴ ماه بعد)';
      default:
        return 'تثبیت‌شده در حافظه بلندمدت';
    }
  }

  Map<String, dynamic> toMap() => {
        'noteCode': noteCode,
        'bookName': bookName,
        'moduleNumber': moduleNumber,
        'title': title,
        'firstReadAtMs': firstReadAtMs,
        'stageIndex': stageIndex,
        'nextReviewAtMs': nextReviewAtMs,
      };

  factory EbbinghausNoteItem.fromMap(Map<String, dynamic> m) => EbbinghausNoteItem(
        noteCode: m['noteCode']?.toString() ?? '',
        bookName: m['bookName']?.toString() ?? '',
        moduleNumber: m['moduleNumber']?.toString() ?? '',
        title: m['title']?.toString() ?? '',
        firstReadAtMs: (m['firstReadAtMs'] as num?)?.toInt() ?? 0,
        stageIndex: (m['stageIndex'] as num?)?.toInt() ?? 0,
        nextReviewAtMs: (m['nextReviewAtMs'] as num?)?.toInt() ?? 0,
      );
}

class WeeklyPlanTask {
  final String id;
  final String weekStartKey; // کلید شنبه آن هفته به صورت YYYY-MM-DD میلادی (مثلاً 2026-12-05)
  final int dayIndex; // 0=شنبه .. 6=جمعه
  final String courseId;
  final String courseTitle;
  final String moduleKey;
  final String moduleLabel;
  final String taskType; // 'study' | 'test' | 'leitner'
  final int plannedMinutes;
  final int actualMinutes;
  final int targetCount;
  final bool isCompleted;
  final bool autoCompleted;

  const WeeklyPlanTask({
    required this.id,
    required this.weekStartKey,
    required this.dayIndex,
    required this.courseId,
    required this.courseTitle,
    required this.moduleKey,
    required this.moduleLabel,
    required this.taskType,
    required this.plannedMinutes,
    this.actualMinutes = 0,
    required this.targetCount,
    this.isCompleted = false,
    this.autoCompleted = false,
  });

  String get taskTypeLabel {
    switch (taskType) {
      case 'test':
        return 'تست‌زنی';
      case 'leitner':
        return 'مرور لایتنر';
      default:
        return 'مطالعه درسنامه';
    }
  }

  WeeklyPlanTask copyWith({
    String? id,
    String? weekStartKey,
    int? dayIndex,
    int? actualMinutes,
    bool? isCompleted,
    bool? autoCompleted,
  }) {
    return WeeklyPlanTask(
      id: id ?? this.id,
      weekStartKey: weekStartKey ?? this.weekStartKey,
      dayIndex: dayIndex ?? this.dayIndex,
      courseId: courseId,
      courseTitle: courseTitle,
      moduleKey: moduleKey,
      moduleLabel: moduleLabel,
      taskType: taskType,
      plannedMinutes: plannedMinutes,
      actualMinutes: actualMinutes ?? this.actualMinutes,
      targetCount: targetCount,
      isCompleted: isCompleted ?? this.isCompleted,
      autoCompleted: autoCompleted ?? this.autoCompleted,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'weekStartKey': weekStartKey,
        'dayIndex': dayIndex,
        'courseId': courseId,
        'courseTitle': courseTitle,
        'moduleKey': moduleKey,
        'moduleLabel': moduleLabel,
        'taskType': taskType,
        'plannedMinutes': plannedMinutes,
        'actualMinutes': actualMinutes,
        'targetCount': targetCount,
        'isCompleted': isCompleted,
        'autoCompleted': autoCompleted,
      };

  factory WeeklyPlanTask.fromMap(Map<String, dynamic> m) {
    final fallbackWeekKey = StudyPlannerService.weekStartKeyForOffset(0);
    return WeeklyPlanTask(
      id: m['id']?.toString() ?? '',
      weekStartKey: (m['weekStartKey']?.toString().trim().isNotEmpty == true)
          ? m['weekStartKey'].toString().trim()
          : fallbackWeekKey,
      dayIndex: (m['dayIndex'] as num?)?.toInt() ?? 0,
      courseId: m['courseId']?.toString() ?? '',
      courseTitle: m['courseTitle']?.toString() ?? '',
      moduleKey: m['moduleKey']?.toString() ?? '1',
      moduleLabel: m['moduleLabel']?.toString() ?? 'پودمان ۱',
      taskType: m['taskType']?.toString() ?? 'study',
      plannedMinutes: (m['plannedMinutes'] as num?)?.toInt() ?? 45,
      actualMinutes: (m['actualMinutes'] as num?)?.toInt() ?? 0,
      targetCount: (m['targetCount'] as num?)?.toInt() ?? 10,
      isCompleted: m['isCompleted'] == true,
      autoCompleted: m['autoCompleted'] == true,
    );
  }
}

class WeekSummaryReport {
  final String weekStartKey;
  final String jalaliRangeLabel;
  final int totalTasks;
  final int completedTasks;
  final int plannedMinutes;
  final int actualMinutes;
  final double progressPercent;

  const WeekSummaryReport({
    required this.weekStartKey,
    required this.jalaliRangeLabel,
    required this.totalTasks,
    required this.completedTasks,
    required this.plannedMinutes,
    required this.actualMinutes,
    required this.progressPercent,
  });
}

class StudyPlannerService {
  static const String _ebbinghausKey = 'kasra_ebbinghaus_notes_v16';
  static const String _weeklyPlanKey = 'kasra_weekly_plan_tasks_v16';
  static const String _difficultNotesKey = 'kasra_difficult_notes_v16';
  static const String _difficultCardsKey = 'kasra_difficult_cards_v16';

  static const List<int> ebbinghausIntervalsDays = [1, 7, 30, 120];
  static const int _msPerDay = 86400000;

  static const List<String> persianWeekDays = [
    'شنبه',
    'یکشنبه',
    'دوشنبه',
    'سه‌شنبه',
    'چهارشنبه',
    'پنج‌شنبه',
    'جمعه',
  ];

  static int todayPersianDayIndex() {
    final wd = DateTime.now().weekday;
    return (wd + 1) % 7; // Sat->0 .. Fri->6
  }

  /// محاسبه تاریخ شنبه هفته جاری (یا هفته‌های قبل/بعد با weekOffset)
  static DateTime saturdayOfWeekOffset(int weekOffset) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final sat = today.subtract(Duration(days: todayPersianDayIndex()));
    return sat.add(Duration(days: weekOffset * 7));
  }

  static String formatIsoDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime parseIsoDate(String key) {
    final p = key.split('-');
    if (p.length == 3) {
      final y = int.tryParse(p[0]);
      final m = int.tryParse(p[1]);
      final d = int.tryParse(p[2]);
      if (y != null && m != null && d != null) return DateTime(y, m, d);
    }
    return saturdayOfWeekOffset(0);
  }

  static String weekStartKeyForOffset(int weekOffset) => formatIsoDate(saturdayOfWeekOffset(weekOffset));

  /// بازه تاریخ شمسی هر هفته (مثلاً ۱۴۰۵/۰۹/۱۵ تا ۱۴۰۵/۰۹/۲۱)
  static String jalaliRangeForWeekKey(String weekStartKey) {
    final sat = parseIsoDate(weekStartKey);
    final fri = sat.add(const Duration(days: 6));
    final sStr = CurriculumData.toFaDigits(JalaliUtils.gregorianToJalali(sat));
    final fStr = CurriculumData.toFaDigits(JalaliUtils.gregorianToJalali(fri));
    return '$sStr تا $fStr';
  }

  /// تاریخ شمسی دقیق هر روز از هفته انتخاب‌شده
  static String jalaliDateForDayInWeek(String weekStartKey, int dayIndex) {
    final sat = parseIsoDate(weekStartKey);
    final target = sat.add(Duration(days: dayIndex.clamp(0, 6)));
    final full = JalaliUtils.gregorianToJalali(target); // YYYY/MM/DD
    final parts = full.split('/');
    if (parts.length == 3) {
      return CurriculumData.toFaDigits('${parts[1]}/${parts[2]}');
    }
    return CurriculumData.toFaDigits(full);
  }

  // ==================== A. EBBINGHAUS REVIEW TABLE ====================
  static Future<Map<String, EbbinghausNoteItem>> loadEbbinghausMap() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_ebbinghausKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = json.decode(raw) as Map<String, dynamic>;
      final Map<String, EbbinghausNoteItem> out = {};
      decoded.forEach((k, v) {
        out[k] = EbbinghausNoteItem.fromMap(Map<String, dynamic>.from(v as Map));
      });
      return out;
    } catch (_) {
      return {};
    }
  }

  static Future<void> _saveEbbinghausMap(Map<String, EbbinghausNoteItem> map) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = map.map((k, v) => MapEntry(k, v.toMap()));
    await prefs.setString(_ebbinghausKey, json.encode(encoded));
  }

  static Future<void> enrollOrRemoveNoteInReviewTable(GoldenNote note, bool isRead) async {
    final map = await loadEbbinghausMap();
    if (!isRead) {
      map.remove(note.code);
      await _saveEbbinghausMap(map);
      return;
    }
    if (!map.containsKey(note.code)) {
      final now = DateTime.now().millisecondsSinceEpoch;
      map[note.code] = EbbinghausNoteItem(
        noteCode: note.code,
        bookName: note.bookName,
        moduleNumber: note.moduleNumber,
        title: note.title,
        firstReadAtMs: now,
        stageIndex: 0,
        nextReviewAtMs: now + (ebbinghausIntervalsDays[0] * _msPerDay),
      );
      await _saveEbbinghausMap(map);
    }
  }

  static Future<void> completeEbbinghausReviewStep(String noteCode) async {
    final map = await loadEbbinghausMap();
    final item = map[noteCode];
    if (item == null) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final nextStage = (item.stageIndex + 1).clamp(0, 4);
    final nextDays = nextStage < ebbinghausIntervalsDays.length
        ? ebbinghausIntervalsDays[nextStage]
        : 120;
    map[noteCode] = EbbinghausNoteItem(
      noteCode: item.noteCode,
      bookName: item.bookName,
      moduleNumber: item.moduleNumber,
      title: item.title,
      firstReadAtMs: item.firstReadAtMs,
      stageIndex: nextStage,
      nextReviewAtMs: now + (nextDays * _msPerDay),
    );
    await _saveEbbinghausMap(map);
    await ProgressService.recordDailyActivity(weight: 1);
  }

  static String formatJalaliFromMs(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    return CurriculumData.toFaDigits(JalaliUtils.gregorianToJalali(dt));
  }

  // ==================== B. MULTI-WEEK PLANNER WITH AUTO-CHECK & REPORTS ====================
  static Future<List<WeeklyPlanTask>> loadWeeklyTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_weeklyPlanKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = json.decode(raw) as List<dynamic>;
      return list.map((e) => WeeklyPlanTask.fromMap(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveWeeklyTasks(List<WeeklyPlanTask> tasks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_weeklyPlanKey, json.encode(tasks.map((e) => e.toMap()).toList()));
  }

  static Future<void> addWeeklyTask(WeeklyPlanTask task) async {
    final tasks = await loadWeeklyTasks();
    tasks.add(task);
    await saveWeeklyTasks(tasks);
  }

  /// کپی کردن برنامه یک هفته به هفته هدف (برای برنامه‌ریزی سریع هفته‌های آینده)
  static Future<int> cloneWeekPlan({
    required String sourceWeekKey,
    required String targetWeekKey,
  }) async {
    final tasks = await loadWeeklyTasks();
    final sourceTasks = tasks.where((t) => t.weekStartKey == sourceWeekKey).toList();
    if (sourceTasks.isEmpty) return 0;

    int baseId = DateTime.now().millisecondsSinceEpoch;
    for (int i = 0; i < sourceTasks.length; i++) {
      final st = sourceTasks[i];
      tasks.add(st.copyWith(
        id: '${baseId + i}',
        weekStartKey: targetWeekKey,
        actualMinutes: 0,
        isCompleted: false,
        autoCompleted: false,
      ));
    }
    await saveWeeklyTasks(tasks);
    return sourceTasks.length;
  }

  static Future<void> removeWeeklyTask(String taskId) async {
    final tasks = await loadWeeklyTasks();
    tasks.removeWhere((t) => t.id == taskId);
    await saveWeeklyTasks(tasks);
  }

  static Future<void> toggleWeeklyTaskManual(String taskId, bool completed) async {
    final tasks = await loadWeeklyTasks();
    for (int i = 0; i < tasks.length; i++) {
      if (tasks[i].id == taskId) {
        tasks[i] = tasks[i].copyWith(isCompleted: completed, autoCompleted: false);
      }
    }
    await saveWeeklyTasks(tasks);
    if (completed) {
      await ProgressService.recordDailyActivity(weight: 1);
    }
  }

  static Future<void> addFocusMinutesToTask(String taskId, int addedMinutes, {bool markDone = false}) async {
    final tasks = await loadWeeklyTasks();
    for (int i = 0; i < tasks.length; i++) {
      if (tasks[i].id == taskId) {
        final nextMin = tasks[i].actualMinutes + addedMinutes;
        final done = markDone || nextMin >= tasks[i].plannedMinutes;
        tasks[i] = tasks[i].copyWith(
          actualMinutes: nextMin,
          isCompleted: done ? true : tasks[i].isCompleted,
          autoCompleted: done && !tasks[i].isCompleted ? true : tasks[i].autoCompleted,
        );
      }
    }
    await saveWeeklyTasks(tasks);
    if (addedMinutes > 0) {
      await ProgressService.recordDailyActivity(weight: 2);
    }
  }

  static Future<List<WeeklyPlanTask>> syncAutoCompletion({
    required List<ExamQuestion> allQuestions,
    required List<SmartFlashcard> allFlashcards,
    required List<GoldenNote> allNotes,
    required Map<String, int> cardBoxMap,
  }) async {
    final tasks = await loadWeeklyTasks();
    if (tasks.isEmpty) return tasks;

    final currentWeekKey = weekStartKeyForOffset(0);
    final answers = await ProgressService.loadAllQuizAnswers(allQuestions);
    final readNotes = await ProgressService.loadReadNotes(allNotes);
    bool changed = false;

    for (int i = 0; i < tasks.length; i++) {
      final t = tasks[i];
      // فقط برنامه‌های هفته جاری یا هفته‌های گذشته به صورت خودکار تیک می‌خورند (هفته‌های آینده دست‌نخورده می‌مانند)
      if (t.isCompleted || t.weekStartKey.compareTo(currentWeekKey) > 0) continue;

      final matchingCourses = CurriculumData.courses.where((c) => c.id == t.courseId).toList();
      if (matchingCourses.isEmpty) continue;
      final course = matchingCourses.first;
      final matchingSpecs = course.modules.where((m) => m.key == t.moduleKey).toList();
      final ModuleSpec? spec = matchingSpecs.isNotEmpty ? matchingSpecs.first : null;

      bool satisfied = false;
      if (t.taskType == 'study') {
        final modNotes = allNotes.where((n) =>
            CurriculumData.matchesCourse(n.bookName, course) &&
            (spec == null || CurriculumData.matchesModuleSpec(n.bookName, n.moduleNumber, spec))).toList();
        if (modNotes.isNotEmpty) {
          final doneCount = modNotes.where((n) => readNotes.contains(n.code)).length;
          satisfied = doneCount >= modNotes.length || doneCount >= t.targetCount;
        }
      } else if (t.taskType == 'test') {
        final modQs = allQuestions.where((q) =>
            CurriculumData.matchesCourse(q.bookName, course) &&
            (spec == null || CurriculumData.matchesModuleSpec(q.bookName, q.moduleNumber, spec))).toList();
        final answeredInMod = modQs.where((q) => answers.containsKey(q.code)).length;
        satisfied = answeredInMod >= t.targetCount && t.targetCount > 0;
      } else if (t.taskType == 'leitner') {
        final modCards = allFlashcards.where((c) =>
            CurriculumData.matchesCourse(c.bookName, course) &&
            (spec == null || CurriculumData.matchesModuleSpec(c.bookName, c.moduleNumber, spec))).toList();
        final activeInBox = modCards.where((c) => (cardBoxMap[c.code] ?? 0) >= 1).length;
        satisfied = activeInBox >= t.targetCount && t.targetCount > 0;
      }

      if (satisfied) {
        tasks[i] = t.copyWith(isCompleted: true, autoCompleted: true);
        changed = true;
      }
    }

    if (changed) {
      await saveWeeklyTasks(tasks);
    }
    return tasks;
  }

  static double computeWeeklyProgressPercent(List<WeeklyPlanTask> tasks, {String? weekStartKey}) {
    final filtered = weekStartKey == null
        ? tasks
        : tasks.where((t) => t.weekStartKey == weekStartKey).toList();
    if (filtered.isEmpty) return 0.0;
    final done = filtered.where((t) => t.isCompleted).length;
    return (done / filtered.length) * 100.0;
  }

  /// تولید گزارش آرشیوی و مقایسه‌ای تمام هفته‌های برنامه‌ریزی‌شده (گذشته، جاری و آینده)
  static List<WeekSummaryReport> buildAllWeeksReport(List<WeeklyPlanTask> allTasks) {
    final Map<String, List<WeeklyPlanTask>> grouped = {};
    for (final t in allTasks) {
      grouped.putIfAbsent(t.weekStartKey, () => []).add(t);
    }
    final sortedKeys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    return sortedKeys.map((wk) {
      final list = grouped[wk]!;
      final done = list.where((t) => t.isCompleted).length;
      final planMin = list.fold<int>(0, (s, t) => s + t.plannedMinutes);
      final actMin = list.fold<int>(0, (s, t) => s + t.actualMinutes);
      final pct = list.isEmpty ? 0.0 : (done / list.length) * 100.0;
      return WeekSummaryReport(
        weekStartKey: wk,
        jalaliRangeLabel: jalaliRangeForWeekKey(wk),
        totalTasks: list.length,
        completedTasks: done,
        plannedMinutes: planMin,
        actualMinutes: actMin,
        progressPercent: pct,
      );
    }).toList();
  }

  // ==================== C. DIFFICULT & MISTAKES BOX ====================
  static Future<Set<String>> loadDifficultNoteCodes() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_difficultNotesKey) ?? []).toSet();
  }

  static Future<void> toggleDifficultNote(String noteCode) async {
    final prefs = await SharedPreferences.getInstance();
    final set = (prefs.getStringList(_difficultNotesKey) ?? []).toSet();
    if (set.contains(noteCode)) {
      set.remove(noteCode);
    } else {
      set.add(noteCode);
    }
    await prefs.setStringList(_difficultNotesKey, set.toList());
  }

  static Future<Set<String>> loadDifficultCardCodes() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_difficultCardsKey) ?? []).toSet();
  }

  static Future<void> setCardDifficult(String cardCode, bool isDifficult) async {
    final prefs = await SharedPreferences.getInstance();
    final set = (prefs.getStringList(_difficultCardsKey) ?? []).toSet();
    if (isDifficult) {
      set.add(cardCode);
    } else {
      set.remove(cardCode);
    }
    await prefs.setStringList(_difficultCardsKey, set.toList());
  }
}
