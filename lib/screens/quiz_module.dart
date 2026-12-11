import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../core/curriculum_data.dart';
import '../core/progress_service.dart';
import '../models/content_models.dart';

class QuizModule extends StatefulWidget {
  final List<ExamQuestion> questions;
  final bool directMode;
  final bool simulatorMode;
  final bool timedMode;
  final String examTitle;
  final VoidCallback? onProgressChanged;

  const QuizModule({
    super.key,
    required this.questions,
    this.directMode = false,
    this.simulatorMode = false,
    this.timedMode = false,
    this.examTitle = 'آزمون تستی',
    this.onProgressChanged,
  });

  @override
  State<QuizModule> createState() => _QuizModuleState();
}

class _QuizModuleState extends State<QuizModule> {
  // حالت‌های صفحه: تنظیمات آزمون‌ساز / حین آزمون / صفحه نتیجه و مرور پاسخ‌ها
  bool _isExamRunning = false;
  bool _isFinished = false;
  bool _isSimulatorRun = false;
  bool _isTimedRun = false;
  String _activeExamTitle = 'آزمون تستی';

  // تنظیمات آزمون‌ساز (همه تیک‌ها در ابتدا غیرفعال هستند)
  final Set<String> _selectedCourseModKeys = {}; // format: "courseId::specKey"
  final Set<String> _expandedCourseIds = {};
  String _selectedLevel = 'همه';
  int _requestedCount = 20;

  // وضعیت آزمون فعال (هر بار کاملاً تازه و ریست‌شده)
  List<ExamQuestion> _activeQuestions = [];
  int _currentIndex = 0;
  Map<String, int> _sessionAnswers = {};
  Timer? _countdownTimer;
  int _remainingSeconds = 0;

  @override
  void initState() {
    super.initState();
    if (widget.directMode && widget.questions.isNotEmpty) {
      _launchExam(
        pool: List<ExamQuestion>.from(widget.questions),
        title: widget.examTitle,
        simulator: widget.simulatorMode,
        timed: widget.timedMode,
      );
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _launchExam({
    required List<ExamQuestion> pool,
    required String title,
    required bool simulator,
    required bool timed,
  }) {
    _countdownTimer?.cancel();
    setState(() {
      _activeQuestions = pool;
      _activeExamTitle = title;
      _isSimulatorRun = simulator;
      _isTimedRun = timed;
      _currentIndex = 0;
      _sessionAnswers = {}; // ریست کامل پاسخ‌ها و درصد در هر آزمون جدید
      _isFinished = false;
      _isExamRunning = true;
      _remainingSeconds = timed ? (pool.length * 60) : 0;
    });

    if (timed && pool.isNotEmpty) {
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        if (_remainingSeconds <= 1) {
          t.cancel();
          setState(() => _remainingSeconds = 0);
          _finishAndRecordExam(autoFinished: true);
        } else {
          setState(() => _remainingSeconds--);
        }
      });
    }
  }

  List<CourseInfo> get _builderCourses {
    return CurriculumData.courses.where((c) => !c.isCounseling && !c.isPastKonkur).toList();
  }

  List<ExamQuestion> get _matchingBuilderPool {
    if (_selectedCourseModKeys.isEmpty) return [];
    final List<ExamQuestion> matched = [];
    for (final q in widget.questions) {
      if (_selectedLevel != 'همه' && q.level.trim() != _selectedLevel) continue;
      bool hit = false;
      for (final course in _builderCourses) {
        if (!CurriculumData.matchesCourse(q.bookName, course)) continue;
        for (final spec in course.modules) {
          final key = '${course.id}::${spec.key}';
          if (_selectedCourseModKeys.contains(key) &&
              CurriculumData.matchesModuleSpec(q.bookName, q.moduleNumber, spec)) {
            hit = true;
            break;
          }
        }
        if (hit) break;
      }
      if (hit) matched.add(q);
    }
    return matched;
  }

