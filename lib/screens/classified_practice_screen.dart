import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/progress_service.dart';
import '../models/content_models.dart';

class ClassifiedPracticeScreen extends StatefulWidget {
  final String title;
  final List<ExamQuestion> questions;
  final VoidCallback? onProgressChanged;

  const ClassifiedPracticeScreen({
    super.key,
    required this.title,
    required this.questions,
    this.onProgressChanged,
  });

  @override
  State<ClassifiedPracticeScreen> createState() => _ClassifiedPracticeScreenState();
}

class _ClassifiedPracticeScreenState extends State<ClassifiedPracticeScreen> {
  Set<String> _answeredCodes = {};
  bool _loadingAnswered = true;

  int? _selectedCount; // null = showing count selection screen
  List<ExamQuestion> _activeQuestions = [];
  int _currentIndex = 0;

  int? _selectedOption;
  bool _isCorrectAnswered = false;
  bool _hasWrongAttempt = false;
  bool _showExplanation = false;
  int _correctTotal = 0;
  int _wrongTotal = 0;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _loadAnsweredCodes();
  }

  Future<void> _loadAnsweredCodes() async {
    final answers = await ProgressService.loadAllQuizAnswers(widget.questions);
    if (mounted) {
      setState(() {
        _answeredCodes = answers.keys.toSet();
        _loadingAnswered = false;
      });
    }
  }

  List<ExamQuestion> get _unansweredQuestions {
    return widget.questions.where((q) => !_answeredCodes.contains(q.code)).toList();
  }

  void _startWithCount(int count, {bool reviewAll = false}) {
    final pool = reviewAll
        ? List<ExamQuestion>.from(widget.questions)
        : List<ExamQuestion>.from(_unansweredQuestions);

    if (pool.isEmpty) {
      pool.addAll(widget.questions);
    }

    // انتخاب تصادفی بدون تکرار از بین تست‌های کارنشده
    pool.shuffle(math.Random());
    final takeCount = count >= pool.length ? pool.length : count;
    final list = pool.take(takeCount).toList();

    setState(() {
      _selectedCount = takeCount;
      _activeQuestions = list;
      _currentIndex = 0;
      _selectedOption = null;
      _isCorrectAnswered = false;
      _hasWrongAttempt = false;
      _showExplanation = false;
      _correctTotal = 0;
      _wrongTotal = 0;
      _finished = false;
    });
  }

  Future<void> _confirmResetModuleTests() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.restart_alt_rounded, color: Colors.amber),
            SizedBox(width: 8),
            Text("ریست تست‌های این پودمان", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Text(
          "آیا مطمئن هستید که می‌خواهید سابقه پاسخ‌دهی تست‌های همین پودمان را پاک کنید تا دوباره همه تست‌ها به عنوان جدید نمایش داده شوند؟",
          style: TextStyle(fontSize: 13.5, height: 1.6),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("انصراف")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("بله، ریست شود"),
          ),
        ],
      ),
    );

    if (ok == true) {
      final prefs = await SharedPreferences.getInstance();
      for (final q in widget.questions) {
        await prefs.remove('quiz_ans_${q.code}');
        await prefs.remove('quiz_ok_${q.code}');
      }
      widget.onProgressChanged?.call();
      if (mounted) {
        setState(() {
          _answeredCodes.clear();
          _selectedCount = null;
          _finished = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("تست‌های این پودمان ریست شدند؛ تمام سوالات آماده تمرین مجدد هستند."),
            backgroundColor: Color(0xFF059669),
          ),
        );
      }
    }
  }

  Future<void> _handleOptionTap(int optIdx) async {
    if (_isCorrectAnswered) return;
    final q = _activeQuestions[_currentIndex];
    final isRight = optIdx == q.correctIndex;

    await ProgressService.saveQuizAnswer(q.code, optIdx, isRight);
    widget.onProgressChanged?.call();

    setState(() {
      _answeredCodes.add(q.code);
      _selectedOption = optIdx;
      if (isRight) {
        _isCorrectAnswered = true;
        _showExplanation = true;
        if (!_hasWrongAttempt) _correctTotal++;
      } else {
        if (!_hasWrongAttempt) _wrongTotal++;
        _hasWrongAttempt = true;
      }
    });
  }

  void _nextQuestion() {
    if (_currentIndex + 1 >= _activeQuestions.length) {
      setState(() => _finished = true);
    } else {
      setState(() {
        _currentIndex++;
        _selectedOption = null;
        _isCorrectAnswered = false;
        _hasWrongAttempt = false;
        _showExplanation = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text("تست‌های طبقه‌بندی‌شده: ${widget.title}", style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: widget.questions.isEmpty
              ? const Center(child: Text("هنوز تستی برای این پودمان ثبت نشده است."))
              : _loadingAnswered
                  ? const Center(child: CircularProgressIndicator(color: Colors.amber))
                  : (_selectedCount == null
                      ? _buildCountSelector(isDark)
                      : (_finished ? _buildSummary(isDark) : _buildQuestionView(isDark))),
        ),
      ),
    );
  }

  Widget _buildCountSelector(bool isDark) {
    final total = widget.questions.length;
    final remaining = _unansweredQuestions.length;
    final answered = (total - remaining).clamp(0, total);
    final pct = total == 0 ? 0.0 : answered / total;

    Widget countBtn(String label, int count, Color accent) {
      final actual = count >= remaining ? remaining : count;
      return InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _startWithCount(actual, reviewAll: false),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
          decoration: BoxDecoration(
            color: accent.withOpacity(isDark ? 0.18 : 0.10),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent.withOpacity(0.65), width: 1.4),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.shuffle_rounded, color: accent, size: 26),
              const SizedBox(height: 8),
              Text(label, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 4),
              Text("($actual سوال جدید)", style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.amber.withOpacity(0.45)),
            ),
            child: Column(
              children: [
                const Icon(Icons.school_rounded, color: Colors.amber, size: 36),
                const SizedBox(height: 8),
                const Text("تست‌های طبقه‌بندی‌شده آموزشی (تصادفی بدون تکرار)", textAlign: TextAlign.center, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  "کل تست‌ها: $total  •  پاسخ‌داده‌شده: $answered  •  باقی‌مانده: $remaining",
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12.5, color: Colors.amber, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: pct,
                    minHeight: 7,
                    backgroundColor: Colors.grey.withOpacity(0.22),
                    valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF10B981)),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  "تست‌هایی که پاسخ می‌دهید به‌طور خودکار از دورهای بعدی حذف می‌شوند تا تمام سوالات این پودمان را بدون تکرار کار کنید.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, color: Colors.grey, height: 1.6),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          if (remaining > 0) ...[
            const Text("تعداد تست‌های جدید (تصادفی) را انتخاب کنید:", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.35,
              children: [
                countBtn("۱۰ تست جدید", 10, const Color(0xFF10B981)),
                countBtn("۲۰ تست جدید", 20, const Color(0xFF3B82F6)),
                countBtn("۳۰ تست جدید", 30, const Color(0xFFF59E0B)),
                countBtn("همه باقی‌مانده", remaining, const Color(0xFFBE123C)),
              ],
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFF059669).withOpacity(0.16),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF10B981), width: 1.4),
              ),
              child: Column(
                children: [
                  const Icon(Icons.verified_rounded, color: Color(0xFF10B981), size: 42),
                  const SizedBox(height: 8),
                  Text(
                    "تبریک! تمام $total تست این پودمان را کار کرده‌اید.",
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: Color(0xFF10B981)),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    "می‌توانید همه تست‌ها را به‌صورت تصادفی مرور کنید یا سابقه همین پودمان را ریست کنید.",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.grey, height: 1.6),
                  ),
                ],
              ),
            ),
          ],

          if (answered > 0) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: const BorderSide(color: Colors.amber),
                    ),
                    onPressed: () => _startWithCount(total, reviewAll: true),
                    icon: const Icon(Icons.replay_rounded, color: Colors.amber, size: 18),
                    label: const Text("مرور همه (تصادفی)", style: TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: const BorderSide(color: Colors.redAccent),
                    ),
                    onPressed: _confirmResetModuleTests,
                    icon: const Icon(Icons.restart_alt_rounded, color: Colors.redAccent, size: 18),
                    label: const Text("ریست این پودمان", style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuestionView(bool isDark) {
    final q = _activeQuestions[_currentIndex];
    final progress = (_currentIndex + 1) / _activeQuestions.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("سوال ${_currentIndex + 1} از ${_activeQuestions.length}", style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.amber)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.amber.withOpacity(0.16), borderRadius: BorderRadius.circular(10)),
                child: Text("سطح: ${q.level}", style: const TextStyle(fontSize: 11.5, color: Colors.amber, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: Colors.grey.withOpacity(0.22),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF10B981)),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: Colors.amber.withOpacity(0.45)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Text(q.questionText, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, height: 1.8)),
            ),
          ),
          const SizedBox(height: 12),

          ...List.generate(4, (i) {
            final isChosen = _selectedOption == i;
            Color borderColor = Colors.grey.withOpacity(0.32);
            Color? bgColor;

            if (isChosen) {
              if (i == q.correctIndex) {
                borderColor = const Color(0xFF10B981);
                bgColor = const Color(0xFF10B981).withOpacity(0.18);
              } else {
                borderColor = Colors.redAccent;
                bgColor = Colors.redAccent.withOpacity(0.16);
              }
            } else if (_showExplanation && i == q.correctIndex) {
              borderColor = const Color(0xFF10B981);
              bgColor = const Color(0xFF10B981).withOpacity(0.14);
            }

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _handleOptionTap(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  decoration: BoxDecoration(
                    color: bgColor ?? Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor, width: isChosen ? 1.8 : 1.1),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 13,
                        backgroundColor: borderColor.withOpacity(0.25),
                        child: Text("${i + 1}", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(q.options[i], style: const TextStyle(fontSize: 13.5, height: 1.6))),
                    ],
                  ),
                ),
              ),
            );
          }),

          // پیام بازخورد آنی آموزشی
          if (_isCorrectAnswered)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF059669).withOpacity(0.18),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF10B981), width: 1.4),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 24),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text("عالیه! درست بود", style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: Color(0xFF10B981))),
                  ),
                ],
              ),
            )
          else if (_hasWrongAttempt)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.redAccent.withOpacity(0.15),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.redAccent, width: 1.4),
              ),
              child: Row(
                children: [
                  const Icon(Icons.cancel_rounded, color: Colors.redAccent, size: 24),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text("اشتباه بود! دوباره تلاش کن", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.redAccent)),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _showExplanation = true),
                    child: const Text("نمایش پاسخ", style: TextStyle(color: Colors.amber, fontSize: 12)),
                  ),
                ],
              ),
            ),

          if (_showExplanation) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.amber.withOpacity(0.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("پاسخنامه تشریحی:", style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.amber)),
                  const SizedBox(height: 6),
                  Text(q.explanation.isNotEmpty ? q.explanation : "گزینه ${q.correctIndex + 1} پاسخ صحیح است.", style: const TextStyle(fontSize: 13, height: 1.75)),
                  if (q.testTrap.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text("تله تستی: ${q.testTrap}", style: const TextStyle(fontSize: 12.5, color: Colors.orangeAccent, height: 1.6)),
                  ],
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E3A8A),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _nextQuestion,
            icon: Icon(_currentIndex + 1 >= _activeQuestions.length ? Icons.flag_rounded : Icons.arrow_back_rounded),
            label: Text(_currentIndex + 1 >= _activeQuestions.length ? "پایان تمرین و مشاهده نتیجه" : "سوال بعدی", style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildSummary(bool isDark) {
    final pct = _activeQuestions.isEmpty ? 0 : ((_correctTotal / _activeQuestions.length) * 100).round();
    final remaining = _unansweredQuestions.length;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.emoji_events_rounded, color: Colors.amber, size: 62),
          const SizedBox(height: 12),
          const Text("تمرین طبقه‌بندی‌شده به پایان رسید!", style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Text(
            "تعداد سوالات: ${_activeQuestions.length}  •  پاسخ درست در تلاش اول: $_correctTotal  •  دقت: $pct٪",
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13.5, color: Colors.amber, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            remaining > 0
                ? "تست‌های باقی‌مانده و کارنشده در این پودمان: $remaining تست"
                : "تبریک! تمام تست‌های این پودمان را به پایان رساندید.",
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF10B981), fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() => _selectedCount = null),
                  child: Text(remaining > 0 ? "ادامه تست‌های جدید" : "انتخاب مجدد"),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
                  onPressed: () => Navigator.pop(context),
                  child: const Text("بازگشت به درس"),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
