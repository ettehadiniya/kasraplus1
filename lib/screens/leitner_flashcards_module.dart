import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import '../core/curriculum_data.dart';
import '../core/progress_service.dart';
import '../models/content_models.dart';
import '../models/card_model.dart';
import '../services/leitner_service.dart';
import '../services/settings_service.dart';
import '../services/study_planner_service.dart';

class LeitnerFlashcardsModule extends StatefulWidget {
  final List<SmartFlashcard> flashcards;
  final String initialCategory; // 'همه' | 'تخصصی' | 'لغات زبان'
  final VoidCallback? onProgressChanged;

  const LeitnerFlashcardsModule({
    super.key,
    required this.flashcards,
    this.initialCategory = 'همه',
    this.onProgressChanged,
  });

  @override
  State<LeitnerFlashcardsModule> createState() => _LeitnerFlashcardsModuleState();
}

class _LeitnerFlashcardsModuleState extends State<LeitnerFlashcardsModule> {
  final AudioPlayer _ttsPlayer = AudioPlayer();

  bool _loading = true;
  bool _showAnswer = false;
  bool _isSpeaking = false;
  int _currentIndex = 0;
  int _totalDueInSession = 0;
  String? _lastFeedback;
  String? _lastSpokenCode;
  String _selectedBook = 'همه دروس';
  String _selectedModule = 'همه پودمان‌ها';
  final Set<String> _sessionAddedCodes = {};

  int _dailyReviewCount = SettingsService.defaultDailyReviewCount;
  int _dailyNewLimit = SettingsService.defaultDailyNewLimit;
  int _box1OverflowLimit = SettingsService.defaultBox1OverflowLimit;

  List<CardModel> _dueCards = const [];
  LeitnerStats _stats = const LeitnerStats(
    box0Count: 0,
    boxCounts: {1: 0, 2: 0, 3: 0, 4: 0, 5: 0},
    dueTodayCount: 0,
    newTodayCount: 0,
    masteredCount: 0,
    correctRatePercent: 0,
  );

  bool get _isEnglishMode => widget.initialCategory == 'لغات زبان';

