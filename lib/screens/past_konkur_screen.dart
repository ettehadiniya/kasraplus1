import 'package:flutter/material.dart';
import '../core/curriculum_data.dart';
import '../core/support_dialog.dart';
import '../models/content_models.dart';
import 'quiz_module.dart';

class PastKonkurScreen extends StatelessWidget {
  final CourseInfo course;
  final bool isPackUnlocked;
  final List<ExamQuestion> allQuestions;
  final Future<void> Function() onUnlockPack;
  final Future<void> Function() onImportUpdate;
  final VoidCallback onProgressChanged;

  const PastKonkurScreen({
    super.key,
    required this.course,
    required this.isPackUnlocked,
    required this.allQuestions,
    required this.onUnlockPack,
    required this.onImportUpdate,
    required this.onProgressChanged,
  });

  @override
  Widget build(BuildContext context) {
    final konkurQuestions = allQuestions
        .where((q) => CurriculumData.matchesCourse(q.bookName, course))
        .toList();

    // گروه‌بندی آزمون‌ها: کنکورهای ۱۴۰۵ تا ۱۴۰۰ و ۵ کنکور آزمایشی
    final Map<String, List<ExamQuestion>> grouped = {};
    for (final y in CurriculumData.defaultKonkurYears) {
      grouped['کنکور سال ${CurriculumData.toFaDigits(y)}'] = [];
    }
    for (final mockName in CurriculumData.defaultMockExams) {
      grouped[mockName] = [];
    }
    for (final q in konkurQuestions) {
      final label = CurriculumData.extractSimulatorLabel(q.moduleNumber, q.bookName);
      grouped.putIfAbsent(label, () => []).add(q);
    }

    final examEntries = grouped.entries.toList();

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("شبیه‌ساز کنکور و آزمون‌های آزمایشی", style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold)),
            Text("آزمون زمان‌دار با نمایش درصد و پاسخنامه پس از اتمام", style: TextStyle(fontSize: 10.5, color: Colors.amber)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: "ارتباط با پشتیبانی",
            onPressed: () => showSupportDialog(context),
            icon: const Icon(Icons.support_agent_rounded, color: Colors.amber),
          ),
          IconButton(
            tooltip: isPackUnlocked ? "بارگذاری فایل شبیه‌ساز (.konkor)" : "فعال‌سازی بسته شبیه‌ساز",
            onPressed: () async {
              if (!isPackUnlocked) {
                await onUnlockPack();
              } else {
                await onImportUpdate();
              }
              if (context.mounted) Navigator.pop(context);
            },
            icon: Icon(isPackUnlocked ? Icons.add_circle_outline : Icons.lock_open_rounded, color: Colors.greenAccent),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (!isPackUnlocked)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF881337).withOpacity(0.18),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.amber.withOpacity(0.6)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.lock_rounded, color: Colors.amber, size: 28),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          "برای دسترسی به کنکورهای ۱۴۰۵ تا ۱۴۰۰ و کنکورهای آزمایشی شماره ۱ تا ۵، ابتدا لایسنس این بسته را فعال کرده و سپس فایل جامع آن را بارگذاری کنید.",
                          style: TextStyle(fontSize: 12.5, height: 1.6),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
                        onPressed: () async {
                          await onUnlockPack();
                          if (context.mounted) Navigator.pop(context);
                        },
                        child: const Text("فعال‌سازی"),
                      ),
                    ],
                  ),
                ),
              ...examEntries.map((entry) {
                final title = entry.key;
                final examQs = entry.value;
                final bool hasContent = isPackUnlocked && examQs.isNotEmpty;

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: hasContent ? const Color(0xFFD97706) : Colors.grey.withOpacity(0.28),
                      width: hasContent ? 1.6 : 1.0,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 20,
                                    backgroundColor: hasContent ? const Color(0xFFD97706) : Colors.grey.withOpacity(0.25),
                                    child: const Icon(Icons.history_edu_rounded, color: Colors.white, size: 20),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 2),
                                        Text(
                                          hasContent
                                              ? "${examQs.length} سوال • زمان: ${examQs.length} دقیقه (شبیه‌ساز رسمی)"
                                              : (isPackUnlocked
                                                  ? "فایل جامع شبیه‌ساز کنکور (.konkor) را بارگذاری کنید"
                                                  : "قفل (نیاز به فعال‌سازی بسته شبیه‌ساز کنکور)"),
                                          style: TextStyle(fontSize: 12, color: hasContent ? Colors.amber : Colors.grey),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              hasContent ? Icons.check_circle_rounded : Icons.lock_outline_rounded,
                              color: hasContent ? Colors.greenAccent : Colors.grey,
                            ),
                          ],
                        ),
                        if (hasContent) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF881337),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 11),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => Scaffold(
                                      appBar: AppBar(title: Text("شبیه‌ساز: $title", style: const TextStyle(fontSize: 14.5))),
                                      body: QuizModule(
                                        questions: examQs,
                                        directMode: true,
                                        simulatorMode: true,
                                        timedMode: true,
                                        examTitle: 'شبیه‌ساز $title',
                                        onProgressChanged: onProgressChanged,
                                      ),
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.timer_rounded, size: 18),
                              label: Text("شروع شبیه‌ساز زمان‌دار (${examQs.length} سوال • ${examQs.length} دقیقه)", style: const TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
