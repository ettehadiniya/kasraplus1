import 'package:flutter/material.dart';
import '../core/progress_service.dart';
import '../models/content_models.dart';

class WrongAnswersScreen extends StatefulWidget {
  final List<ExamQuestion> allQuestions;
  final VoidCallback onProgressChanged;
  const WrongAnswersScreen({super.key, required this.allQuestions, required this.onProgressChanged});

  @override
  State<WrongAnswersScreen> createState() => _WrongAnswersScreenState();
}

class _WrongAnswersScreenState extends State<WrongAnswersScreen> {
  List<ExamQuestion> _wrongQuestions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadWrong();
  }

  Future<void> _loadWrong() async {
    final answers = await ProgressService.loadAllQuizAnswers(widget.allQuestions);
    final wrongs = widget.allQuestions.where((q) {
      final ans = answers[q.code];
      return ans != null && ans != q.correctIndex;
    }).toList();
    if (mounted) {
      setState(() {
        _wrongQuestions = wrongs;
        _loading = false;
      });
    }
  }

  Future<void> _retrySelect(ExamQuestion q, int idx) async {
    final ok = idx == q.correctIndex;
    await ProgressService.saveQuizAnswer(q.code, idx, ok);
    widget.onProgressChanged();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok ? "✅ آفرین! پاسخ صحیح ثبت شد و از بانک اشتباهات حذف گردید." : "❌ هنوز اشتباه است؛ پاسخ تشریحی را دوباره مرور کنید."),
          backgroundColor: ok ? Colors.green.shade700 : Colors.red.shade700,
        ),
      );
    }
    await _loadWrong();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("بانک مرور تست‌های اشتباه (${_wrongQuestions.length} سوال)", style: const TextStyle(fontSize: 15))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _wrongQuestions.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_rounded, size: 64, color: Colors.greenAccent),
                      SizedBox(height: 12),
                      Text("تبریک! هیچ تست اشتباه‌زده‌ای باقی نمانده است.", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _wrongQuestions.length,
                  itemBuilder: (context, idx) {
                    final q = _wrongQuestions[idx];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Colors.redAccent.withOpacity(0.5)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("${q.bookName} — پودمان ${q.moduleNumber}", style: const TextStyle(fontSize: 11.5, color: Colors.amber)),
                            const SizedBox(height: 8),
                            Text("${idx + 1}. ${q.questionText}", style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, height: 1.6)),
                            const SizedBox(height: 12),
                            ...List.generate(4, (optIdx) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(alignment: Alignment.centerRight, padding: const EdgeInsets.all(12)),
                                    onPressed: () => _retrySelect(q, optIdx),
                                    child: Text("${optIdx + 1}) ${q.options[optIdx]}", style: const TextStyle(fontSize: 13.5)),
                                  ),
                                ),
                              );
                            }),
                            const Divider(),
                            Text("نکته و پاسخ تشریحی: ${q.explanation}", style: const TextStyle(fontSize: 12.5, color: Colors.green, height: 1.5)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
