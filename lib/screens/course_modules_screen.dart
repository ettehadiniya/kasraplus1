import 'package:flutter/material.dart';
import '../core/curriculum_data.dart';
import '../core/progress_service.dart';
import '../models/content_models.dart';
import 'classified_practice_screen.dart';
import 'leitner_flashcards_module.dart';
import 'notes_module.dart';
import 'descriptive_module.dart';
import 'audio_player_module.dart';
import 'ebbinghaus_review_screen.dart';

class CourseModulesScreen extends StatefulWidget {
  final CourseInfo course;
  final bool isPackUnlocked;
  final List<ExamQuestion> allQuestions;
  final List<DescriptiveQuestion> allDescriptive;
  final List<SmartFlashcard> allFlashcards;
  final List<GoldenNote> allNotes;
  final List<Map<String, dynamic>> allAudios;
  final Future<void> Function() onUnlockPack;
  final Future<void> Function() onImportUpdate;
  final VoidCallback onProgressChanged;

  const CourseModulesScreen({
    super.key,
    required this.course,
    required this.isPackUnlocked,
    required this.allQuestions,
    required this.allDescriptive,
    required this.allFlashcards,
    required this.allNotes,
    required this.allAudios,
    required this.onUnlockPack,
    required this.onImportUpdate,
    required this.onProgressChanged,
  });

  @override
  State<CourseModulesScreen> createState() => _CourseModulesScreenState();
}

class _CourseModulesScreenState extends State<CourseModulesScreen> {
  double _coursePercent = 0.0;
  Map<String, double> _modulePercents = {};

  late final List<ExamQuestion> _courseQuestions;
  late final List<DescriptiveQuestion> _courseDesc;
  late final List<SmartFlashcard> _courseCards;
  late final List<GoldenNote> _courseNotes;
  late final List<Map<String, dynamic>> _courseAudios;

  final Map<String, List<ExamQuestion>> _modQuestionsMap = {};
  final Map<String, List<DescriptiveQuestion>> _modDescMap = {};
  final Map<String, List<SmartFlashcard>> _modCardsMap = {};
  final Map<String, List<GoldenNote>> _modNotesMap = {};
  final Map<String, List<Map<String, dynamic>>> _modAudiosMap = {};

  @override
  void initState() {
    super.initState();
    final c = widget.course;
    _courseQuestions = widget.allQuestions.where((q) => CurriculumData.matchesCourse(q.bookName, c)).toList();
    _courseDesc = widget.allDescriptive.where((d) => CurriculumData.matchesCourse(d.bookName, c)).toList();
    _courseCards = widget.allFlashcards.where((fc) => CurriculumData.matchesCourse(fc.bookName, c)).toList();
    _courseNotes = widget.allNotes.where((n) => CurriculumData.matchesCourse(n.bookName, c)).toList();
    _courseAudios = widget.allAudios.where((a) => CurriculumData.matchesCourse(a['نام کتاب']?.toString() ?? '', c)).toList();

    for (final spec in c.modules) {
      _modQuestionsMap[spec.key] = _courseQuestions.where((q) => CurriculumData.matchesModuleSpec(q.bookName, q.moduleNumber, spec)).toList();
      _modDescMap[spec.key] = _courseDesc.where((d) => CurriculumData.matchesModuleSpec(d.bookName, d.moduleNumber, spec)).toList();
      _modCardsMap[spec.key] = _courseCards.where((fc) => CurriculumData.matchesModuleSpec(fc.bookName, fc.moduleNumber, spec)).toList();
      _modNotesMap[spec.key] = _courseNotes.where((n) => CurriculumData.matchesModuleSpec(n.bookName, n.moduleNumber, spec)).toList();
      _modAudiosMap[spec.key] = _courseAudios.where((a) => CurriculumData.matchesModuleSpec(a['نام کتاب']?.toString() ?? '', a['پودمان']?.toString() ?? '', spec)).toList();
    }
    _recomputeProgress();
  }

  Future<void> _recomputeProgress() async {
    final c = widget.course;
    final overall = await ProgressService.computeSliceProgressPercent(
      questions: _courseQuestions,
      flashcards: _courseCards,
      notes: _courseNotes,
      descriptive: _courseDesc,
    );

    final Map<String, double> modMap = {};
    for (final spec in c.modules) {
      modMap[spec.key] = await ProgressService.computeSliceProgressPercent(
        questions: _modQuestionsMap[spec.key] ?? const [],
        flashcards: _modCardsMap[spec.key] ?? const [],
        notes: _modNotesMap[spec.key] ?? const [],
        descriptive: _modDescMap[spec.key] ?? const [],
      );
    }

    if (mounted) {
      setState(() {
        _coursePercent = overall;
        _modulePercents = modMap;
      });
    }
  }

