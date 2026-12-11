import 'package:flutter/material.dart';
import '../models/content_models.dart';
import '../services/study_planner_service.dart';

class EbbinghausReviewScreen extends StatefulWidget {
  final List<GoldenNote> allNotes;
  final String? filterBookName;
  final String? filterModuleNumber;
  final VoidCallback? onProgressChanged;

  const EbbinghausReviewScreen({
    super.key,
    required this.allNotes,
    this.filterBookName,
    this.filterModuleNumber,
    this.onProgressChanged,
  });

  @override
  State<EbbinghausReviewScreen> createState() => _EbbinghausReviewScreenState();
}

class _EbbinghausReviewScreenState extends State<EbbinghausReviewScreen> {
  Map<String, EbbinghausNoteItem> _reviewMap = {};
  bool _loading = true;
  String _tab = 'due'; // 'due' | 'all'

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final map = await StudyPlannerService.loadEbbinghausMap();
    if (mounted) {
      setState(() {
        _reviewMap = map;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final items = _reviewMap.values.where((item) {
      if (widget.filterBookName != null && widget.filterBookName!.isNotEmpty) {
        if (item.bookName.trim() != widget.filterBookName!.trim()) return false;
      }
      if (widget.filterModuleNumber != null && widget.filterModuleNumber!.isNotEmpty) {
        if (item.moduleNumber.trim() != widget.filterModuleNumber!.trim()) return false;
      }
      if (_tab == 'due') return item.isDue(nowMs);
      return true;
    }).toList()
      ..sort((a, b) => a.nextReviewAtMs.compareTo(b.nextReviewAtMs));

    final totalDue = _reviewMap.values.where((e) => e.isDue(nowMs)).length;

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("جدول مرور ابینگهاوس (ضد فراموشی)", style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold)),
            Text("مرور ۲۴ ساعت، ۷ روز، ۱ ماه و ۴ ماه پس از مطالعه", style: TextStyle(fontSize: 10.5, color: Colors.amber)),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Colors.amber))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      ChoiceChip(
                        selected: _tab == 'due',
                        selectedColor: const Color(0xFF881337),
                        label: Text("مرورهای سررسیدشده ($totalDue)", style: TextStyle(color: _tab == 'due' ? Colors.white : null, fontSize: 12)),
                        onSelected: (_) => setState(() => _tab = 'due'),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        selected: _tab == 'all',
                        selectedColor: const Color(0xFF1E3A8A),
                        label: Text("کل جدول زمان‌بندی (${_reviewMap.length})", style: TextStyle(color: _tab == 'all' ? Colors.white : null, fontSize: 12)),
                        onSelected: (_) => setState(() => _tab = 'all'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _tab == 'due'
                                  ? "در حال حاضر هیچ نکته‌ای سررسید مرور نشده است.\nهر درسنامه یا نکته طلایی را که در پودمان‌ها مطالعه و ثبت کنید، به‌طور خودکار وارد جدول مرور ۱، ۷، ۳۰ و ۱۲۰ روزه می‌شود."
                                  : "هنوز مطلبی وارد جدول مرور نشده است. وارد خلاصه و نکات طلایی پودمان‌ها شوید و دکمه «ثبت مطالعه» را بزنید.",
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 13.5, color: Colors.grey, height: 1.7),
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: items.length,
                          itemBuilder: (_, idx) {
                            final item = items[idx];
                            final due = item.isDue(nowMs);
                            final noteMatch = widget.allNotes.where((n) => n.code == item.noteCode).toList();
                            final fullContent = noteMatch.isNotEmpty ? noteMatch.first.content : '';

                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(
                                  color: due ? Colors.amber : Colors.greenAccent.withOpacity(0.45),
                                  width: due ? 1.6 : 1.1,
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
                                        Expanded(
                                          child: Text(
                                            "${item.bookName}${item.moduleNumber.isNotEmpty ? ' • پودمان ${item.moduleNumber}' : ''}",
                                            style: const TextStyle(fontSize: 11.5, color: Colors.amber, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: due ? Colors.amber.withOpacity(0.2) : Colors.green.withOpacity(0.18),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            due ? "آماده مرور" : "تاریخ مرور: ${StudyPlannerService.formatJalaliFromMs(item.nextReviewAtMs)}",
                                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: due ? Colors.amber : Colors.greenAccent),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(item.title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 4),
                                    Text("مرحله فعلی: ${item.stageLabel}", style: const TextStyle(fontSize: 12, color: Colors.lightBlueAccent)),
                                    if (fullContent.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        fullContent,
                                        maxLines: 5,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12.5, height: 1.6, color: Colors.white70),
                                      ),
                                    ],
                                    if (item.stageIndex < 4) ...[
                                      const SizedBox(height: 12),
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(0xFF059669),
                                            foregroundColor: Colors.white,
                                          ),
                                          onPressed: () async {
                                            await StudyPlannerService.completeEbbinghausReviewStep(item.noteCode);
                                            await _load();
                                            widget.onProgressChanged?.call();
                                            if (mounted) {
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                const SnackBar(content: Text("مرور ثبت شد و زمان مرور بعدی طبق منحنی ابینگهاوس تنظیم گردید.")),
                                              );
                                            }
                                          },
                                          icon: const Icon(Icons.check_circle_rounded, size: 17),
                                          label: const Text("مرور انجام شد (انتقال به مرحله بعد)", style: TextStyle(fontSize: 12)),
                                        ),
                                      ),
                                    ],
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