  List<String> get _availableBooks {
    final set = widget.flashcards
        .map((c) => c.bookName.trim())
        .where((b) => b.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return ['همه دروس', ...set];
  }

  List<String> get _availableModules {
    final filtered = _selectedBook == 'همه دروس'
        ? widget.flashcards
        : widget.flashcards.where((c) => c.bookName.trim() == _selectedBook);
    final set = filtered
        .map((c) => c.moduleNumber.trim())
        .where((m) => m.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return ['همه پودمان‌ها', ...set];
  }

  Set<String> get _currentAllowedCodes {
    final codes = <String>{};
    for (final item in widget.flashcards) {
      if (_selectedBook != 'همه دروس' && item.bookName.trim() != _selectedBook) {
        continue;
      }
      if (_selectedModule != 'همه پودمان‌ها' && item.moduleNumber.trim() != _selectedModule) {
        continue;
      }
      codes.add(LeitnerService.resolveCardCode(item));
    }
    codes.addAll(_sessionAddedCodes);
    return codes;
  }

  @override
  void initState() {
    super.initState();
    _initEngine();
  }

  @override
  void dispose() {
    _ttsPlayer.dispose();
    super.dispose();
  }

  Future<void> _initEngine() async {
    setState(() => _loading = true);
    try {
      await LeitnerService.syncFlashcardsToBox0(widget.flashcards);
      await _reloadState(resetSessionCap: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reloadState({bool resetSessionCap = false}) async {
    final revCount = await SettingsService.getDailyReviewCount();
    final newLim = await SettingsService.getDailyNewLimit();
    final b1Lim = await SettingsService.getBox1OverflowLimit();
    final allowed = _currentAllowedCodes;
    final dueAll = await LeitnerService.getDueCards(
      englishOnly: _isEnglishMode,
      allowedCodes: allowed,
    );
    final st = await LeitnerService.getStats(allowedCodes: allowed);

    if (!mounted) return;
    setState(() {
      _dailyReviewCount = revCount;
      _dailyNewLimit = newLim;
      _box1OverflowLimit = b1Lim;
      _stats = st;
      final capped = dueAll.take(revCount).toList();
      _dueCards = capped;
      if (resetSessionCap || _totalDueInSession == 0) {
        _totalDueInSession = capped.length;
        _currentIndex = 0;
      } else if (_currentIndex >= _dueCards.length) {
        _currentIndex = 0;
      }
      _showAnswer = false;
    });

    final activeCard = _activeCard;
    if (activeCard != null && _isEnglishMode && _lastSpokenCode != activeCard.code) {
      _lastSpokenCode = activeCard.code;
      await _speakEnglish(activeCard.question);
    }
  }

  CardModel? get _activeCard {
    if (_dueCards.isEmpty) return null;
    final idx = _currentIndex.clamp(0, _dueCards.length - 1);
    return _dueCards[idx];
  }

  Future<void> _speakEnglish(String text) async {
    final clean = text
        .replaceAll(RegExp(r"[^a-zA-Z0-9\s\-']"), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (clean.isEmpty) return;
    if (mounted) setState(() => _isSpeaking = true);
    try {
      await _ttsPlayer.stop();
      final encoded = Uri.encodeComponent(clean);
      final url = 'https://translate.google.com/translate_tts?ie=UTF-8&client=tw-ob&tl=en&q=$encoded';
      await _ttsPlayer.play(UrlSource(url));
    } catch (_) {
      // Ignore offline TTS errors on automatic card arrival
    } finally {
      if (mounted) setState(() => _isSpeaking = false);
    }
  }

  Future<void> _admitFromBox0(int count) async {
    final promoted = await LeitnerService.promoteBox0ToBox1(
      requestedCount: count,
      englishOnly: _isEnglishMode,
      allowedCodes: _currentAllowedCodes,
    );
    await ProgressService.recordDailyActivity(weight: promoted > 0 ? 1 : 0);
    await _reloadState(resetSessionCap: true);
    widget.onProgressChanged?.call();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          promoted > 0
              ? "$promoted کارت به ترتیب از خانه صفر وارد خانه یک شدند."
              : "امکان ورود کارت جدید وجود ندارد (محدودیت روزانه یا ظرفیت خانه ۱ تکمیل است).",
        ),
      ),
    );
  }

  Future<void> _submitReview(bool isCorrect) async {
    final card = _activeCard;
    if (card == null || card.id == null) return;
    await _ttsPlayer.stop();

    final outcome = await LeitnerService.processReview(
      cardId: card.id!,
      isCorrect: isCorrect,
    );
    await StudyPlannerService.setCardDifficult(card.code, !isCorrect);
    await ProgressService.recordDailyActivity(weight: 1);
    widget.onProgressChanged?.call();

    if (mounted) {
      setState(() {
        _lastFeedback = outcome.message;
        _showAnswer = false;
        _lastSpokenCode = null;
      });
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(outcome.message, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          backgroundColor: isCorrect ? const Color(0xFF059669) : Colors.red.shade800,
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            math.max(MediaQuery.paddingOf(context).bottom, MediaQuery.viewPaddingOf(context).bottom) + 78,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: const Duration(milliseconds: 1900),
        ),
      );
    }
    await _reloadState(resetSessionCap: false);
  }

  void _openAddCardSheet() {
    final qCtrl = TextEditingController();
    final aCtrl = TextEditingController();
    String? err;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => FutureBuilder<bool>(
          future: LeitnerService.canAddNewCard(),
          builder: (ctx, snap) {
            final canAdd = snap.data ?? false;
            return Padding(
              padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(ctx).viewInsets.bottom + 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text("افزودن کارت جدید", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  if (!canAdd)
                    Container(
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.redAccent),
                      ),
                      child: const Text(
                        "سقف افزودن کارت روزانه یا ظرفیت خانه ۱ تکمیل شده است.",
                        style: TextStyle(color: Colors.redAccent, fontSize: 12),
                      ),
                    ),
                  TextField(
                    controller: qCtrl,
                    decoration: const InputDecoration(labelText: "روی کارت (سوال یا واژه)", border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: aCtrl,
                    decoration: const InputDecoration(labelText: "پشت کارت (پاسخ یا معنی)", border: OutlineInputBorder()),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 8),
                    Text(err!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                  ],
                  const SizedBox(height: 14),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
                    onPressed: canAdd
                        ? () async {
                            if (qCtrl.text.trim().isEmpty || aCtrl.text.trim().isEmpty) {
                              setModalState(() => err = "هر دو فیلد روی کارت و پشت کارت الزامی است.");
                              return;
                            }
                            try {
                              final created = await LeitnerService.addNewCard(
                                question: qCtrl.text,
                                answer: aCtrl.text,
                                bookName: _isEnglishMode ? 'زبان تخصصی' : 'کارت شخصی',
                                moduleNumber: _selectedModule == 'همه پودمان‌ها' ? '1' : _selectedModule,
                                tag: _isEnglishMode ? 'لغات زبان' : 'مفاهیم',
                              );
                              _sessionAddedCodes.add(created.code);
                              if (ctx.mounted) Navigator.pop(ctx);
                              await _reloadState(resetSessionCap: true);
                            } catch (e) {
                              setModalState(() => err = e.toString());
                            }
                          }
                        : null,
                    child: const Text("ثبت کارت در خانه ۱"),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _openStatsDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text("آمار جعبه لایتنر", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("در انتظار ورود از خانه ۰: ${_stats.box0Count}"),
            const SizedBox(height: 6),
            Text("تعداد کارت‌های خانه ۱: ${_stats.boxCounts[1] ?? 0}"),
            Text("تعداد کارت‌های خانه ۲: ${_stats.boxCounts[2] ?? 0}"),
            Text("تعداد کارت‌های خانه ۳: ${_stats.boxCounts[3] ?? 0}"),
            Text("تعداد کارت‌های خانه ۴: ${_stats.boxCounts[4] ?? 0}"),
            Text("تعداد کارت‌های خانه ۵: ${_stats.boxCounts[5] ?? 0}"),
            const Divider(),
            Text("سررسیدشده امروز: ${_stats.dueTodayCount}"),
            Text("اضافه‌شده امروز به خانه ۱: ${_stats.newTodayCount}"),
            Text("کارت‌های تسلط‌یافته (Mastered): ${_stats.masteredCount}"),
            Text("نرخ پاسخ صحیح: ${_stats.correctRatePercent.toStringAsFixed(1)}٪"),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("بستن")),
        ],
      ),
    );
  }

  void _openSettingsDialog() {
    final revCtrl = TextEditingController(text: '$_dailyReviewCount');
    final newLimCtrl = TextEditingController(text: '$_dailyNewLimit');
    final b1LimCtrl = TextEditingController(text: '$_box1OverflowLimit');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text("تنظیمات مرور و محدودیت‌ها", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: revCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: "تعداد مرور روزانه (ورود از خانه ۰ به ۱)", border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: newLimCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: "سقف کارت جدید در روز (daily_new_limit)", border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: b1LimCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: "ظرفیت مجاز خانه ۱ (box1_overflow_limit)", border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("لغو")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
            onPressed: () async {
              final r = int.tryParse(revCtrl.text.trim()) ?? _dailyReviewCount;
              final n = int.tryParse(newLimCtrl.text.trim()) ?? _dailyNewLimit;
              final b = int.tryParse(b1LimCtrl.text.trim()) ?? _box1OverflowLimit;
              await SettingsService.setDailyReviewCount(r);
              await SettingsService.setDailyNewLimit(n);
              await SettingsService.setBox1OverflowLimit(b);
              if (ctx.mounted) Navigator.pop(ctx);
              await _reloadState(resetSessionCap: true);
            },
            child: const Text("ذخیره تنظیمات"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    final mq = MediaQuery.of(context);
    final safeBottom = math.max(mq.padding.bottom, mq.viewPadding.bottom);
    final card = _activeCard;
    final progressText = card == null
        ? "۰ از ۰"
        : "${(_currentIndex + 1).clamp(1, _dueCards.length)} از ${_dueCards.length}";

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
        child: Column(
          children: [
            // نوار بسیار خلوت بالا: انتخاب درس/پودمان (فقط در صورت چندتایی بودن) و منوی سه نقطه ابزارها
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        if (_availableBooks.length > 2) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor.withOpacity(0.65),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.amber.withOpacity(0.25)),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _availableBooks.contains(_selectedBook) ? _selectedBook : 'همه دروس',
                                isDense: true,
                                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: Colors.amber),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                                dropdownColor: const Color(0xFF1E293B),
                                items: _availableBooks.map((b) {
                                  return DropdownMenuItem<String>(
                                    value: b,
                                    child: Text(b, style: const TextStyle(fontSize: 12)),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null && val != _selectedBook) {
                                    setState(() {
                                      _selectedBook = val;
                                      _selectedModule = 'همه پودمان‌ها';
                                    });
                                    _reloadState(resetSessionCap: true);
                                  }
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        if (_availableModules.length > 1)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor.withOpacity(0.65),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.amber.withOpacity(0.25)),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _availableModules.contains(_selectedModule) ? _selectedModule : 'همه پودمان‌ها',
                                isDense: true,
                                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: Colors.amber),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                                dropdownColor: const Color(0xFF1E293B),
                                items: _availableModules.map((mod) {
                                  final label = mod == 'همه پودمان‌ها' ? mod : 'پودمان $mod';
                                  return DropdownMenuItem<String>(
                                    value: mod,
                                    child: Text(label, style: const TextStyle(fontSize: 12)),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null && val != _selectedModule) {
                                    setState(() => _selectedModule = val);
                                    _reloadState(resetSessionCap: true);
                                  }
                                },
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                PopupMenuButton<String>(
                  tooltip: "گزینه‌ها",
                  icon: const Icon(Icons.more_vert_rounded, color: Colors.white70, size: 22),
                  onSelected: (value) async {
                    if (value == 'admit') {
                      await _admitFromBox0(_dailyReviewCount);
                    } else if (value == 'stats') {
                      _openStatsDialog();
                    } else if (value == 'add') {
                      _openAddCardSheet();
                    } else if (value == 'settings') {
                      _openSettingsDialog();
                    } else if (value == 'reset') {
                      await LeitnerService.resetAllToBox0(allowedCodes: _currentAllowedCodes);
                      await _reloadState(resetSessionCap: true);
                    }
                  },
                  itemBuilder: (ctx) => [
                    if (_stats.box0Count > 0)
                      PopupMenuItem(
                        value: 'admit',
                        child: Row(
                          children: [
                            const Icon(Icons.play_arrow_rounded, color: Colors.greenAccent, size: 18),
                            const SizedBox(width: 8),
                            Text("ورود $_dailyReviewCount کارت جدید (${_stats.box0Count})"),
                          ],
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'stats',
                      child: Row(
                        children: [
                          Icon(Icons.bar_chart_rounded, color: Colors.lightBlueAccent, size: 18),
                          SizedBox(width: 8),
                          Text("آمار جعبه لایتنر"),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'add',
                      child: Row(
                        children: [
                          Icon(Icons.add_circle_outline_rounded, color: Colors.greenAccent, size: 18),
                          SizedBox(width: 8),
                          Text("افزودن کارت شخصی"),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'settings',
                      child: Row(
                        children: [
                          Icon(Icons.tune_rounded, color: Colors.amber, size: 18),
                          SizedBox(width: 8),
                          Text("تنظیمات مرور"),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'reset',
                      child: Row(
                        children: [
                          Icon(Icons.restart_alt_rounded, color: Colors.redAccent, size: 18),
                          SizedBox(width: 8),
                          Text("بازگشت این بخش به خانه ۰"),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 6),

            Expanded(
              child: card == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.inbox_rounded, size: 48, color: Colors.amber),
                            const SizedBox(height: 10),
                            const Text(
                              "در حال حاضر کارتی سررسیدشده برای مرور وجود ندارد.",
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              "کارت‌های آماده ورود در خانه ۰: ${_stats.box0Count}",
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                            if (_stats.box0Count > 0) ...[
                              const SizedBox(height: 14),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
                                onPressed: () => _admitFromBox0(_dailyReviewCount),
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: Text("شروع مرور ($_dailyReviewCount کارت جدید)"),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  : Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: _showAnswer
                              ? [const Color(0xFF064E3B), const Color(0xFF0F172A)]
                              : [const Color(0xFF1E293B), const Color(0xFF0F172A)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _showAnswer ? Colors.greenAccent : const Color(0xFFBE123C), width: 2),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text("خانه ${card.box}", style: const TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.bold)),
                              Text(progressText, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                            ],
                          ),
                          Expanded(
                            child: Center(
                              child: SingleChildScrollView(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      card.question,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white, height: 1.5),
                                    ),
                                    if (_isEnglishMode) ...[
                                      const SizedBox(height: 10),
                                      OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          side: const BorderSide(color: Color(0xFF38BDF8)),
                                          foregroundColor: const Color(0xFF38BDF8),
                                        ),
                                        onPressed: () => _speakEnglish(card.question),
                                        icon: Icon(_isSpeaking ? Icons.volume_up_rounded : Icons.volume_up_outlined, size: 18),
                                        label: const Text("پخش مجدد تلفظ", style: TextStyle(fontSize: 12)),
                                      ),
                                    ],
                                    if (_showAnswer) ...[
                                      const Divider(color: Colors.white24, height: 24),
                                      Text(
                                        card.answer,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.greenAccent, height: 1.6),
                                      ),
                                      if (card.exampleEn.isNotEmpty) ...[
                                        const SizedBox(height: 12),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withOpacity(0.06),
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(color: Colors.white12),
                                          ),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Flexible(
                                                child: Directionality(
                                                  textDirection: TextDirection.ltr,
                                                  child: Text(
                                                    card.exampleEn,
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(fontSize: 15.5, color: Color(0xFF93C5FD)),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              IconButton(
                                                tooltip: "تلفظ مثال",
                                                visualDensity: VisualDensity.compact,
                                                onPressed: () => _speakEnglish(card.exampleEn),
                                                icon: Icon(
                                                  _isSpeaking ? Icons.volume_up_rounded : Icons.volume_up_outlined,
                                                  color: const Color(0xFF38BDF8),
                                                  size: 22,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                      if (card.exampleFa.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(card.exampleFa, style: const TextStyle(fontSize: 15, color: Colors.white70)),
                                      ],
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: card == null
          ? null
          : Container(
              padding: EdgeInsets.fromLTRB(16, 14, 16, safeBottom + 24),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                border: Border(top: BorderSide(color: Colors.amber.withOpacity(0.25))),
              ),
              child: !_showAnswer
                  ? SizedBox(
                      height: 54,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1E3A8A),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => setState(() => _showAnswer = true),
                        icon: const Icon(Icons.visibility_rounded, size: 22),
                        label: const Text("نمایش پاسخ", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      ),
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 54,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF059669),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              onPressed: () => _submitReview(true),
                              icon: const Icon(Icons.check_circle_rounded, size: 22),
                              label: const Text("بلدم", style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
                            height: 54,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red.shade800,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              onPressed: () => _submitReview(false),
                              icon: const Icon(Icons.cancel_rounded, size: 22),
                              label: const Text("بلد نیستم", style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
    );
  }
}
