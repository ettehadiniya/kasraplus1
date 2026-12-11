import 'package:flutter/material.dart';
import '../models/content_models.dart';

class _SearchResultItem {
  final int score;
  final String category; // 'خلاصه' | 'فلش‌کارت' | 'تشریحی' | 'تست'
  final String sourceLabel;
  final String title;
  final String body;
  final Color badgeColor;

  _SearchResultItem({
    required this.score,
    required this.category,
    required this.sourceLabel,
    required this.title,
    required this.body,
    required this.badgeColor,
  });
}

class SmartAssistantScreen extends StatefulWidget {
  final List<GoldenNote> notes;
  final List<SmartFlashcard> flashcards;
  final List<ExamQuestion> questions;
  final List<DescriptiveQuestion> descriptive;

  const SmartAssistantScreen({
    super.key,
    required this.notes,
    required this.flashcards,
    required this.questions,
    required this.descriptive,
  });

  @override
  State<SmartAssistantScreen> createState() => _SmartAssistantScreenState();
}

class _SmartAssistantScreenState extends State<SmartAssistantScreen> {
  final TextEditingController _ctrl = TextEditingController();
  String _activeQuery = '';
  String _selectedFilter = 'همه'; // 'همه' | 'خلاصه' | 'فلش‌کارت' | 'تشریحی' | 'تست'
  List<_SearchResultItem> _results = [];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// نرمال‌سازی استاندارد فارسی (پشتیبانی کامل از ئ، ؤ، پ، چ، ژ، گ، ک، ی)
  String _normalize(String s) {
    return s
        .toLowerCase()
        .replaceAll('ي', 'ی')
        .replaceAll('ئ', 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ؤ', 'و')
        .replaceAll('ة', 'ه')
        .replaceAll('\u200c', ' ')
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
        .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  List<String> _extractKeywords(String query) {
    const stopWords = {
      'چیست', 'چیه', 'کدام', 'است', 'هست', 'هستند', 'در', 'به', 'از', 'با',
      'برای', 'را', 'که', 'یک', 'این', 'آن', 'می', 'شود', 'دارد', 'دارند',
      'چه', 'تفاوت', 'فرق', 'توضیح', 'بده', 'بگو', 'لطفاً', 'لطفا', 'میشه',
      'چند', 'کیست', 'درباره', 'راجع', 'مورد', 'وظیفه', 'نقش', 'کاربرد',
      'معنی', 'تعریف', 'چگونه', 'چطور', 'کجا', 'چرا', 'ایا', 'آیا', 'کن',
      'سوال', 'پاسخ', 'جواب', 'مطلب', 'نکته',
    };
    final tokens = _normalize(query).split(' ').where((t) => t.isNotEmpty).toList();
    final filtered = tokens.where((t) => t.length >= 2 && !stopWords.contains(t)).toList();
    return filtered.isEmpty ? tokens : filtered;
  }

  int _scoreText(String haystack, List<String> keywords, String fullNormQuery) {
    final norm = _normalize(haystack);
    if (norm.isEmpty || keywords.isEmpty) return 0;

    final words = norm.split(' ').toSet();
    int score = 0;
    int matchedKeywords = 0;

    if (fullNormQuery.length >= 3 && norm.contains(fullNormQuery)) {
      score += 18;
    }

    for (final kw in keywords) {
      if (words.contains(kw)) {
        score += 10;
        matchedKeywords++;
      } else if (kw.length >= 3 && norm.contains(kw)) {
        score += 6;
        matchedKeywords++;
      }
    }

    if (matchedKeywords == 0) return 0;
    if (keywords.length > 1 && matchedKeywords == keywords.length) {
      score += 8;
    }
    return score;
  }

  String _extractRelevantSnippet(String content, List<String> keywords) {
    final lines = content.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    if (lines.length <= 6) return content;

    final List<String> matchedLines = [];
    for (final line in lines) {
      final normLine = _normalize(line);
      final lineWords = normLine.split(' ').toSet();
      bool hit = false;
      for (final kw in keywords) {
        if (lineWords.contains(kw) || (kw.length >= 3 && normLine.contains(kw))) {
          hit = true;
          break;
        }
      }
      if (hit) matchedLines.add(line);
    }
    if (matchedLines.isNotEmpty) {
      return matchedLines.take(6).join('\n');
    }
    return lines.take(5).join('\n');
  }

  void _runSearch(String rawQuery) {
    final query = rawQuery.trim();
    if (query.isEmpty) {
      setState(() {
        _activeQuery = '';
        _results = [];
      });
      return;
    }

    final keywords = _extractKeywords(query);
    final fullNorm = _normalize(query);
    final List<_SearchResultItem> items = [];

    for (final fc in widget.flashcards) {
      final sc = _scoreText('${fc.front} ${fc.back}', keywords, fullNorm) +
          (_scoreText(fc.front, keywords, fullNorm) > 0 ? 4 : 0);
      if (sc >= 6) {
        items.add(_SearchResultItem(
          score: sc,
          category: 'فلش‌کارت',
          sourceLabel: '${fc.bookName} • پودمان ${fc.moduleNumber}',
          title: fc.front,
          body: 'پاسخ: ${fc.back}',
          badgeColor: const Color(0xFF1D4ED8),
        ));
      }
    }

    for (final n in widget.notes) {
      final sc = _scoreText('${n.title} ${n.content}', keywords, fullNorm) +
          (_scoreText(n.title, keywords, fullNorm) > 0 ? 5 : 0);
      if (sc >= 6) {
        items.add(_SearchResultItem(
          score: sc,
          category: 'خلاصه',
          sourceLabel: '${n.bookName} • پودمان ${n.moduleNumber}',
          title: n.title,
          body: _extractRelevantSnippet(n.content, keywords),
          badgeColor: const Color(0xFFD97706),
        ));
      }
    }

    for (final d in widget.descriptive) {
      final sc = _scoreText('${d.questionText} ${d.answerText}', keywords, fullNorm);
      if (sc >= 6) {
        items.add(_SearchResultItem(
          score: sc,
          category: 'تشریحی',
          sourceLabel: '${d.bookName} • پودمان ${d.moduleNumber}',
          title: d.questionText,
          body: 'پاسخ استاندارد: ${d.answerText}',
          badgeColor: const Color(0xFF059669),
        ));
      }
    }

    for (final q in widget.questions) {
      final sc = _scoreText('${q.questionText} ${q.explanation}', keywords, fullNorm);
      if (sc >= 6) {
        items.add(_SearchResultItem(
          score: sc,
          category: 'تست',
          sourceLabel: '${q.bookName} • پودمان ${q.moduleNumber}',
          title: q.questionText,
          body: 'پاسخ صحیح: ${q.options[q.correctIndex]}\nتوضیح: ${q.explanation}',
          badgeColor: const Color(0xFF881337),
        ));
      }
    }

    items.sort((a, b) => b.score.compareTo(a.score));

    setState(() {
      _activeQuery = query;
      _results = items.take(30).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasAnyContent = widget.notes.isNotEmpty ||
        widget.flashcards.isNotEmpty ||
        widget.questions.isNotEmpty ||
        widget.descriptive.isNotEmpty;

    final filtered = _selectedFilter == 'همه'
        ? _results
        : _results.where((r) => r.category == _selectedFilter).toList();

    return Column(
      children: [
        // کادر جستجوی سریع درسی
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  onSubmitted: _runSearch,
                  onChanged: (val) {
                    if (val.trim().isEmpty && _activeQuery.isNotEmpty) {
                      _runSearch('');
                    }
                  },
                  decoration: InputDecoration(
                    hintText: "جستجوی سریع در نکات، فلش‌کارت‌ها و تست‌ها (مثلاً: دلتوئید)",
                    prefixIcon: const Icon(Icons.search_rounded, color: Colors.amber),
                    suffixIcon: _ctrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _ctrl.clear();
                              _runSearch('');
                            },
                          )
                        : null,
                    filled: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: Colors.amber.withOpacity(0.45)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => _runSearch(_ctrl.text),
                child: const Text("جستجو", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
            ],
          ),
        ),

        // کلیدواژه‌های پیشنهادی
        if (_activeQuery.isEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Row(
              children: [
                _quickChip("دلتوئید"),
                _quickChip("میتوکندری"),
                _quickChip("ورزش قهرمانی"),
                _quickChip("اهداف تربیت بدنی"),
                _quickChip("المپیک"),
                _quickChip("فشار خون"),
              ],
            ),
          ),

        // فیلتر دسته‌بندی نتایج
        if (_activeQuery.isNotEmpty && _results.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(
              children: [
                _filterChip('همه', _results.length),
                _filterChip('خلاصه', _results.where((e) => e.category == 'خلاصه').length),
                _filterChip('فلش‌کارت', _results.where((e) => e.category == 'فلش‌کارت').length),
                _filterChip('تست', _results.where((e) => e.category == 'تست').length),
                _filterChip('تشریحی', _results.where((e) => e.category == 'تشریحی').length),
              ],
            ),
          ),

        // نمایش نتایج
        Expanded(
          child: !hasAnyContent
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      "هنوز بسته درسی بارگذاری نشده است.\nابتدا از دکمه «آپدیت محتوا» فایل بسته درسی خود را وارد کنید تا بتوانید در تمام مطالب جستجو کنید.",
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, height: 1.8, color: Colors.grey),
                    ),
                  ),
                )
              : _activeQuery.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.manage_search_rounded, size: 58, color: Colors.amber),
                            SizedBox(height: 12),
                            Text("جستجوی دقیق درسی (آفلاین)", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                            SizedBox(height: 6),
                            Text(
                              "نام یک مبحث، عضله، استخوان، مکتب فلسفی یا واژه تخصصی را بنویسید تا تمام خلاصه‌ها، فلش‌کارت‌ها، سوالات تشریحی و تست‌های مرتبط نمایش داده شوند.",
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12.5, color: Colors.grey, height: 1.7),
                            ),
                          ],
                        ),
                      ),
                    )
                  : filtered.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              "موردی برای «$_activeQuery» در این دسته پیدا نشد.\nکلیدواژه ساده‌تری امتحان کنید.",
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 13.5, height: 1.8, color: Colors.grey),
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(14),
                          itemCount: filtered.length,
                          itemBuilder: (_, idx) {
                            final item = filtered[idx];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(color: item.badgeColor.withOpacity(0.55), width: 1.2),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: item.badgeColor.withOpacity(0.2),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            item.category,
                                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: item.badgeColor),
                                          ),
                                        ),
                                        Expanded(
                                          child: Text(
                                            item.sourceLabel,
                                            textAlign: TextAlign.left,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 11, color: Colors.amber),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(item.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, height: 1.6)),
                                    const SizedBox(height: 6),
                                    Text(item.body, style: const TextStyle(fontSize: 13, height: 1.75)),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
        ),
      ],
    );
  }

  Widget _quickChip(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: ActionChip(
        label: Text(text, style: const TextStyle(fontSize: 11.5)),
        onPressed: () {
          _ctrl.text = text;
          _runSearch(text);
        },
      ),
    );
  }

  Widget _filterChip(String label, int count) {
    final sel = _selectedFilter == label;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: ChoiceChip(
        selected: sel,
        selectedColor: const Color(0xFF1E3A8A),
        label: Text(
          "$label ($count)",
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: sel ? Colors.white : null),
        ),
        onSelected: (_) => setState(() => _selectedFilter = label),
      ),
    );
  }
}
