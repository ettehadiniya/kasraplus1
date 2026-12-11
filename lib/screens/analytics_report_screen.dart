import 'package:flutter/material.dart';
import '../core/progress_service.dart';
import '../models/content_models.dart';

class AnalyticsReportScreen extends StatefulWidget {
  final List<ExamQuestion> questions;
  final List<Map<String, dynamic>> audios;
  final VoidCallback? onProgressReset;

  const AnalyticsReportScreen({
    super.key,
    required this.questions,
    required this.audios,
    this.onProgressReset,
  });

  @override
  State<AnalyticsReportScreen> createState() => _AnalyticsReportScreenState();
}

class _AnalyticsReportScreenState extends State<AnalyticsReportScreen> {
  List<ModuleReportItem> _reports = [];
  List<ExamHistoryRecord> _history = [];
  bool _loading = true;

  double _technicalPercent = 65;
  double _nonTechnicalPercent = 60;
  double _basicPercent = 55;
  double _generalPercent = 50;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final data = await ProgressService.buildModuleReports(widget.questions);
    final hist = await ProgressService.loadExamHistory();
    if (mounted) {
      setState(() {
        _reports = data;
        _history = hist;
        _loading = false;
      });
    }
  }

  Future<void> _confirmAction(String title, String body, Future<void> Function() action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.amber),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold))),
          ],
        ),
        content: Text(body, style: const TextStyle(fontSize: 13.5, height: 1.6)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("خیر، انصراف")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("بله، مطمئن هستم"),
          ),
        ],
      ),
    );
    if (ok == true) {
      await action();
      await _loadAll();
      widget.onProgressReset?.call();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("✅ عملیات «$title» با موفقیت انجام شد.")),
        );
      }
    }
  }

  Color _statusColor(double konkurPercent, int answered) {
    if (answered == 0) return Colors.grey;
    if (konkurPercent >= 75) return Colors.greenAccent;
    if (konkurPercent >= 50) return Colors.lightBlueAccent;
    if (konkurPercent >= 25) return Colors.amber;
    return Colors.redAccent;
  }

  @override
  Widget build(BuildContext context) {
    final weightedAvg = ((_technicalPercent * 12) + (_nonTechnicalPercent * 3) + (_basicPercent * 6) + (_generalPercent * 3)) / 24;
    final estimatedTaraz = (4500 + (weightedAvg * 52)).round();

    String uniPrediction = "دانشکده‌های ملی مهارت شهرستان‌ها";
    if (estimatedTaraz >= 8200) {
      uniPrediction = "قبولی قطعی: دانشکده فنی شریعتی / انقلاب اسلامی تهران";
    } else if (estimatedTaraz >= 7300) {
      uniPrediction = "شانس بالا: دانشکده‌های ملی مهارت مشهد، اصفهان و شیراز";
    } else if (estimatedTaraz >= 6400) {
      uniPrediction = "قبولی مناسب: دانشکده‌های ملی مهارت مراکز استان‌ها";
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // دکمه‌های مدیریت و ریست با تاییدیه
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.redAccent)),
                onPressed: () => _confirmAction(
                  "ریست کردن تست‌ها",
                  "آیا مطمئن هستید که می‌خواهید تمام سوابق پاسخ‌دهی تست‌ها را پاک کنید؟",
                  ProgressService.resetAllTests,
                ),
                icon: const Icon(Icons.restart_alt_rounded, color: Colors.redAccent, size: 18),
                label: const Text("ریست تست‌ها", style: TextStyle(color: Colors.redAccent, fontSize: 12)),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.amber)),
                onPressed: () => _confirmAction(
                  "ریست جعبه لایتنر",
                  "آیا مطمئن هستید که می‌خواهید تمام کارت‌های جعبه لایتنر را به خانه ۱ برگردانید؟",
                  ProgressService.resetAllLeitner,
                ),
                icon: const Icon(Icons.style_rounded, color: Colors.amber, size: 18),
                label: const Text("ریست لایتنر", style: TextStyle(color: Colors.amber, fontSize: 12)),
              ),
              if (_history.isNotEmpty)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.grey)),
                  onPressed: () => _confirmAction(
                    "پاک کردن سابقه آزمون‌ها",
                    "آیا مطمئن هستید که می‌خواهید تاریخچه آزمون‌های ثبت‌شده در کارنامه را پاک کنید؟",
                    ProgressService.clearExamHistory,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.grey, size: 18),
                  label: const Text("پاک کردن تاریخچه آزمون‌ها", style: TextStyle(color: Colors.grey, fontSize: 12)),
                ),
            ],
          ),

          const SizedBox(height: 18),

          // بخش ۱: تاریخچه جداگانه هر آزمون (عنوان + تاریخ و ساعت + درصد)
          const Row(
            children: [
              Icon(Icons.history_rounded, color: Colors.amber),
              SizedBox(width: 8),
              Text("کارنامه و سابقه آزمون‌های ثبت‌شده", style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 10),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_history.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text("هنوز آزمونی تکمیل و ثبت نشده است. با اتمام هر آزمون در آزمون‌ساز، شبیه‌ساز کنکور یا پودمان‌ها، نتیجه آن با ساعت و تاریخ اینجا ثبت می‌شود.", style: TextStyle(fontSize: 12.5, height: 1.6)),
              ),
            )
          else
            ..._history.map((rec) {
              final c = _statusColor(rec.konkurPercent, rec.correct + rec.wrong);
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: c.withOpacity(0.55)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(child: Text(rec.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5))),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: c.withOpacity(0.18), borderRadius: BorderRadius.circular(10)),
                            child: Text("${rec.konkurPercent.toStringAsFixed(1)}٪", style: TextStyle(color: c, fontWeight: FontWeight.bold, fontSize: 13)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.access_time_rounded, size: 14, color: Colors.amber),
                          const SizedBox(width: 5),
                          Text(rec.dateTimeStr, style: const TextStyle(fontSize: 11.5, color: Colors.amber)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "کل سوالات: ${rec.totalQuestions}  |  ✅ صحیح: ${rec.correct}  |  ❌ غلط: ${rec.wrong}  |  ⬜ نزده: ${rec.blank}",
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              );
            }),

          const SizedBox(height: 20),

          // بخش ۲: گزارش تحلیلی نقاط ضعف و قوت به تفکیک درس
          const Row(
            children: [
              Icon(Icons.insights_rounded, color: Colors.amber),
              SizedBox(width: 8),
              Text("گزارش تحلیلی نقاط قوت و ضعف به تفکیک درس", style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 10),
          Builder(
            builder: (_) {
              final Map<String, List<ModuleReportItem>> byCourse = {};
              for (final r in _reports) {
                byCourse.putIfAbsent(r.courseTitle, () => []).add(r);
              }
              if (byCourse.isEmpty) {
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text("با پاسخ به تست‌های هر درس، نقاط قوت و ضعف شما به تفکیک درس تحلیل می‌شود.", style: TextStyle(fontSize: 12.5)),
                  ),
                );
              }
              final entriesList = byCourse.entries.map((e) {
                final totalQ = e.value.fold<int>(0, (s, x) => s + x.totalQuestions);
                final corrQ = e.value.fold<int>(0, (s, x) => s + x.correctQuestions);
                final wrongQ = e.value.fold<int>(0, (s, x) => s + x.wrongQuestions);
                final ansQ = e.value.fold<int>(0, (s, x) => s + x.answeredQuestions);
                final kPct = totalQ == 0 ? 0.0 : (((corrQ * 3) - wrongQ) / (totalQ * 3)) * 100.0;
                return (title: e.key, totalQ: totalQ, ansQ: ansQ, corrQ: corrQ, wrongQ: wrongQ, pct: kPct);
              }).toList()
                ..sort((a, b) => b.pct.compareTo(a.pct));

              return Column(
                children: entriesList.map((cItem) {
                  final isStrength = cItem.ansQ > 0 && cItem.pct >= 60;
                  final isWeakness = cItem.ansQ > 0 && cItem.pct < 40;
                  final badgeText = cItem.ansQ == 0
                      ? "بدون آزمون"
                      : (isStrength ? "نقطه قوت" : (isWeakness ? "نقطه ضعف (نیاز به تمرین)" : "متعادل"));
                  final badgeColor = cItem.ansQ == 0
                      ? Colors.grey
                      : (isStrength ? Colors.greenAccent : (isWeakness ? Colors.redAccent : Colors.amber));

                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: badgeColor.withOpacity(0.55)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(child: Text(cItem.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5))),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                decoration: BoxDecoration(color: badgeColor.withOpacity(0.18), borderRadius: BorderRadius.circular(8)),
                                child: Text(badgeText, style: TextStyle(color: badgeColor, fontSize: 11, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: (cItem.pct.clamp(0.0, 100.0)) / 100.0,
                              minHeight: 7,
                              backgroundColor: Colors.grey.withOpacity(0.2),
                              valueColor: AlwaysStoppedAnimation<Color>(badgeColor),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            "درصد کنکوری درس: ${cItem.pct.toStringAsFixed(1)}٪  |  صحیح: ${cItem.corrQ}  •  غلط: ${cItem.wrongQ}",
                            style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),

          const SizedBox(height: 20),

          // بخش ۳: گزارش تفکیکی پودمان‌ها
          const Row(
            children: [
              Icon(Icons.assessment_rounded, color: Colors.amber),
              SizedBox(width: 8),
              Text("رصد تفکیکی یادگیری پودمان‌ها", style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 10),
          if (!_loading && _reports.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text("هنوز تستی بارگذاری نشده است تا گزارش تفکیکی پودمان‌ها محاسبه شود."),
              ),
            )
          else
            ..._reports.map((item) {
              final c = _statusColor(item.konkurPercent, item.answeredQuestions);
              final pct = item.konkurPercent.clamp(0.0, 100.0);
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: c.withOpacity(0.45)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(child: Text("${item.courseTitle} — ${item.moduleLabel}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: c.withOpacity(0.18), borderRadius: BorderRadius.circular(8)),
                            child: Text(item.statusLabel, style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: pct / 100.0,
                          minHeight: 7,
                          backgroundColor: Colors.grey.withOpacity(0.2),
                          valueColor: AlwaysStoppedAnimation<Color>(c),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("پاسخ‌داده: ${item.answeredQuestions}/${item.totalQuestions} (صحیح: ${item.correctQuestions} | غلط: ${item.wrongQuestions})", style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                          Text("درصد: ${item.konkurPercent.toStringAsFixed(1)}٪", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: c)),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),

          const SizedBox(height: 20),

          // بخش ۳: شبیه‌ساز تراز
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: Colors.amber.withOpacity(0.4)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("شبیه‌ساز تراز کنکور کاردانی هنرستان (بدون آزمون عملی)", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.amber)),
                  const SizedBox(height: 10),
                  _buildSliderRow("شایستگی‌های فنی (ضریب ۱۲):", _technicalPercent, (v) => setState(() => _technicalPercent = v)),
                  _buildSliderRow("شایستگی‌های غیرفنی (ضریب ۳):", _nonTechnicalPercent, (v) => setState(() => _nonTechnicalPercent = v)),
                  _buildSliderRow("دروس پایه (ضریب ۶):", _basicPercent, (v) => setState(() => _basicPercent = v)),
                  _buildSliderRow("دروس عمومی (ضریب ۳):", _generalPercent, (v) => setState(() => _generalPercent = v)),
                  const Divider(),
                  Center(
                    child: Text("تراز تخمینی: $estimatedTaraz | $uniPrediction", textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.green)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSliderRow(String label, double val, ValueChanged<double> onChanged) {
    return Row(
      children: [
        Expanded(flex: 3, child: Text(label, style: const TextStyle(fontSize: 12))),
        Expanded(
          flex: 4,
          child: Slider(value: val, min: 0, max: 100, divisions: 100, activeColor: const Color(0xFFBE123C), onChanged: onChanged),
        ),
        Text("${val.round()}٪", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.amber)),
      ],
    );
  }
}
