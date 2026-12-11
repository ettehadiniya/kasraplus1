import 'dart:async';
import 'package:flutter/material.dart';
import '../core/curriculum_data.dart';
import '../services/leaderboard_service.dart';

class LeaderboardScreen extends StatefulWidget {
  final int myPoints;
  final int streakDays;
  final double weeklyPercent;
  final double accuracyPercent;
  final bool autoSyncOnOpen;

  const LeaderboardScreen({
    super.key,
    required this.myPoints,
    required this.streakDays,
    required this.weeklyPercent,
    required this.accuracyPercent,
    this.autoSyncOnOpen = true,
  });

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  List<LeaderboardEntry> _entries = [];
  String _nickname = 'هنرجوی کسری';
  String _myStudentId = '';
  String _effectiveUrl = '';
  bool _loading = true;
  bool _syncing = false;
  String? _statusBanner;
  Timer? _autoRefreshTimer;

  @override
  void initState() {
    super.initState();
    _initAndLoad(syncScore: widget.autoSyncOnOpen);
    // به‌روزرسانی دوره‌ای جدول رده‌بندی در زمان باز بودن صفحه (هر ۴۵ ثانیه)
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      if (mounted && !_syncing) {
        _refreshBoardOnly(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    super.dispose();
  }

  bool get _hasConfiguredUrl =>
      _effectiveUrl.trim().isNotEmpty &&
      !_effectiveUrl.contains('REPLACE_WITH_YOUR_DEPLOYMENT_ID');

  Future<void> _initAndLoad({required bool syncScore}) async {
    final id = await LeaderboardService.getOrCreateStudentId();
    final nick = await LeaderboardService.getNickname();
    final url = await LeaderboardService.getEffectiveUrl();

    if (mounted) {
      setState(() {
        _myStudentId = id;
        _nickname = nick;
        _effectiveUrl = url;
      });
    }

    final bool validUrl =
        url.trim().isNotEmpty && !url.contains('REPLACE_WITH_YOUR_DEPLOYMENT_ID');

    final board = validUrl
        ? (syncScore
            ? await LeaderboardService.submitScoreAndFetchBoard(
                points: widget.myPoints,
                streakDays: widget.streakDays,
                weeklyPercent: widget.weeklyPercent,
                accuracyPercent: widget.accuracyPercent,
              )
            : await LeaderboardService.fetchLeaderboard())
        : await LeaderboardService.loadCachedLeaderboard();

    if (mounted) {
      setState(() {
        _entries = board;
        _loading = false;
        _statusBanner = validUrl
            ? null
            : 'اتصال رتبه‌بندی زنده هنوز تنظیم نشده است. از آیکن تنظیمات بالا آدرس سرور لیگ را وارد کنید.';
      });
    }
  }

  Future<void> _refreshBoardOnly({bool silent = false}) async {
    if (!_hasConfiguredUrl) return;
    if (!silent && mounted) setState(() => _syncing = true);
    final board = await LeaderboardService.fetchLeaderboard();
    if (mounted) {
      setState(() {
        _entries = board;
        _syncing = false;
      });
    }
  }

  Future<void> _submitAndRefresh() async {
    setState(() => _syncing = true);
    final board = await LeaderboardService.submitScoreAndFetchBoard(
      points: widget.myPoints,
      streakDays: widget.streakDays,
      weeklyPercent: widget.weeklyPercent,
      accuracyPercent: widget.accuracyPercent,
    );
    if (mounted) {
      setState(() {
        _entries = board;
        _syncing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _hasConfiguredUrl
                ? "امتیاز شما ارسال و جدول رده‌بندی به‌روزرسانی شد."
                : "اطلاعات در کش محلی ذخیره شد؛ برای اتصال آنلاین لینک /exec را وارد کنید.",
          ),
          backgroundColor: const Color(0xFF059669),
        ),
      );
    }
  }

  void _openConfigDialog() async {
    final currentUrl = await LeaderboardService.getEffectiveUrl();
    final nickCtrl = TextEditingController(text: _nickname);
    final urlCtrl = TextEditingController(
      text: currentUrl.contains('REPLACE_WITH_YOUR_DEPLOYMENT_ID') ? '' : currentUrl,
    );

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          "تنظیمات لیگ و نام مستعار",
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: nickCtrl,
                decoration: const InputDecoration(
                  labelText: "نام مستعار شما در لیگ",
                  hintText: "مثلاً: علی - نیشابور",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlCtrl,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(
                  labelText: "آدرس سرور لیگ (رتبه‌بندی زنده)",
                  hintText: "https://script.google.com/macros/s/.../exec",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                "آدرس سرور رتبه‌بندی زنده را وارد و ذخیره کنید.",
                style: TextStyle(fontSize: 11, color: Colors.grey, height: 1.5),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("انصراف")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              await LeaderboardService.setNickname(nickCtrl.text);
              await LeaderboardService.setCustomUrl(urlCtrl.text.trim());
              if (ctx.mounted) Navigator.pop(ctx);
              setState(() => _loading = true);
              await _initAndLoad(syncScore: true);
            },
            child: const Text("ذخیره و همگام‌سازی"),
          ),
        ],
      ),
    );
  }

  Color _rankColor(int rank) {
    if (rank == 1) return const Color(0xFFF59E0B); // طلایی
    if (rank == 2) return const Color(0xFFCBD5E1); // نقره‌ای
    if (rank == 3) return const Color(0xFFD97706); // برنزی
    return const Color(0xFF1E3A8A);
  }

  @override
  Widget build(BuildContext context) {
    LeaderboardEntry? myEntry;
    for (final e in _entries) {
      if (e.studentId == _myStudentId) {
        myEntry = e;
        break;
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "لیگ هفتگی و رقابت هنرجویان",
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
            ),
            Text(
              "رتبه‌بندی زنده",
              style: TextStyle(fontSize: 10.5, color: Colors.amber),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: "تنظیمات لیگ و نام مستعار",
            onPressed: _openConfigDialog,
            icon: const Icon(Icons.settings_rounded, color: Colors.amber),
          ),
          IconButton(
            tooltip: "ارسال امتیاز و دریافت جدول جدید",
            onPressed: _syncing ? null : _submitAndRefresh,
            icon: _syncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.greenAccent),
                  )
                : const Icon(Icons.sync_rounded, color: Colors.greenAccent),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Colors.amber))
          : Column(
              children: [
                if (_statusBanner != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amber.withOpacity(0.55)),
                    ),
                    child: Text(
                      _statusBanner!,
                      style: const TextStyle(fontSize: 11.5, color: Colors.amber, height: 1.5),
                    ),
                  ),

                // کارت خلاصه وضعیت و رتبه فعلی هنرجو
                Container(
                  margin: const EdgeInsets.all(14),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF881337)],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.amber.withOpacity(0.6)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _nickname,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  myEntry != null
                                      ? "رتبه فعلی شما در لیگ: ${CurriculumData.toFaDigits('${myEntry.rank}')} از ${CurriculumData.toFaDigits('${_entries.length}')}"
                                      : "در انتظار همگام‌سازی رتبه با جدول لیگ",
                                  style: const TextStyle(color: Colors.greenAccent, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.amber.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.amber),
                            ),
                            child: Text(
                              "${CurriculumData.toFaDigits('${widget.myPoints}')} امتیاز",
                              style: const TextStyle(
                                color: Colors.amber,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "زنجیره: ${CurriculumData.toFaDigits('${widget.streakDays}')} روز",
                            style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                          ),
                          Text(
                            "برنامه هفتگی: ${CurriculumData.toFaDigits('${widget.weeklyPercent.round()}')}٪",
                            style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                          ),
                          Text(
                            "دقت: ${CurriculumData.toFaDigits('${widget.accuracyPercent.round()}')}٪",
                            style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: _entries.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.emoji_events_rounded, size: 48, color: Colors.amber),
                                const SizedBox(height: 10),
                                const Text(
                                  "هنوز ردیفی در جدول رده‌بندی ثبت نشده است.\nدکمه همگام‌سازی را بزنید.",

                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 13, color: Colors.grey, height: 1.7),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF059669),
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: _openConfigDialog,
                                  icon: const Icon(Icons.link_rounded),
                                  label: const Text("تنظیم نام مستعار و لینک لیگ"),
                                ),
                              ],
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _submitAndRefresh,
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                            itemCount: _entries.length,
                            itemBuilder: (_, idx) {
                              final item = _entries[idx];
                              final isMe = item.studentId == _myStudentId;
                              final rColor = _rankColor(item.rank);
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: BorderSide(
                                    color: isMe ? Colors.amber : Colors.grey.withOpacity(0.3),
                                    width: isMe ? 1.7 : 1,
                                  ),
                                ),
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: rColor,
                                    child: Text(
                                      CurriculumData.toFaDigits('${item.rank}'),
                                      style: const TextStyle(
                                        color: Colors.black,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    "${item.nickname}${isMe ? ' (شما)' : ''}",
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                                  ),
                                  subtitle: Text(
                                    "استمرار: ${CurriculumData.toFaDigits('${item.streakDays}')} روز • برنامه: ${CurriculumData.toFaDigits('${item.weeklyPercent.round()}')}٪ • دقت: ${CurriculumData.toFaDigits('${item.accuracyPercent.round()}')}٪",
                                    style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                                  ),
                                  trailing: Text(
                                    CurriculumData.toFaDigits('${item.points}'),
                                    style: const TextStyle(
                                      color: Colors.amber,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}
