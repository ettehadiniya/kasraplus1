import 'dart:async';
import 'package:flutter/material.dart';
import '../core/curriculum_data.dart';
import '../models/content_models.dart';
import '../services/database_helper.dart';
import '../services/study_planner_service.dart';

class WeeklyPlannerScreen extends StatefulWidget {
  final List<ExamQuestion> allQuestions;
  final List<SmartFlashcard> allFlashcards;
  final List<GoldenNote> allNotes;
  final VoidCallback? onProgressChanged;

  const WeeklyPlannerScreen({
    super.key,
    required this.allQuestions,
    required this.allFlashcards,
    required this.allNotes,
    this.onProgressChanged,
  });

  @override
  State<WeeklyPlannerScreen> createState() => _WeeklyPlannerScreenState();
}

class _WeeklyPlannerScreenState extends State<WeeklyPlannerScreen> {
  int _weekOffset = 0; // 0 = هفته جاری، 1 = هفته آینده، 2 = دو هفته بعد، -1 = هفته گذشته
  int _selectedDayIndex = StudyPlannerService.todayPersianDayIndex();
  List<WeeklyPlanTask> _allTasks = [];
  bool _loading = true;

  Timer? _focusTimer;
  WeeklyPlanTask? _activeFocusTask;
  int _focusDurationMinutes = 45;
  int _focusRemainingSeconds = 45 * 60;
  bool _isFocusRunning = false;

  @override
  void initState() {
    super.initState();
    _syncAndLoad();
  }

  @override
  void dispose() {
    _focusTimer?.cancel();
    super.dispose();
  }

  String get _activeWeekKey => StudyPlannerService.weekStartKeyForOffset(_weekOffset);

  String get _weekTitleBadge {
    if (_weekOffset == 0) return 'هفته جاری';
    if (_weekOffset == 1) return 'هفته آینده (۱ هفته جلوتر)';
    if (_weekOffset > 1) return '${CurriculumData.toFaDigits('$_weekOffset')} هفته جلوتر';
    if (_weekOffset == -1) return 'هفته گذشته';
    return '${CurriculumData.toFaDigits('${_weekOffset.abs()}')} هفته قبل';
  }

  Future<void> _syncAndLoad() async {
    final db = await DatabaseHelper.database;
    final rows = await db.query('cards', columns: ['code', 'box']);
    final Map<String, int> boxMap = {};
    for (final r in rows) {
      boxMap[r['code']?.toString() ?? ''] = (r['box'] as num?)?.toInt() ?? 0;
    }
    final synced = await StudyPlannerService.syncAutoCompletion(
      allQuestions: widget.allQuestions,
      allFlashcards: widget.allFlashcards,
      allNotes: widget.allNotes,
      cardBoxMap: boxMap,
    );
    if (mounted) {
      setState(() {
        _allTasks = synced;
        _loading = false;
      });
    }
  }

