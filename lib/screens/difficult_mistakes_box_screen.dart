import 'package:flutter/material.dart';
import '../core/progress_service.dart';
import '../models/content_models.dart';
import '../services/study_planner_service.dart';
import 'wrong_answers_screen.dart';

class DifficultMistakesBoxScreen extends StatefulWidget {
  final List<ExamQuestion> allQuestions;
  final List<GoldenNote> allNotes;
  final List<SmartFlashcard> allFlashcards;
  final VoidCallback? onProgressChanged;

  const DifficultMistakesBoxScreen({
    super.key,
    required this.allQuestions,
    required this.allNotes,
    required this.allFlashcards,
    this.onProgressChanged,
  });

  @override
  State<DifficultMistakesBoxScreen> createState() => _DifficultMistakesBoxScreenState();
}

class _DifficultMistakesBoxScreenState extends State<DifficultMistakesBoxScreen> {
  List<ExamQuestion> _wrongQuestions = [];
  List<GoldenNote> _difficultNotes = [];
  List<SmartFlashcard> _difficultCards = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final answers = await ProgressService.loadAllQuizAnswers(widget.allQuestions);
    final diffNoteCodes = await StudyPlannerService.loadDifficultNoteCodes();
    final diffCardCodes = await StudyPlannerService.loadDifficultCardCodes();

    final wrongs = widget.allQuestions.where((q) {
      final a = answers[q.code];
      return a != null && a != q.correctIndex;
    }).toList();

    final dNotes = widget.allNotes.where((n) => diffNoteCodes.contains(n.code)).toList();
    final dCards = widget.allFlashcards.where((c) => diffCardCodes.contains(c.code)).toList();

    if (mounted) {
      setState(() {
        _wrongQuestions = wrongs;
        _difficultNotes = dNotes;
        _difficultCards = dCards;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("باکس اشتباهات و مطالب دشوار", style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold)),
              Text("تمرکز ویژه روی تست‌های غلط، نکات دشوار و کارت‌های چالشی", style: TextStyle(fontSize: 10.5, color: Colors.amber)),
            ],
          ),
          bottom: TabBar(
            indicatorColor: Colors.amber,
            labelColor: Colors.amber,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(text: "تست‌های غلط (${_wrongQuestions.length})"),
              Tab(text: "نکات دشوار (${_difficultNotes.length})"),
              Tab(text: "کارت‌های دشوار (${_difficultCards.length})"),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: Colors.amber))
            : TabBarView(
                children: [
                  // تب ۱: تست‌های اشتباه‌زده
                  WrongAnswersScreen(
                    allQuestions: widget.allQuestions,
                    onProgressChanged: () {
                      _loadAll();
                      widget.onProgressChanged?.call();
                    },
                  ),

                  // تب ۲: مطالب و نکات طلایی دشوار
                  _difficultNotes.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              "هنوز نکته‌ای به عنوان «مطلب دشوار» علامت‌گذاری نشده است.\nدر بخش خلاصه و نکات طلایی هر پودمان، اگر مطلبی نیاز به تمرکز بیشتر دارد دکمه «مطلب دشوار» را بزنید تا اینجا ذخیره شود.",

                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey, height: 1.7),
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _difficultNotes.length,
                          itemBuilder: (_, idx) {
                            final n = _difficultNotes[idx];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(color: Colors.orangeAccent.withOpacity(0.6)),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(child: Text("${n.bookName} • پودمان ${n.moduleNumber}", style: const TextStyle(fontSize: 11.5, color: Colors.amber))),
                                        IconButton(
                                          tooltip: "تسلط یافتم (حذف از باکس دشوار)",
                                          icon: const Icon(Icons.check_circle_outline_rounded, color: Colors.greenAccent),
                                          onPressed: () async {
                                            await StudyPlannerService.toggleDifficultNote(n.code);
                                            await _loadAll();
                                          },
                                        ),
                                      ],
                                    ),
                                    Text(n.title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: Colors.amber)),
                                    const SizedBox(height: 8),
                                    Text(n.content, style: const TextStyle(fontSize: 13.5, height: 1.7)),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),

                  // تب ۳: کارت‌های لایتنر که هنرجو بلد نبوده / دشوار بوده
                  _difficultCards.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              "هنوز کارت دشواری ثبت نشده است.\nهر کارتی که در جعبه لایتنر روی آن «بلد نیستم» بزنید، به‌طور خودکار در این باکس نیز قرار می‌گیرد تا تمرکز بیشتری روی آن بگذارید.",

                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey, height: 1.7),
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _difficultCards.length,
                          itemBuilder: (_, idx) {
                            final c = _difficultCards[idx];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(color: Colors.redAccent.withOpacity(0.5)),
                              ),
                              child: ListTile(
                                title: Text(c.front, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text("پاسخ: ${c.back}\n(${c.bookName} • پودمان ${c.moduleNumber})", style: const TextStyle(fontSize: 12.5, height: 1.5)),

                                ),
                                trailing: IconButton(
                                  tooltip: "حذف از باکس دشوار",
                                  icon: const Icon(Icons.check_circle_outline_rounded, color: Colors.greenAccent),
                                  onPressed: () async {
                                    await StudyPlannerService.setCardDifficult(c.code, false);
                                    await _loadAll();
                                  },
                                ),
                              ),
                            );
                          },
                        ),
                ],
              ),
      ),
    );
  }
}