  void _startCustomExam() {
    final pool = List<ExamQuestion>.from(_matchingBuilderPool);
    if (pool.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("هیچ سوالی در پودمان‌های انتخاب‌شده یافت نشد.")),
      );
      return;
    }
    pool.shuffle(Random());
    final maxAllowed = min(50, pool.length);
    final count = _requestedCount.clamp(1, maxAllowed);
    final picked = pool.take(count).toList();

    _launchExam(
      pool: picked,
      title: 'آزمون ترکیبی زمان‌دار ($count سوال)',
      simulator: true, // آزمون‌ساز زمان‌دار پاسخ صحیح را پس از اتمام نمایش می‌دهد
      timed: true,     // هر سوال ۱ دقیقه
    );
  }

  ({int correct, int wrong, int blank, double konkurPercent}) _computeSessionStats() {
    int correct = 0;
    int wrong = 0;
    for (final q in _activeQuestions) {
      if (_sessionAnswers.containsKey(q.code)) {
        if (_sessionAnswers[q.code] == q.correctIndex) {
          correct++;
        } else {
          wrong++;
        }
      }
    }
    final blank = _activeQuestions.length - (correct + wrong);
    final pct = _activeQuestions.isEmpty
        ? 0.0
        : (((correct * 3) - wrong) / (_activeQuestions.length * 3)) * 100.0;
    return (correct: correct, wrong: wrong, blank: blank, konkurPercent: pct);
  }

  Future<void> _selectOption(ExamQuestion q, int idx) async {
    setState(() => _sessionAnswers[q.code] = idx);
    await ProgressService.saveQuizAnswer(q.code, idx, idx == q.correctIndex);
    widget.onProgressChanged?.call();
  }

  Future<void> _finishAndRecordExam({bool autoFinished = false}) async {
    _countdownTimer?.cancel();
    final stats = _computeSessionStats();

    await ProgressService.saveExamHistory(
      title: _activeExamTitle,
      totalQuestions: _activeQuestions.length,
      correct: stats.correct,
      wrong: stats.wrong,
      blank: stats.blank,
      konkurPercent: stats.konkurPercent,
      isSimulator: _isSimulatorRun,
    );
    widget.onProgressChanged?.call();

    if (mounted) {
      setState(() => _isFinished = true);
      if (autoFinished) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("⏱ زمان آزمون به پایان رسید و کارنامه شما محاسبه و ثبت شد.")),
        );
      }
    }
  }

  Future<void> _confirmAbortExam() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.exit_to_app_rounded, color: Colors.amber),
            SizedBox(width: 8),
            Text("اتمام و خروج از آزمون", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Text(
          "در صورت خروج، این آزمون بدون محاسبه و ثبت نمره در کارنامه بسته می‌شود. آیا مطمئن هستید؟",
          style: TextStyle(fontSize: 13.5, height: 1.6),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("ادامه آزمون")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("بله، خروج بدون ثبت نمره"),
          ),
        ],
      ),
    );
    if (ok == true) {
      _countdownTimer?.cancel();
      if (widget.directMode) {
        if (mounted) Navigator.pop(context);
      } else {
        setState(() {
          _isExamRunning = false;
          _isFinished = false;
          _sessionAnswers = {};
        });
      }
    }
  }

  String _formatTimer(int secs) {
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    return CurriculumData.toFaDigits('$m:$s');
  }

  @override
  Widget build(BuildContext context) {
    if (widget.questions.isEmpty) {
      return const Center(child: Text("هنوز تستی در پکیج بارگذاری نشده است. فایل .konkor را وارد کنید."));
    }

    if (!_isExamRunning) {
      return _buildCustomExamSetup();
    }

    if (_isFinished) {
      return _buildResultAndReview();
    }

    return _buildActiveExam();
  }

  Widget _buildActiveExam() {
    final list = _activeQuestions;
    final currentQ = list.isNotEmpty ? list[_currentIndex.clamp(0, list.length - 1)] : null;
    final chosen = currentQ != null ? _sessionAnswers[currentQ.code] : null;
    final stats = _computeSessionStats();
    final answeredCount = _sessionAnswers.length;
    final isLast = _currentIndex >= list.length - 1;

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          // نوار وضعیت بالای آزمون
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.amber.withOpacity(0.45)),
            ),
            child: Row(
              children: [
                if (_isTimedRun) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: _remainingSeconds < 60 ? Colors.red.withOpacity(0.22) : const Color(0xFF1D4ED8).withOpacity(0.22),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _remainingSeconds < 60 ? Colors.redAccent : Colors.lightBlueAccent),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.timer_rounded, size: 16, color: _remainingSeconds < 60 ? Colors.redAccent : Colors.lightBlueAccent),
                        const SizedBox(width: 4),
                        Text(
                          _formatTimer(_remainingSeconds),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: _remainingSeconds < 60 ? Colors.redAccent : Colors.lightBlueAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    _isSimulatorRun
                        ? "پاسخ‌داده: $answeredCount از ${list.length}"
                        : "درصد کنکوری: ${stats.konkurPercent.toStringAsFixed(1)}٪",
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.amber, fontSize: 12.5),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton.icon(
                  onPressed: _confirmAbortExam,
                  icon: const Icon(Icons.close_rounded, size: 16, color: Colors.redAccent),
                  label: const Text("اتمام بدون نمره", style: TextStyle(color: Colors.redAccent, fontSize: 11.5, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          if (currentQ != null)
            Expanded(
              child: SingleChildScrollView(
                child: Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(child: Text("${currentQ.bookName} - پودمان ${currentQ.moduleNumber}", style: const TextStyle(fontSize: 12, color: Colors.amber))),
                            Text("کد: ${currentQ.code} | ${currentQ.level}", style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text("${_currentIndex + 1}. ${currentQ.questionText}", style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, height: 1.7)),
                        const SizedBox(height: 16),
                        ...List.generate(4, (idx) {
                          Color borderColor = Colors.grey.withOpacity(0.35);
                          Color? bgColor;

                          if (_isSimulatorRun) {
                            // در حالت شبیه‌ساز و آزمون‌ساز، پاسخ صحیح تا پایان آزمون مخفی است
                            if (chosen == idx) {
                              borderColor = Colors.amber;
                              bgColor = Colors.amber.withOpacity(0.18);
                            }
                          } else {
                            // در حالت تمرینی پودمان، بلافاصله پس از انتخاب بازخورد نمایش داده می‌شود
                            if (chosen != null) {
                              if (idx == currentQ.correctIndex) {
                                borderColor = Colors.greenAccent;
                                bgColor = Colors.green.withOpacity(0.18);
                              } else if (idx == chosen && chosen != currentQ.correctIndex) {
                                borderColor = Colors.redAccent;
                                bgColor = Colors.red.withOpacity(0.18);
                              }
                            }
                          }

                          return GestureDetector(
                            onTap: (_isSimulatorRun || chosen == null) ? () => _selectOption(currentQ, idx) : null,
                            child: Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: bgColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: borderColor, width: 1.5),
                              ),
                              child: Row(
                                children: [
                                  Expanded(child: Text("${idx + 1}) ${currentQ.options[idx]}", style: const TextStyle(fontSize: 14, height: 1.5))),
                                  if (_isSimulatorRun && chosen == idx)
                                    const Icon(Icons.check_circle_rounded, color: Colors.amber, size: 19),
                                ],
                              ),
                            ),
                          );
                        }),
                        if (_isSimulatorRun && chosen != null)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: () => setState(() => _sessionAnswers.remove(currentQ.code)),
                              child: const Text("پاک کردن انتخاب (نزده)", style: TextStyle(fontSize: 12, color: Colors.grey)),
                            ),
                          ),
                        if (!_isSimulatorRun && chosen != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.amber.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: const Border(right: BorderSide(color: Colors.amber, width: 4)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text("✅ پاسخ تشریحی و کلید رد گزینه:", style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 6),
                                Text(currentQ.explanation, style: const TextStyle(height: 1.6, fontSize: 13.5)),
                                if (currentQ.testTrap.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Text("⚠️ تله تستی طراح کنکور: ${currentQ.testTrap}", style: const TextStyle(color: Colors.amber, fontSize: 13, height: 1.5)),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),

          const SizedBox(height: 10),

          // نوار پیمایش و دکمه پایان آزمون و محاسبه درصد
          Row(
            children: [
              ElevatedButton.icon(
                onPressed: _currentIndex > 0 ? () => setState(() => _currentIndex--) : null,
                icon: const Icon(Icons.arrow_back, size: 17),
                label: const Text("قبلی", style: TextStyle(fontSize: 12.5)),
              ),
              Expanded(
                child: Text(
                  "سوال ${_currentIndex + 1} از ${list.length}",
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.amber, fontSize: 13),
                ),
              ),
              if (!isLast)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF881337), foregroundColor: Colors.white),
                  onPressed: () => setState(() => _currentIndex++),
                  icon: const Icon(Icons.arrow_forward, size: 17),
                  label: const Text("بعدی", style: TextStyle(fontSize: 12.5)),
                )
              else
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
                  onPressed: () => _finishAndRecordExam(),
                  icon: const Icon(Icons.flag_rounded, size: 18),
                  label: const Text("پایان و محاسبه درصد", style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                ),
            ],
          ),
          if (!isLast) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF10B981)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onPressed: () => _finishAndRecordExam(),
                icon: const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF10B981), size: 18),
                label: const Text("پایان آزمون، محاسبه درصد و نمایش پاسخ‌های صحیح", style: TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold, fontSize: 12.5)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResultAndReview() {
    final stats = _computeSessionStats();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF881337)]),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.amber, width: 1.6),
            ),
            child: Column(
              children: [
                const Icon(Icons.emoji_events_rounded, color: Colors.amber, size: 42),
                const SizedBox(height: 8),
                Text(_activeExamTitle, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Text(
                  "درصد کنکوری نهایی: ${stats.konkurPercent.toStringAsFixed(1)}٪",
                  style: const TextStyle(color: Colors.amber, fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _statPill("صحیح", "${stats.correct}", Colors.greenAccent),
                    _statPill("غلط", "${stats.wrong}", Colors.redAccent),
                    _statPill("نزده", "${stats.blank}", Colors.white70),
                  ],
                ),
                const SizedBox(height: 14),
                const Text("✅ نتیجه این آزمون همراه با تاریخ و ساعت در بخش «کارنامه» ثبت شد.", style: TextStyle(color: Colors.greenAccent, fontSize: 12)),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
                      onPressed: () {
                        _launchExam(
                          pool: List<ExamQuestion>.from(_activeQuestions),
                          title: _activeExamTitle,
                          simulator: _isSimulatorRun,
                          timed: _isTimedRun,
                        );
                      },
                      icon: const Icon(Icons.replay_rounded, size: 18),
                      label: const Text("آزمون مجدد (شروع تازه)"),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.amber), foregroundColor: Colors.amber),
                      onPressed: () {
                        if (widget.directMode) {
                          Navigator.pop(context);
                        } else {
                          setState(() {
                            _isExamRunning = false;
                            _isFinished = false;
                          });
                        }
                      },
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: const Text("بازگشت"),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text("پاسخنامه تشریحی و بررسی تک‌تک سوالات:", style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          ...List.generate(_activeQuestions.length, (i) {
            final q = _activeQuestions[i];
            final userAns = _sessionAnswers[q.code];
            final isCorrect = userAns == q.correctIndex;
            final isBlank = userAns == null;

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: isBlank ? Colors.grey : (isCorrect ? Colors.greenAccent : Colors.redAccent),
                  width: 1.2,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("سوال ${i + 1} (${q.code})", style: const TextStyle(fontSize: 12, color: Colors.amber, fontWeight: FontWeight.bold)),
                        Text(
                          isBlank ? "نزده" : (isCorrect ? "✅ صحیح" : "❌ غلط"),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isBlank ? Colors.grey : (isCorrect ? Colors.greenAccent : Colors.redAccent),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(q.questionText, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, height: 1.6)),
                    const SizedBox(height: 8),
                    Text("✅ گزینه صحیح: ${q.correctIndex + 1}) ${q.options[q.correctIndex]}", style: const TextStyle(color: Colors.greenAccent, fontSize: 13, fontWeight: FontWeight.w600)),
                    if (!isBlank && !isCorrect) ...[
                      const SizedBox(height: 4),
                      Text("❌ پاسخ شما: ${userAns + 1}) ${q.options[userAns]}", style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
                    ],
                    if (q.explanation.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text("توضیح: ${q.explanation}", style: const TextStyle(fontSize: 12.5, height: 1.6, color: Colors.grey)),
                    ],
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _statPill(String label, String val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(12)),
      child: Column(
        children: [
          Text(val, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
          Text(label, style: const TextStyle(fontSize: 11.5, color: Colors.white70)),
        ],
      ),
    );
  }

  List<({String key, String label})> _buildSelectedSummaryChips() {
    final List<({String key, String label})> chips = [];
    for (final course in _builderCourses) {
      final allKeys = course.modules.map((m) => '${course.id}::${m.key}').toList();
      final selectedInCourse = allKeys.where(_selectedCourseModKeys.contains).toList();
      if (selectedInCourse.isEmpty) continue;
      if (selectedInCourse.length == allKeys.length) {
        chips.add((key: 'COURSE::${course.id}', label: '${course.title} (کل درس)'));
      } else {
        for (final spec in course.modules) {
          final k = '${course.id}::${spec.key}';
          if (_selectedCourseModKeys.contains(k)) {
            chips.add((key: k, label: '${course.title} - پودمان ${spec.shortNum}'));
          }
        }
      }
    }
    return chips;
  }

  Widget _buildCustomExamSetup() {
    final poolSize = _matchingBuilderPool.length;
    final maxAllowed = min(50, poolSize > 0 ? poolSize : 1);
    final effectiveCount = _requestedCount.clamp(1, maxAllowed);
    final summaryChips = _buildSelectedSummaryChips();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // پیام هشدار تمرکز پیش از شروع آزمون
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
              border: const Border(right: BorderSide(color: Colors.amber, width: 4)),
            ),
            child: const Row(
              children: [
                Icon(Icons.tips_and_updates_rounded, color: Colors.amber, size: 22),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "هنرجوی گرامی برای شروع آزمون در یک محیط ساکت و با تمرکز کافی به سوالات پاسخ دهید.",
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.6),
                  ),
                ),
              ],
            ),
          ),

          // نوار موارد انتخاب‌شده شما در بالای صفحه
          if (summaryChips.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1D4ED8).withOpacity(0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF3B82F6).withOpacity(0.55)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("موارد انتخاب‌شده شما (${summaryChips.length}):", style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.amber)),
                      TextButton(
                        onPressed: () => setState(() => _selectedCourseModKeys.clear()),
                        child: const Text("پاک کردن همه", style: TextStyle(fontSize: 11.5, color: Colors.redAccent)),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: summaryChips.map((chip) {
                      return InputChip(
                        label: Text(chip.label, style: const TextStyle(fontSize: 11.5)),
                        onDeleted: () {
                          setState(() {
                            if (chip.key.startsWith('COURSE::')) {
                              final cid = chip.key.replaceFirst('COURSE::', '');
                              _selectedCourseModKeys.removeWhere((k) => k.startsWith('$cid::'));
                            } else {
                              _selectedCourseModKeys.remove(chip.key);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),

          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.tune_rounded, color: Colors.amber),
                      SizedBox(width: 8),
                      Expanded(child: Text("آزمون‌ساز ترکیبی زمان‌دار (حداکثر ۵۰ سوال)", style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold))),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text("۱. دروس و شماره پودمان‌های مورد نظر (۱ تا ۵) را انتخاب کنید:", style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey)),
                  const SizedBox(height: 10),

                  // لیست آکاردئونی دروس با پودمان‌های شماره‌گذاری‌شده ۱ تا ۵
                  ..._builderCourses.map((course) {
                    final allKeys = course.modules.map((m) => '${course.id}::${m.key}').toList();
                    final selCount = allKeys.where(_selectedCourseModKeys.contains).length;
                    final isAllSel = selCount == allKeys.length && allKeys.isNotEmpty;
                    final isExpanded = _expandedCourseIds.contains(course.id);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selCount > 0 ? course.accentColor : Colors.grey.withOpacity(0.28),
                          width: selCount > 0 ? 1.4 : 1.0,
                        ),
                      ),
                      child: Column(
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              setState(() {
                                if (isExpanded) {
                                  _expandedCourseIds.remove(course.id);
                                } else {
                                  _expandedCourseIds.add(course.id);
                                }
                              });
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              child: Row(
                                children: [
                                  Checkbox(
                                    value: isAllSel,
                                    activeColor: const Color(0xFF881337),
                                    onChanged: (v) {
                                      setState(() {
                                        if (v == true) {
                                          _selectedCourseModKeys.addAll(allKeys);
                                        } else {
                                          _selectedCourseModKeys.removeAll(allKeys);
                                        }
                                      });
                                    },
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(course.title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                                        Text("${course.grade} • $selCount از ${allKeys.length} انتخاب‌شده", style: const TextStyle(fontSize: 11, color: Colors.grey)),
                                      ],
                                    ),
                                  ),
                                  Icon(isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: Colors.grey),
                                ],
                              ),
                            ),
                          ),
                          if (isExpanded)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: course.modules.map((spec) {
                                  final k = '${course.id}::${spec.key}';
                                  final sel = _selectedCourseModKeys.contains(k);
                                  return FilterChip(
                                    selected: sel,
                                    selectedColor: const Color(0xFF881337),
                                    label: Text(
                                      spec.shortNum == 'جامع' ? 'بخش جامع' : 'پودمان ${spec.shortNum}',
                                      style: TextStyle(fontSize: 12, color: sel ? Colors.white : null, fontWeight: FontWeight.bold),
                                    ),
                                    onSelected: (v) {
                                      setState(() {
                                        if (v) {
                                          _selectedCourseModKeys.add(k);
                                        } else {
                                          _selectedCourseModKeys.remove(k);
                                        }
                                      });
                                    },
                                  );
                                }).toList(),
                              ),
                            ),
                        ],
                      ),
                    );
                  }),

                  const SizedBox(height: 14),
                  const Text("۲. سطح دشواری سوالات:", style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['همه', 'ساده', 'متوسط', 'چالشی'].map((lvl) {
                      final isSel = _selectedLevel == lvl;
                      return ChoiceChip(
                        selected: isSel,
                        selectedColor: const Color(0xFF881337),
                        label: Text(lvl, style: TextStyle(color: isSel ? Colors.white : null)),
                        onSelected: (_) => setState(() => _selectedLevel = lvl),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("۳. تعداد سوالات (سقف ۵۰ سوال):", style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold)),
                      Text(
                        poolSize > 0 ? "$effectiveCount سوال (زمان: $effectiveCount دقیقه)" : "ابتدا پودمان انتخاب کنید",
                        style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 12.5),
                      ),
                    ],
                  ),
                  Slider(
                    value: effectiveCount.toDouble(),
                    min: 1,
                    max: maxAllowed.toDouble(),
                    divisions: maxAllowed > 1 ? maxAllowed - 1 : 1,
                    activeColor: const Color(0xFF881337),
                    onChanged: poolSize > 0 ? (v) => setState(() => _requestedCount = v.round()) : null,
                  ),
                  Wrap(
                    spacing: 8,
                    children: [10, 20, 30, 50].where((n) => n <= maxAllowed && poolSize > 0).map((n) {
                      return OutlinedButton(
                        onPressed: () => setState(() => _requestedCount = n),
                        child: Text("$n سوال ($n دقیقه)"),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669)),
                      onPressed: poolSize > 0 ? _startCustomExam : null,
                      icon: const Icon(Icons.play_arrow_rounded, color: Colors.white),
                      label: Text(
                        poolSize > 0
                            ? "شروع آزمون زمان‌دار ($effectiveCount سوال • $effectiveCount دقیقه)"
                            : "ابتدا حداقل یک پودمان دارای سوال انتخاب کنید",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