  void _startFocusForTask(WeeklyPlanTask task, {int? customMinutes}) {
    _focusTimer?.cancel();
    final mins = customMinutes ?? (task.plannedMinutes.clamp(25, 50));
    setState(() {
      _activeFocusTask = task;
      _focusDurationMinutes = mins;
      _focusRemainingSeconds = mins * 60;
      _isFocusRunning = true;
    });
    _focusTimer = Timer.periodic(const Duration(seconds: 1), (t) async {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_focusRemainingSeconds <= 1) {
        t.cancel();
        setState(() {
          _focusRemainingSeconds = 0;
          _isFocusRunning = false;
        });
        await StudyPlannerService.addFocusMinutesToTask(task.id, _focusDurationMinutes, markDone: true);
        await _syncAndLoad();
        widget.onProgressChanged?.call();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("بازه‌ی تمرکز $_focusDurationMinutes دقیقه‌ای «${task.courseTitle}» کامل شد و تیک خورد!"),
              backgroundColor: const Color(0xFF059669),
            ),
          );
        }
      } else {
        setState(() => _focusRemainingSeconds--);
      }
    });
  }

  String _formatClock(int secs) {
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    return CurriculumData.toFaDigits('$m:$s');
  }

  void _openAddTaskDialog() {
    final selectableCourses = CurriculumData.courses.where((c) => !c.isCounseling && c.packId != 'GENERAL').toList();
    CourseInfo selectedCourse = selectableCourses.first;
    ModuleSpec selectedMod = selectedCourse.modules.first;
    String selectedType = 'study';
    int minutes = 45;
    int targetCount = 10;
    final dayLabel = StudyPlannerService.persianWeekDays[_selectedDayIndex];
    final dayDate = StudyPlannerService.jalaliDateForDayInWeek(_activeWeekKey, _selectedDayIndex);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text("برنامه‌ریزی برای $dayLabel ($dayDate)", style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text("هفته: ${StudyPlannerService.jalaliRangeForWeekKey(_activeWeekKey)}", style: const TextStyle(fontSize: 11.5, color: Colors.amber)),
                const SizedBox(height: 10),
                DropdownButtonFormField<CourseInfo>(
                  value: selectedCourse,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: "انتخاب درس", border: OutlineInputBorder()),
                  items: selectableCourses
                      .map((c) => DropdownMenuItem(value: c, child: Text(c.title, style: const TextStyle(fontSize: 12.5), overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (c) {
                    if (c != null) {
                      setModalState(() {
                        selectedCourse = c;
                        selectedMod = c.modules.first;
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<ModuleSpec>(
                  value: selectedMod,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: "انتخاب پودمان / بخش", border: OutlineInputBorder()),
                  items: selectedCourse.modules
                      .map((m) => DropdownMenuItem(value: m, child: Text("${m.label}: ${m.title}", style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (m) {
                    if (m != null) setModalState(() => selectedMod = m);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: selectedType,
                  decoration: const InputDecoration(labelText: "نوع فعالیت", border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'study', child: Text("مطالعه درسنامه و نکات طلایی")),
                    DropdownMenuItem(value: 'test', child: Text("تست‌زنی طبقه‌بندی‌شده")),
                    DropdownMenuItem(value: 'leitner', child: Text("مرور جعبه لایتنر")),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setModalState(() {
                        selectedType = v;
                        targetCount = v == 'study' ? 1 : (v == 'test' ? 20 : 15);
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                Text("مدت زمان مطالعه: $minutes دقیقه", style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.amber)),
                Slider(
                  value: minutes.toDouble(),
                  min: 15,
                  max: 180,
                  divisions: 11,
                  activeColor: const Color(0xFF059669),
                  onChanged: (v) => setModalState(() => minutes = v.round()),
                ),
                if (selectedType != 'study') ...[
                  Text("تعداد هدف (${selectedType == 'test' ? 'تست' : 'کارت لایتنر'}): $targetCount", style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.lightBlueAccent)),
                  Slider(
                    value: targetCount.toDouble(),
                    min: 5,
                    max: 50,
                    divisions: 9,
                    activeColor: const Color(0xFF1E3A8A),
                    onChanged: (v) => setModalState(() => targetCount = v.round()),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("انصراف")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
              onPressed: () async {
                final task = WeeklyPlanTask(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  weekStartKey: _activeWeekKey,
                  dayIndex: _selectedDayIndex,
                  courseId: selectedCourse.id,
                  courseTitle: selectedCourse.title,
                  moduleKey: selectedMod.key,
                  moduleLabel: selectedMod.label,
                  taskType: selectedType,
                  plannedMinutes: minutes,
                  targetCount: targetCount,
                );
                await StudyPlannerService.addWeeklyTask(task);
                if (ctx.mounted) Navigator.pop(ctx);
                await _syncAndLoad();
                widget.onProgressChanged?.call();
              },
              child: const Text("ثبت در برنامه"),
            ),
          ],
        ),
      ),
    );
  }

  void _openWeeksArchiveSheet() {
    final reports = StudyPlannerService.buildAllWeeksReport(_allTasks);
    final currentKey = StudyPlannerService.weekStartKeyForOffset(0);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        maxChildSize: 0.9,
        builder: (_, ctrl) => Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.history_edu_rounded, color: Colors.amber),
                  SizedBox(width: 8),
                  Text("گزارش جامع و بایگانی هفته‌ها", style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                "مقایسه عملکرد و برنامه‌ریزی هفته‌های گذشته، هفته جاری و هفته‌های آینده:",
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const Divider(height: 20),
              Expanded(
                child: reports.isEmpty
                    ? const Center(child: Text("هنوز برنامه‌ای برای هیچ هفته‌ای ثبت نشده است."))
                    : ListView.builder(
                        controller: ctrl,
                        itemCount: reports.length,
                        itemBuilder: (_, idx) {
                          final r = reports[idx];
                          final isFuture = r.weekStartKey.compareTo(currentKey) > 0;
                          final isCurrent = r.weekStartKey == currentKey;
                          final statusLabel = isCurrent
                              ? "هفته جاری"
                              : (isFuture ? "برنامه آینده" : "آرشیو گذشته");
                          final badgeColor = isCurrent
                              ? Colors.greenAccent
                              : (isFuture ? Colors.lightBlueAccent : Colors.amber);

                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(color: badgeColor.withOpacity(0.5)),
                            ),
                            child: ListTile(
                              onTap: () {
                                final targetSat = StudyPlannerService.parseIsoDate(r.weekStartKey);
                                final currSat = StudyPlannerService.saturdayOfWeekOffset(0);
                                final diffWeeks = (targetSat.difference(currSat).inDays / 7).round();
                                Navigator.pop(ctx);
                                setState(() => _weekOffset = diffWeeks);
                              },
                              title: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      r.jalaliRangeLabel,
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: badgeColor.withOpacity(0.18),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(statusLabel, style: TextStyle(fontSize: 10.5, color: badgeColor, fontWeight: FontWeight.bold)),
                                  ),
                                ],
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  "تکالیف انجام‌شده: ${r.completedTasks} از ${r.totalTasks} (${r.progressPercent.round()}٪)  •  ساعت مطالعه: ${(r.actualMinutes / 60).toStringAsFixed(1)} از ${(r.plannedMinutes / 60).toStringAsFixed(1)} ساعت",
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final weekTasks = _allTasks.where((t) => t.weekStartKey == _activeWeekKey).toList();
    final weeklyPct = StudyPlannerService.computeWeeklyProgressPercent(weekTasks);
    final totalMinutes = weekTasks.fold<int>(0, (s, t) => s + t.plannedMinutes);
    final doneMinutes = weekTasks.where((t) => t.isCompleted).fold<int>(0, (s, t) => s + t.plannedMinutes);
    final dayTasks = weekTasks.where((t) => t.dayIndex == _selectedDayIndex).toList();
    final jalaliRange = StudyPlannerService.jalaliRangeForWeekKey(_activeWeekKey);

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("برنامه هفتگی چند‌هفته‌ای و هوشمند", style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold)),
            Text("برنامه‌ریزی هفته جاری و هفته‌های آینده + گزارش بایگانی", style: TextStyle(fontSize: 10.5, color: Colors.amber)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: "گزارش و بایگانی هفته‌ها",
            onPressed: _openWeeksArchiveSheet,
            icon: const Icon(Icons.bar_chart_rounded, color: Colors.amber),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF059669),
        foregroundColor: Colors.white,
        onPressed: _openAddTaskDialog,
        icon: const Icon(Icons.add_task_rounded),
        label: const Text("افزودن به برنامه"),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Colors.amber))
          : Column(
              children: [
                // نوار انتخاب هفته (هفته قبل / هفته جاری / هفته‌های آینده)
                Container(
                  margin: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.amber.withOpacity(0.45)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        tooltip: "هفته قبل",
                        onPressed: () => setState(() => _weekOffset--),
                        icon: const Icon(Icons.chevron_right_rounded, color: Colors.amber),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              _weekTitleBadge,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.amber),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              jalaliRange,
                              style: const TextStyle(fontSize: 11.5, color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                      if (_weekOffset != 0)
                        TextButton(
                          onPressed: () => setState(() {
                            _weekOffset = 0;
                            _selectedDayIndex = StudyPlannerService.todayPersianDayIndex();
                          }),
                          child: const Text("امروز", style: TextStyle(fontSize: 11, color: Colors.greenAccent)),
                        ),
                      IconButton(
                        tooltip: "هفته آینده",
                        onPressed: () => setState(() => _weekOffset++),
                        icon: const Icon(Icons.chevron_left_rounded, color: Colors.amber),
                      ),
                    ],
                  ),
                ),

                // کارت درصد پیشرفت همین هفته + دکمه کپی برنامه به هفته بعد
                Container(
                  margin: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF881337)]),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.amber.withOpacity(0.55)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("پیشرفت $_weekTitleBadge:", style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.bold)),
                          Text("${weeklyPct.round()}٪", style: const TextStyle(color: Colors.amber, fontSize: 19, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: (weeklyPct / 100.0).clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor: Colors.white24,
                          valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF10B981)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("انجام‌شده: ${weekTasks.where((t) => t.isCompleted).length} از ${weekTasks.length}", style: const TextStyle(color: Colors.white70, fontSize: 11)),
                          Text("ساعت: ${(doneMinutes / 60).toStringAsFixed(1)} از ${(totalMinutes / 60).toStringAsFixed(1)}", style: const TextStyle(color: Colors.amberAccent, fontSize: 11)),
                          if (weekTasks.isNotEmpty)
                            InkWell(
                              onTap: () async {
                                final nextKey = StudyPlannerService.weekStartKeyForOffset(_weekOffset + 1);
                                final cloned = await StudyPlannerService.cloneWeekPlan(
                                  sourceWeekKey: _activeWeekKey,
                                  targetWeekKey: nextKey,
                                );
                                await _syncAndLoad();
                                if (mounted && cloned > 0) {
                                  setState(() => _weekOffset++);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text("$cloned برنامه با موفقیت به هفته بعد کپی شد.")),
                                  );
                                }
                              },
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.copy_all_rounded, size: 14, color: Colors.greenAccent),
                                  SizedBox(width: 4),
                                  Text("کپی به هفته بعد", style: TextStyle(fontSize: 11, color: Colors.greenAccent, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                // پنل تایمر تمرکز پومودورو (بازه‌های ۴۵ تا ۵۰ دقیقه‌ای متصل به تسک‌های برنامه)
                Container(
                  margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.amber.withOpacity(0.5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.timer_rounded, color: Colors.amber, size: 19),
                              SizedBox(width: 6),
                              Text("تایمر تمرکز پومودورو (۴۵–۵۰ دقیقه)", style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                            ],
                          ),
                          Text(
                            _formatClock(_focusRemainingSeconds),
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.greenAccent),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _activeFocusTask != null
                            ? "در حال مطالعه: ${_activeFocusTask!.courseTitle} (${_activeFocusTask!.moduleLabel})"
                            : "روی آیکن تایمر کنار هر برنامه روزانه بزنید تا زمان واقعی مطالعه ثبت شود.",
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                      if (_activeFocusTask != null) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
                              onPressed: _isFocusRunning
                                  ? () {
                                      _focusTimer?.cancel();
                                      setState(() => _isFocusRunning = false);
                                    }
                                  : () => _startFocusForTask(_activeFocusTask!, customMinutes: (_focusRemainingSeconds / 60).ceil().clamp(1, 50)),
                              icon: Icon(_isFocusRunning ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 17),
                              label: Text(_isFocusRunning ? "توقف موقت" : "ادامه", style: const TextStyle(fontSize: 12)),
                            ),
                            OutlinedButton.icon(
                              onPressed: () async {
                                _focusTimer?.cancel();
                                final elapsedMins = ((_focusDurationMinutes * 60 - _focusRemainingSeconds) / 60).ceil().clamp(1, 60);
                                final taskId = _activeFocusTask!.id;
                                setState(() {
                                  _isFocusRunning = false;
                                  _activeFocusTask = null;
                                  _focusRemainingSeconds = 45 * 60;
                                });
                                await StudyPlannerService.addFocusMinutesToTask(taskId, elapsedMins, markDone: true);
                                await _syncAndLoad();
                                widget.onProgressChanged?.call();
                              },
                              icon: const Icon(Icons.check_circle_outline_rounded, size: 17, color: Colors.amber),
                              label: const Text("ثبت زمان و تکمیل", style: TextStyle(fontSize: 12, color: Colors.amber)),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                // انتخاب روز هفته همراه با تاریخ شمسی دقیق همان روز
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: List.generate(7, (i) {
                      final sel = _selectedDayIndex == i;
                      final count = weekTasks.where((t) => t.dayIndex == i).length;
                      final jDate = StudyPlannerService.jalaliDateForDayInWeek(_activeWeekKey, i);
                      return Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          selected: sel,
                          selectedColor: const Color(0xFF1E3A8A),
                          label: Text(
                            "${StudyPlannerService.persianWeekDays[i]} $jDate ($count)",
                            style: TextStyle(color: sel ? Colors.white : null, fontSize: 11.5, fontWeight: FontWeight.bold),
                          ),
                          onSelected: (_) => setState(() => _selectedDayIndex = i),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 8),

                Expanded(
                  child: dayTasks.isEmpty
                      ? Center(
                          child: Text(
                            "برای ${StudyPlannerService.persianWeekDays[_selectedDayIndex]} (${StudyPlannerService.jalaliDateForDayInWeek(_activeWeekKey, _selectedDayIndex)}) برنامه‌ای ثبت نشده است.\nدکمه «افزودن به برنامه» را بزنید یا از دکمه «کپی به هفته بعد» استفاده کنید.",

                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.grey, fontSize: 13, height: 1.7),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 84),
                          itemCount: dayTasks.length,
                          itemBuilder: (_, idx) {
                            final t = dayTasks[idx];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(color: t.isCompleted ? Colors.greenAccent : Colors.grey.withOpacity(0.35), width: 1.3),
                              ),
                              child: ListTile(
                                leading: Checkbox(
                                  value: t.isCompleted,
                                  activeColor: const Color(0xFF059669),
                                  onChanged: (v) async {
                                    await StudyPlannerService.toggleWeeklyTaskManual(t.id, v == true);
                                    await _syncAndLoad();
                                    widget.onProgressChanged?.call();
                                  },
                                ),
                                title: Text(
                                  "${t.courseTitle} (${t.moduleLabel})",
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.bold,
                                    decoration: t.isCompleted ? TextDecoration.lineThrough : null,
                                  ),
                                ),
                                subtitle: Text(
                                  "${t.taskTypeLabel} • زمان ثبت‌شده: ${t.actualMinutes}/${t.plannedMinutes} دقیقه${t.taskType != 'study' ? ' • هدف: ${t.targetCount}' : ''}${t.autoCompleted ? '  ✅ تیک خودکار' : ''}",
                                  style: const TextStyle(fontSize: 11.5, color: Colors.amber),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: "شروع تایمر پومودورو (۴۵ دقیقه)",
                                      icon: const Icon(Icons.play_circle_fill_rounded, color: Color(0xFF10B981), size: 22),
                                      onPressed: () => _startFocusForTask(t, customMinutes: 45),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                                      onPressed: () async {
                                        await StudyPlannerService.removeWeeklyTask(t.id);
                                        await _syncAndLoad();
                                        widget.onProgressChanged?.call();
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}