  // بدون بازمحاسبه سنگین روی هر لمس؛ محاسبه مجدد هنگام بازگشت از صفحه انجام می‌شود
  void _onChildChanged() {}

  @override
  Widget build(BuildContext context) {
    final course = widget.course;
    final isPackUnlocked = widget.isPackUnlocked;

    final courseQuestions = _courseQuestions;
    final courseDesc = _courseDesc;
    final courseCards = _courseCards;
    final courseNotes = _courseNotes;
    final courseAudios = _courseAudios;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(course.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            Text("${course.grade} | ${CurriculumData.packTitles[course.packId] ?? ''}", style: const TextStyle(fontSize: 10.5, color: Colors.amber)),
          ],
        ),
        actions: [
          if (!isPackUnlocked)
            TextButton.icon(
              onPressed: () async {
                await widget.onUnlockPack();
                if (context.mounted) Navigator.pop(context);
              },
              icon: const Icon(Icons.lock_open_rounded, color: Colors.amber, size: 18),
              label: const Text("فعال‌سازی", style: TextStyle(color: Colors.amber, fontSize: 12)),
            )
          else
            IconButton(
              tooltip: "بارگذاری فایل جامع (.konkor)",
              onPressed: () async {
                await widget.onImportUpdate();
                if (context.mounted) Navigator.pop(context);
              },
              icon: const Icon(Icons.add_circle_outline, color: Colors.greenAccent),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // هدر پیشرفت کلی درس با نمودار دایره‌ای کوچک
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: course.accentColor.withOpacity(0.6), width: 1.4),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 60,
                      height: 60,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CircularProgressIndicator(
                            value: (_coursePercent / 100.0).clamp(0.0, 1.0),
                            strokeWidth: 6,
                            backgroundColor: course.accentColor.withOpacity(0.18),
                            valueColor: AlwaysStoppedAnimation<Color>(course.accentColor),
                          ),
                          Center(
                            child: Text(
                              "${_coursePercent.round()}٪",
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: course.accentColor),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("پیشرفت کلی درس ${course.title}", style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          Text(
                            "${courseQuestions.length} تست • ${courseNotes.length} خلاصه • ${courseCards.length} کارت لایتنر • ${courseAudios.length} صوت",
                            style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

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
                      Expanded(
                        child: Text(
                          "این درس در «${CurriculumData.packTitles[course.packId]}» قرار دارد. برای باز کردن تمام پودمان‌های این پایه، ابتدا لایسنس آن را فعال کرده و سپس فایل جامع (.konkor) آن را بارگذاری کنید.",
                          style: const TextStyle(fontSize: 12.5, height: 1.6),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
                        onPressed: () async {
                          await widget.onUnlockPack();
                          if (context.mounted) Navigator.pop(context);
                        },
                        child: const Text("فعال‌سازی پایه"),
                      ),
                    ],
                  ),
                ),

              ...course.modules.map((spec) {
                final modQuestions = _modQuestionsMap[spec.key] ?? const <ExamQuestion>[];
                final modDesc = _modDescMap[spec.key] ?? const <DescriptiveQuestion>[];
                final modCards = _modCardsMap[spec.key] ?? const <SmartFlashcard>[];
                final modNotes = _modNotesMap[spec.key] ?? const <GoldenNote>[];
                final modAudios = _modAudiosMap[spec.key] ?? const <Map<String, dynamic>>[];

                final bool hasContent = isPackUnlocked && (modQuestions.isNotEmpty || modDesc.isNotEmpty || modCards.isNotEmpty || modNotes.isNotEmpty || modAudios.isNotEmpty);
                final modPct = _modulePercents[spec.key] ?? 0.0;

                return Card(
                  margin: const EdgeInsets.only(bottom: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: hasContent ? course.accentColor.withOpacity(0.8) : Colors.grey.withOpacity(0.25), width: 1.5),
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
                                    radius: 19,
                                    backgroundColor: hasContent ? course.accentColor : Colors.grey.withOpacity(0.28),
                                    child: Text("${spec.number}", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text("${spec.label}: ${spec.title}", style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 3),
                                        Text(
                                          hasContent
                                              ? "${modQuestions.length} تست • ${modDesc.length} تشریحی • ${modNotes.length} خلاصه • ${modCards.length} کارت • ${modAudios.length} صوت"
                                              : (isPackUnlocked
                                                  ? "بسته این پایه باز است؛ فایل جامع (.konkor) آن را بارگذاری کنید"
                                                  : "قفل (نیاز به فعال‌سازی ${CurriculumData.packTitles[course.packId]})"),
                                          style: TextStyle(fontSize: 11.5, color: hasContent ? Colors.amber : Colors.grey),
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

                        // نوار پیشرفت درصدی هر پودمان
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text("پیشرفت پودمان:", style: TextStyle(fontSize: 11, color: Colors.grey)),
                            Text("${modPct.round()}٪", style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: course.accentColor)),
                          ],
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: (modPct / 100.0).clamp(0.0, 1.0),
                            minHeight: 7,
                            backgroundColor: Colors.grey.withOpacity(0.2),
                            valueColor: AlwaysStoppedAnimation<Color>(course.accentColor),
                          ),
                        ),

                        const SizedBox(height: 14),
                        if (hasContent)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (modNotes.isNotEmpty)
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD97706)),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => Scaffold(
                                          appBar: AppBar(title: Text("خلاصه ${spec.title}", style: const TextStyle(fontSize: 14))),
                                          body: NotesModule(notes: modNotes, onProgressChanged: _onChildChanged),
                                        ),
                                      ),
                                    ).then((_) => _recomputeProgress());
                                  },
                                  icon: const Icon(Icons.auto_stories_rounded, size: 17, color: Colors.white),
                                  label: const Text("خلاصه و نکات طلایی", style: TextStyle(color: Colors.white, fontSize: 12)),
                                ),
                              if (modNotes.isNotEmpty)
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E)),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => EbbinghausReviewScreen(
                                          allNotes: modNotes,
                                          filterBookName: modNotes.first.bookName,
                                          filterModuleNumber: modNotes.first.moduleNumber,
                                          onProgressChanged: _onChildChanged,
                                        ),
                                      ),
                                    ).then((_) => _recomputeProgress());
                                  },
                                  icon: const Icon(Icons.event_repeat_rounded, size: 17, color: Colors.white),
                                  label: const Text("جدول مرور ابینگهاوس", style: TextStyle(color: Colors.white, fontSize: 12)),
                                ),
                              if (modDesc.isNotEmpty)
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4F46E5)),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => Scaffold(
                                          appBar: AppBar(title: Text("تشریحی امتحانی: ${spec.title}", style: const TextStyle(fontSize: 14))),
                                          body: DescriptiveModule(items: modDesc, onProgressChanged: _onChildChanged),
                                        ),
                                      ),
                                    ).then((_) => _recomputeProgress());
                                  },
                                  icon: const Icon(Icons.edit_document, size: 17, color: Colors.white),
                                  label: const Text("تشریحی امتحانی", style: TextStyle(color: Colors.white, fontSize: 12)),
                                ),
                              if (modQuestions.isNotEmpty)
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF881337)),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ClassifiedPracticeScreen(
                                          title: '${course.title} - ${spec.label}',
                                          questions: modQuestions,
                                          onProgressChanged: _onChildChanged,
                                        ),
                                      ),
                                    ).then((_) => _recomputeProgress());
                                  },
                                  icon: const Icon(Icons.fact_check_rounded, size: 17, color: Colors.white),
                                  label: const Text("تست‌های طبقه‌بندی‌شده", style: TextStyle(color: Colors.white, fontSize: 12)),
                                ),
                              if (modCards.isNotEmpty)
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669)),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => Scaffold(
                                          appBar: AppBar(title: Text("لایتنر: ${spec.title}", style: const TextStyle(fontSize: 14))),
                                          body: LeitnerFlashcardsModule(
                                            flashcards: modCards,
                                            initialCategory: course.isEnglish ? 'لغات زبان' : 'همه',
                                            onProgressChanged: _onChildChanged,
                                          ),
                                        ),
                                      ),
                                    ).then((_) => _recomputeProgress());
                                  },
                                  icon: const Icon(Icons.style_rounded, size: 17, color: Colors.white),
                                  label: Text(course.isEnglish ? "لایتنر لغات زبان" : "فلش‌کارت لایتنر", style: const TextStyle(color: Colors.white, fontSize: 12)),
                                ),
                              if (modAudios.isNotEmpty)
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7)),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => Scaffold(
                                          appBar: AppBar(title: Text("پادکست: ${spec.title}", style: const TextStyle(fontSize: 14))),
                                          body: AudioPlayerModule(audios: modAudios),
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.headphones_rounded, size: 17, color: Colors.white),
                                  label: const Text("پادکست صوتی", style: TextStyle(color: Colors.white, fontSize: 12)),
                                ),
                            ],
                          )
                        else
                          Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.amber)),
                              onPressed: () async {
                                if (!isPackUnlocked) {
                                  await widget.onUnlockPack();
                                } else {
                                  await widget.onImportUpdate();
                                }
                                if (context.mounted) Navigator.pop(context);
                              },
                              icon: Icon(isPackUnlocked ? Icons.upload_file : Icons.lock_open_rounded, size: 16, color: Colors.amber),
                              label: Text(
                                isPackUnlocked ? "بارگذاری فایل جامع (.konkor)" : "فعال‌سازی و بارگذاری پایه",
                                style: const TextStyle(color: Colors.amber, fontSize: 11.5),
                              ),
                            ),
                          ),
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
