import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/app_updater_stub.dart' if (dart.library.io) '../core/app_updater_io.dart' as app_updater;
import '../core/cloud_service.dart';
import '../core/curriculum_data.dart';
import '../core/jalali_utils.dart';
import '../core/konkor_decryptor.dart';
import '../core/progress_service.dart';
import '../core/security_service.dart';
import '../core/support_dialog.dart';
import '../main.dart';
import '../models/content_models.dart';
import 'analytics_report_screen.dart';
import 'audio_player_module.dart';
import 'counseling_screen.dart';
import 'course_modules_screen.dart';
import 'leitner_flashcards_module.dart';
import 'notes_module.dart';
import 'past_konkur_screen.dart';
import 'quiz_module.dart';
import 'smart_assistant_screen.dart';
import 'unlock_package_dialog.dart';
import 'user_guide_screen.dart';
import 'wrong_answers_screen.dart';
import 'ebbinghaus_review_screen.dart';
import 'weekly_planner_screen.dart';
import 'difficult_mistakes_box_screen.dart';
import 'leaderboard_screen.dart';
import '../services/leaderboard_service.dart';
import '../services/study_planner_service.dart';
import '../services/leitner_service.dart';

class HomeShell extends StatefulWidget {
  final Map<String, String> studentInfo;
  const HomeShell({super.key, required this.studentInfo});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;
  bool _isLoading = true;
  bool _countdownPopupShown = false;

  Map<String, String> _profile = {};
  Set<String> _unlockedPacks = {};
  String _selectedGrade = "همه دروس";
  String _konkurJalaliDate = "1406/05/15";
  int _launchTipSeed = 0;
  int _tipOffset = 0;

  CloudCheckResult? _cloudStatus;
  List<String> _cloudTips = [];
  String _loadingQuote = CloudService.defaultMotivationalQuotes.first;
  late final AnimationController _blinkCtrl;

  List<({DateTime date, int count})> _heatmapDays = [];

  List<ExamQuestion> _questions = [];
  List<DescriptiveQuestion> _descriptive = [];
  List<SmartFlashcard> _flashcards = [];
  List<GoldenNote> _notes = [];
  List<Map<String, dynamic>> _audios = [];

  double _overallProgressPercent = 0.0;
  double _weeklyPlanPercent = 0.0;
  int _dueEbbinghausCount = 0;
  int _dueLeitnerCount = 0;
  int _todayPlanRemainingCount = 0;
  int _difficultBoxTotalCount = 0;
  int _currentStudyStreak = 0;
  int _bestStudyStreak = 0;
  Map<String, int> _courseActiveCountCache = {};
  bool _hasGeneralContentCache = false;
  StudentActivitySummary _activity = const StudentActivitySummary(
    totalQuestionsInScope: 0,
    totalFlashcardsInScope: 0,
    totalNotesInScope: 0,
    totalAnsweredTests: 0,
    totalCorrectTests: 0,
    totalMasteredCards: 0,
    totalReadNotes: 0,
    studyProgressPercent: 0,
    leitnerProgressPercent: 0,
    notesProgressPercent: 0,
    accuracyPercent: 0,
  );

  @override
  void initState() {
    super.initState();
    _profile = Map<String, String>.from(widget.studentInfo);
    _blinkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _initOnStart();
  }

  Future<void> _initOnStart() async {
    final seed = await CloudService.nextLaunchTipIndex();
    final quotes = await CloudService.loadSavedMotivationalQuotes();
    final chosenQuote = quotes.isNotEmpty
        ? quotes[seed % quotes.length]
        : CloudService.defaultMotivationalQuotes.first;
    if (mounted) {
      setState(() {
        _launchTipSeed = seed;
        _loadingQuote = chosenQuote;
      });
    }
    await _loadAllState(minSplash: true);
    _checkCloudInBackground();
    if (mounted && !_countdownPopupShown) {
      _countdownPopupShown = true;
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final lastShown = prefs.getString('kasra_last_countdown_popup_date') ?? '';
      if (lastShown != todayKey) {
        await prefs.setString('kasra_last_countdown_popup_date', todayKey);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showKonkurUrgencyPopup();
        });
      }
    }
  }

  @override
  void dispose() {
    _blinkCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkCloudInBackground() async {
    final res = await CloudService.checkCloudStatus();
    if (mounted && res != null) {
      if (res.hasContentUpdate && !_blinkCtrl.isAnimating) {
        _blinkCtrl.repeat(reverse: true);
      }
      setState(() => _cloudStatus = res);
    }
  }

  Future<void> _refreshActivityStats() async {
    final summary = await ProgressService.computeSummary(
      _questions,
      _flashcards,
      _notes,
      descriptive: _descriptive,
      scopeType: 'all',
      scopeValue: '',
    );
    final heat = await ProgressService.loadHeatmap84Days();

    final ebbMap = await StudyPlannerService.loadEbbinghausMap();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final dueEbb = ebbMap.values.where((e) => e.isDue(nowMs)).length;

    final leitnerStats = await LeitnerService.getStats(nowOverrideMs: nowMs);
    final streakInfo = await ProgressService.computeStudyStreak();

    final weeklyTasks = await StudyPlannerService.syncAutoCompletion(
      allQuestions: _questions,
      allFlashcards: _flashcards,
      allNotes: _notes,
      cardBoxMap: const {},
    );
    final currentWeekKey = StudyPlannerService.weekStartKeyForOffset(0);
    final weeklyPct = StudyPlannerService.computeWeeklyProgressPercent(weeklyTasks, weekStartKey: currentWeekKey);
    final todayIdx = StudyPlannerService.todayPersianDayIndex();
    final todayRem = weeklyTasks
        .where((t) => t.weekStartKey == currentWeekKey && t.dayIndex == todayIdx && !t.isCompleted)
        .length;

    final answers = await ProgressService.loadAllQuizAnswers(_questions);
    final wrongQCount = _questions.where((q) => answers[q.code] != null && answers[q.code] != q.correctIndex).length;
    final diffNoteCount = (await StudyPlannerService.loadDifficultNoteCodes()).length;
    final diffCardCount = (await StudyPlannerService.loadDifficultCardCodes()).length;

    if (mounted) {
      setState(() {
        _activity = summary;
        _overallProgressPercent = summary.overallCombinedPercent;
        _heatmapDays = heat;
        _dueEbbinghausCount = dueEbb;
        _dueLeitnerCount = leitnerStats.dueTodayCount;
        _todayPlanRemainingCount = todayRem;
        _weeklyPlanPercent = weeklyPct;
        _difficultBoxTotalCount = wrongQCount + diffNoteCount + diffCardCount;
        _currentStudyStreak = streakInfo.currentStreak;
        _bestStudyStreak = streakInfo.bestStreak;
      });
    }
  }

  Future<void> _loadAllState({bool minSplash = false}) async {
    final splashTimer = minSplash
        ? Future.delayed(const Duration(milliseconds: 2500))
        : Future.value();
    setState(() => _isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final profile = await SecurityService.getStudentProfile();
      final unlocked = await SecurityService.getUnlockedPackages();
      String savedGrade = await ProgressService.getSelectedGrade();
      if (!CurriculumData.grades.contains(savedGrade)) {
        savedGrade = CurriculumData.grades.first;
      }
      final savedKonkurDate = prefs.getString('kasra_konkur_jalali_date') ?? '1406/05/15';
      final savedTips = await CloudService.loadSavedCloudTips();

      final db = await KonkorDecryptor.loadSavedMergedDatabase();
      List<ExamQuestion> qList = [];
      List<DescriptiveQuestion> dList = [];
      List<SmartFlashcard> cList = [];
      List<GoldenNote> nList = [];
      List<Map<String, dynamic>> aList = [];

      if (db != null) {
        qList = (db['tests'] as List<dynamic>? ?? [])
            .map((e) => ExamQuestion.fromMap(Map<String, dynamic>.from(e)))
            .toList();
        dList = (db['descriptive'] as List<dynamic>? ?? [])
            .map((e) => DescriptiveQuestion.fromMap(Map<String, dynamic>.from(e)))
            .toList();
        cList = (db['flashcards'] as List<dynamic>? ?? [])
            .map((e) => SmartFlashcard.fromMap(Map<String, dynamic>.from(e)))
            .toList();
        nList = (db['notes'] as List<dynamic>? ?? [])
            .map((e) => GoldenNote.fromMap(Map<String, dynamic>.from(e)))
            .toList();
        aList = (db['audios'] as List<dynamic>? ?? [])
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }

      await splashTimer;
      if (mounted) {
        setState(() {
          _profile = profile;
          _unlockedPacks = unlocked;
          _selectedGrade = savedGrade;
          _konkurJalaliDate = savedKonkurDate;
          _cloudTips = savedTips;
          _questions = qList;
          _descriptive = dList;
          _flashcards = cList;
          _notes = nList;
          _audios = aList;
          _isLoading = false;
        });
        _rebuildCourseCountCache();
        await _refreshActivityStats();
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// پاپ‌آپ روزشمار کنکور در لحظه ورود (ایجاد حس فوریت و تمرکز)
  void _showKonkurUrgencyPopup() {
    final daysLeft = JalaliUtils.daysRemainingFromJalaliString(_konkurJalaliDate) ?? 0;
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: Colors.amber.withOpacity(0.65), width: 1.5),
        ),
        contentPadding: const EdgeInsets.all(22),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF881337).withOpacity(0.22),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.amber.withOpacity(0.6)),
              ),
              child: const Icon(Icons.hourglass_top_rounded, color: Colors.amber, size: 38),
            ),
            const SizedBox(height: 14),
            const Text("زمان طلایی کنکور در حال گذر است!", style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF1E3A8A), Color(0xFF881337)]),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Text(
                    daysLeft >= 0 ? "${CurriculumData.toFaDigits('$daysLeft')} روز مانده" : "روز کنکور فرا رسید!",
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.amber),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "تاریخ هدف: ${CurriculumData.toFaDigits(_konkurJalaliDate)}",
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              "هر روز مطالعه مستمر و مرور جعبه لایتنر، یک پله تو را به رتبه برتر نزدیک‌تر می‌کند. امروز را از دست نده!",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Colors.grey, height: 1.7),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showKonkurDateDialog();
                    },
                    child: const Text("تغییر تاریخ", style: TextStyle(fontSize: 12.5)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text("شروع مطالعه", style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openUnlockModal(String initialPackId) async {
    final unlocked = await showUnlockPackageDialog(
      context,
      initialPackId: initialPackId,
      studentProfile: _profile,
    );
    if (unlocked) {
      await _loadAllState();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("قفل بسته با موفقیت باز شد! اکنون می‌توانید فایل بسته را بارگذاری کنید."),
            backgroundColor: Color(0xFF059669),
          ),
        );
      }
    }
  }

  Future<void> _importNewKonkorUpdate() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
    if (result == null) return;

    final pickedFile = result.files.single;
    if (!pickedFile.name.toLowerCase().endsWith('.konkor')) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("لطفاً فقط فایل آموزشی با پسوند .konkor را انتخاب کنید.")),
        );
      }
      return;
    }

    try {
      if (kIsWeb && pickedFile.bytes != null) {
        await KonkorDecryptor.importSecuredKonkorPackage(externalKonkorBytes: pickedFile.bytes);
      } else if (pickedFile.path != null) {
        final appDocDir = await getApplicationDocumentsDirectory();
        final savedFile = await File(pickedFile.path!).copy('${appDocDir.path}/${pickedFile.name}');
        await KonkorDecryptor.importSecuredKonkorPackage(externalKonkorPath: savedFile.path);
      }

      await _loadAllState();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("محتوای جدید بدون تغییر در درصد پیشرفت شما اضافه شد."),
            backgroundColor: Color(0xFF059669),
          ),
        );
      }
    } on PackageLockedException catch (lockedEx) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(lockedEx.toString()), backgroundColor: Colors.red.shade800),
        );
        await _openUnlockModal(lockedEx.packId);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("خطا در بارگذاری فایل: $e")),
        );
      }
    }
  }

  void _showCloudAndUpdateSheet() {
    final hasCloudContent = _cloudStatus?.hasContentUpdate == true;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.cloud_sync_rounded, color: Colors.amber),
                SizedBox(width: 8),
                Text("دریافت و به‌روزرسانی محتوای آموزشی", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              ],
            ),

            const SizedBox(height: 16),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: hasCloudContent ? Colors.greenAccent : Colors.grey.withOpacity(0.35)),
              ),
              leading: CircleAvatar(
                backgroundColor: hasCloudContent ? const Color(0xFF059669) : const Color(0xFF1E3A8A),
                child: const Icon(Icons.cloud_download_rounded, color: Colors.white),
              ),
              title: Text(
                hasCloudContent ? "دریافت مطالب و صوت‌های رایگان جدید" : "بررسی مطالب و نکات آنلاین جدید",
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
              ),
              subtitle: const Text("دریافت نکات طلایی، مشاوره تحصیلی و پادکست‌های آموزشی", style: TextStyle(fontSize: 11.5)),
              onTap: () async {
                Navigator.pop(ctx);
                final status = await CloudService.checkCloudStatus();
                if (status == null) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("اتصال اینترنت برقرار نشد؛ لطفاً دوباره تلاش کنید.")),
                    );
                  }
                  return;
                }
                final count = await CloudService.syncCloudContent(status);
                await _loadAllState();
                final refreshed = await CloudService.checkCloudStatus();
                if (mounted) {
                  setState(() => _cloudStatus = refreshed);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text("به‌روزرسانی آنلاین انجام شد ($count مورد دریافت شد)."),
                      backgroundColor: const Color(0xFF059669),
                    ),
                  );
                }
              },
            ),
            const SizedBox(height: 10),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.amber.withOpacity(0.5)),
              ),
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFD97706),
                child: Icon(Icons.upload_file_rounded, color: Colors.white),
              ),
              title: const Text("بارگذاری فایل بسته آموزشی (.konkor)", style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold)),
              subtitle: const Text("افزودن دروس پایه‌ها، زبان، شبیه‌ساز یا بسته صوتی", style: TextStyle(fontSize: 11.5)),
              onTap: () {
                Navigator.pop(ctx);
                _importNewKonkorUpdate();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showAppUpdateDialog() {
    final c = _cloudStatus;
    if (c == null || !c.hasAppUpdate) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("شما در حال استفاده از آخرین نسخه اپلیکیشن هستید.")),
      );
      return;
    }

    bool isDownloading = false;
    double progress = 0.0;
    String statusText = '';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(
            children: [
              const Icon(Icons.system_update_rounded, color: Colors.amber),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  "نسخه جدید ${c.latestAppVersion} آماده است",
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                c.appUpdateNotes.isNotEmpty ? c.appUpdateNotes : 'نسخه جدید اپلیکیشن آماده دریافت و نصب است.',
                style: const TextStyle(fontSize: 13, height: 1.7),
              ),
              if (isDownloading) ...[
                const SizedBox(height: 16),
                LinearProgressIndicator(
                  value: progress > 0 ? progress : null,
                  color: const Color(0xFF10B981),
                  backgroundColor: Colors.white12,
                  minHeight: 7,
                  borderRadius: BorderRadius.circular(6),
                ),
                const SizedBox(height: 8),
                Text(
                  statusText,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11.5, color: Colors.amber),
                ),
              ],
            ],
          ),
          actions: [
            if (!isDownloading)
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("فعلاً نه")),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
              onPressed: isDownloading
                  ? null
                  : () async {
                      if (c.appUpdateUrl.trim().isEmpty) return;
                      setDialogState(() {
                        isDownloading = true;
                        progress = 0.02;
                        statusText = 'در حال شروع بارگیری...';
                      });
                      final outcome = await app_updater.downloadAndInstallAppUpdate(
                        updateUrl: c.appUpdateUrl,
                        onProgress: (p, msg) {
                          if (ctx.mounted) {
                            setDialogState(() {
                              progress = p;
                              statusText = msg;
                            });
                          }
                        },
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(outcome.message),
                            backgroundColor: outcome.success ? const Color(0xFF059669) : Colors.red.shade800,
                          ),
                        );
                      }
                    },
              icon: const Icon(Icons.download_rounded, size: 18),
              label: Text(isDownloading ? "در حال بارگیری..." : "بارگیری و نصب خودکار"),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _startSmartWeaknessExam() async {
    if (_questions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("ابتدا یکی از بسته‌های آموزشی (.konkor) را بارگذاری کنید.")),
      );
      return;
    }

    final answers = await ProgressService.loadAllQuizAnswers(_questions);
    final List<ExamQuestion> wrongList = [];
    final List<ExamQuestion> unansweredList = [];

    for (final q in _questions) {
      final ans = answers[q.code];
      if (ans != null && ans != q.correctIndex) {
        wrongList.add(q);
      } else if (ans == null) {
        unansweredList.add(q);
      }
    }

    final List<ExamQuestion> smartPool = [...wrongList];
    unansweredList.shuffle(math.Random());
    if (smartPool.length < 15) {
      smartPool.addAll(unansweredList.take(15 - smartPool.length));
    }

    if (smartPool.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("تبریک! شما به تمام سوالات موجود پاسخ صحیح داده‌اید.")),
        );
      }
      return;
    }

    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(
              title: Text("آزمون هوشمند (${smartPool.length} سوال • زمان‌دار)", style: const TextStyle(fontSize: 13.5)),
            ),
            body: QuizModule(
              questions: smartPool,
              directMode: true,
              simulatorMode: true,
              timedMode: true,
              examTitle: 'آزمون هوشمند (${smartPool.length} سوال)',
              onProgressChanged: _refreshActivityStats,
            ),
          ),
        ),
      ).then((_) => _refreshActivityStats());
    }
  }

  void _showKonkurDateDialog() {
    final dateCtrl = TextEditingController(text: _konkurJalaliDate);
    String? err;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Row(
            children: [
              Icon(Icons.event_available_rounded, color: Colors.amber),
              SizedBox(width: 8),
              Text("تنظیم تاریخ روزشمار کنکور", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("تاریخ شمسی کنکور خود را به فرمت سال/ماه/روز وارد کنید (مثلاً 1406/05/15):", style: TextStyle(fontSize: 12.5, height: 1.6)),
              const SizedBox(height: 12),
              TextField(
                controller: dateCtrl,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: "تاریخ کنکور (YYYY/MM/DD)", border: OutlineInputBorder()),
              ),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(err!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("انصراف")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1E3A8A), foregroundColor: Colors.white),
              onPressed: () async {
                final val = CurriculumData.toEnDigits(dateCtrl.text.trim());
                final days = JalaliUtils.daysRemainingFromJalaliString(val);
                if (days == null) {
                  setModalState(() => err = "فرمت تاریخ صحیح نیست. نمونه درست: 1406/05/15");
                  return;
                }
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('kasra_konkur_jalali_date', val);
                setState(() => _konkurJalaliDate = val);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text("ذخیره تاریخ"),
            ),
          ],
        ),
      ),
    );
  }

  void _rebuildCourseCountCache() {
    final Map<String, int> nextCache = {};
    for (final c in CurriculumData.courses) {
      nextCache[c.id] = _computeActiveModulesForCourse(c);
    }
    final bool hasGen = true;
    if (mounted) {
      setState(() {
        _courseActiveCountCache = nextCache;
        _hasGeneralContentCache = hasGen;
      });
    }
  }

  int _countActiveModulesForCourse(CourseInfo course) {
    return _courseActiveCountCache[course.id] ?? 0;
  }

  int _computeActiveModulesForCourse(CourseInfo course) {
    if (course.isCounseling) {
      final nCount = _notes.where((n) => CurriculumData.matchesCourse(n.bookName, course)).length;
      final aCount = _audios.where((a) => CurriculumData.matchesCourse(a['نام کتاب']?.toString() ?? '', course)).length;
      return nCount + aCount;
    }
    if (!_unlockedPacks.contains(course.packId)) return 0;
    if (course.isPastKonkur) {
      final Set<String> labels = {};
      for (final q in _questions) {
        if (CurriculumData.matchesCourse(q.bookName, course)) {
          labels.add(CurriculumData.extractSimulatorLabel(q.moduleNumber, q.bookName));
        }
      }
      return labels.length;
    }

    int count = 0;
    for (final spec in course.modules) {
      final hasQ = _questions.any((q) => CurriculumData.matchesCourse(q.bookName, course) && CurriculumData.matchesModuleSpec(q.bookName, q.moduleNumber, spec));
      final hasD = _descriptive.any((d) => CurriculumData.matchesCourse(d.bookName, course) && CurriculumData.matchesModuleSpec(d.bookName, d.moduleNumber, spec));
      final hasC = _flashcards.any((c) => CurriculumData.matchesCourse(c.bookName, course) && CurriculumData.matchesModuleSpec(c.bookName, c.moduleNumber, spec));
      final hasN = _notes.any((n) => CurriculumData.matchesCourse(n.bookName, course) && CurriculumData.matchesModuleSpec(n.bookName, n.moduleNumber, spec));
      if (hasQ || hasD || hasC || hasN) count++;
    }
    return count;
  }

  Widget _buildHeatmapWidget(bool isDark) {
    final activeDaysCount = _heatmapDays.where((d) => d.count > 0).length;
    Color cellColor(int count) {
      if (count <= 0) return isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);
      if (count <= 2) return const Color(0xFF065F46);
      if (count <= 5) return const Color(0xFF10B981);
      return const Color(0xFFF59E0B);
    }

    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? Colors.black.withOpacity(0.28) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.withOpacity(0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.local_fire_department_rounded, color: Color(0xFFF59E0B), size: 17),
                  SizedBox(width: 5),
                  Text("نقشه استمرار مطالعه (۱۲ هفته اخیر)", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
              Text("$activeDaysCount روز فعال", style: const TextStyle(fontSize: 11, color: Color(0xFF10B981), fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 14,
              crossAxisSpacing: 4,
              mainAxisSpacing: 4,
            ),
            itemCount: _heatmapDays.length,
            itemBuilder: (_, i) {
              final item = _heatmapDays[i];
              return Tooltip(
                message: "${JalaliUtils.gregorianToJalali(item.date)} — ${item.count} فعالیت",
                child: Container(
                  decoration: BoxDecoration(
                    color: cellColor(item.count),
                    borderRadius: BorderRadius.circular(3.5),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSideDrawer() {
    final studentName = _profile['name'] ?? 'هنرجوی مهمان';
    final hasAppUpdate = _cloudStatus?.hasAppUpdate == true;
    final daysLeft = JalaliUtils.daysRemainingFromJalaliString(_konkurJalaliDate) ?? 0;

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // بنر لوگوی کامل KASRA PLUS
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.amber.withOpacity(0.75), width: 1.4),
              ),
              child: Image.asset(
                'assets/branding/app_full_logo.png',
                height: 82,
                fit: BoxFit.contain,
              ),
            ),

            // کارت پروفایل شیشه‌ای هنرجو
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF881337)]),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.amber.withOpacity(0.55)),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset('assets/branding/app_logo.png', width: 46, height: 46, fit: BoxFit.cover),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(studentName, style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text("${_unlockedPacks.length} بسته فعال", style: const TextStyle(color: Colors.amber, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),
            const Text("انتخاب قالب ظاهری:", style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.amber)),
            const SizedBox(height: 8),
            ValueListenableBuilder<String>(
              valueListenable: appThemeIdNotifier,
              builder: (_, activeTheme, __) {
                Widget themeBtn(String id, String label, Color swatch) {
                  final sel = activeTheme == id;
                  return Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setAppThemeId(id),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                        decoration: BoxDecoration(
                          color: swatch.withOpacity(sel ? 0.28 : 0.10),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: sel ? Colors.amber : Colors.grey.withOpacity(0.35), width: sel ? 1.8 : 1),
                        ),
                        child: Column(
                          children: [
                            CircleAvatar(radius: 10, backgroundColor: swatch),
                            const SizedBox(height: 6),
                            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return Row(
                  children: [
                    themeBtn('navy', 'سرمه‌ای', const Color(0xFF1E3A8A)),
                    const SizedBox(width: 8),
                    themeBtn('emerald', 'زمردی', const Color(0xFF10B981)),
                    const SizedBox(width: 8),
                    themeBtn('pearl', 'روشن', const Color(0xFF94A3B8)),
                  ],
                );
              },
            ),

            const Divider(height: 28),

            ListTile(
              leading: const Icon(Icons.vpn_key_rounded, color: Colors.amber),
              title: const Text("فعال‌سازی بسته / کلید سخت‌افزاری", style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(context);
                _openUnlockModal('GRADE10');
              },
            ),
            ListTile(
              leading: const Icon(Icons.menu_book_rounded, color: Color(0xFF38BDF8)),
              title: const Text("راهنمای استفاده از نرم‌افزار", style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
              subtitle: const Text("آموزش بخش‌های مختلف اپلیکیشن", style: TextStyle(fontSize: 11.5)),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const UserGuideScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.hourglass_bottom_rounded, color: Colors.amber),
              title: const Text("روزشمار کنکور", style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
              subtitle: Text(daysLeft >= 0 ? "${CurriculumData.toFaDigits('$daysLeft')} روز مانده" : "روز کنکور رسید!", style: const TextStyle(fontSize: 11.5)),
              onTap: () {
                Navigator.pop(context);
                _showKonkurUrgencyPopup();
              },
            ),
            ListTile(
              leading: const Icon(Icons.emoji_events_rounded, color: Colors.amber),
              title: const Text("لیگ هفتگی و رقابت هنرجویان", style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
              subtitle: const Text("رتبه‌بندی زنده", style: TextStyle(fontSize: 11.5, color: Colors.greenAccent)),
              onTap: () {
                Navigator.pop(context);
                final pts = LeaderboardService.calculateLeaguePoints(
                  streakDays: _currentStudyStreak,
                  weeklyPercent: _weeklyPlanPercent,
                  accuracyPercent: _activity.accuracyPercent,
                  masteredCards: _activity.totalMasteredCards,
                  readNotes: _activity.totalReadNotes,
                );
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => LeaderboardScreen(
                      myPoints: pts,
                      streakDays: _currentStudyStreak,
                      weeklyPercent: _weeklyPlanPercent,
                      accuracyPercent: _activity.accuracyPercent,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.headphones_rounded, color: Color(0xFF38BDF8)),
              title: const Text("پادکست‌ها و فایل‌های صوتی", style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
              subtitle: Text("${_audios.length} فایل صوتی", style: const TextStyle(fontSize: 11.5)),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text("پادکست‌ها و فایل‌های صوتی")),
                      body: AudioPlayerModule(audios: _audios),
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: Icon(
                hasAppUpdate ? Icons.notifications_active_rounded : Icons.system_update_rounded,
                color: hasAppUpdate ? Colors.redAccent : Colors.greenAccent,
              ),
              title: Text(
                hasAppUpdate ? "نسخه جدید اپلیکیشن آماده است!" : "بررسی نسخه جدید اپلیکیشن",
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.pop(context);
                _showAppUpdateDialog();
              },
            ),
            ListTile(
              leading: const Icon(Icons.support_agent_rounded, color: Colors.greenAccent),
              title: const Text("ارتباط با پشتیبانی", style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
              subtitle: const Text(kSupportPhone, style: TextStyle(fontSize: 12, color: Colors.amber)),
              onTap: () {
                Navigator.pop(context);
                showSupportDialog(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final studentPhone = _profile['phone'] ?? '';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasContentUpdate = _cloudStatus?.hasContentUpdate == true;

    return Scaffold(
      drawer: _buildSideDrawer(),
      appBar: AppBar(
        toolbarHeight: 62,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF881337)],
              begin: Alignment.centerRight,
              end: Alignment.centerLeft,
            ),
          ),
        ),
        titleSpacing: 4,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset('assets/branding/app_logo.png', width: 38, height: 38, fit: BoxFit.cover),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "KASRA PLUS",
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 0.8),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    "کسری پلاس  •  LEARN • PRACTICE • ACHIEVE",
                    style: TextStyle(fontSize: 8.8, color: Colors.amber, fontWeight: FontWeight.w600),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(left: 10),
            child: InkWell(
              onTap: _showCloudAndUpdateSheet,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.16),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.amber.withOpacity(0.75), width: 1.3),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(Icons.add_rounded, color: Colors.amber, size: 22),
                    if (hasContentUpdate)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: FadeTransition(
                          opacity: _blinkCtrl,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(color: Colors.amberAccent, shape: BoxShape.circle),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          _isLoading
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: Image.asset('assets/branding/app_logo.png', width: 76, height: 76, fit: BoxFit.cover),
                        ),
                        const SizedBox(height: 18),
                        const SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(color: Colors.amber, strokeWidth: 2.8),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.06),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.amber.withOpacity(0.35)),
                          ),
                          child: Text(
                            _loadingQuote,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 1.8,
                              fontWeight: FontWeight.w600,
                              color: Colors.amber,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1140),
                    child: _buildCurrentTab(),
                  ),
                ),
          if (studentPhone.isNotEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: List.generate(
                      3,
                      (_) => Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: List.generate(
                          2,
                          (_) => Transform.rotate(
                            angle: -math.pi / 6,
                            child: Text(
                              "$studentPhone\nKASRA PLUS | کسری پلاس",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white.withOpacity(0.045) : Colors.black.withOpacity(0.04),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (idx) {
          setState(() => _selectedIndex = idx);
          if (idx == 0) _refreshActivityStats();
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_rounded), label: "داشبورد"),
          NavigationDestination(icon: Icon(Icons.auto_stories_rounded), label: "خلاصه دروس"),
          NavigationDestination(icon: Icon(Icons.manage_search_rounded), label: "جستجوی درسی"),
          NavigationDestination(icon: Icon(Icons.quiz_rounded), label: "آزمون‌ساز"),
          NavigationDestination(icon: Icon(Icons.analytics_rounded), label: "کارنامه"),
        ],
      ),
    );
  }

  Widget _buildCurrentTab() {
    switch (_selectedIndex) {
      case 0:
        return _buildDashboardAndCourses();
      case 1:
        return NotesModule(notes: _notes, onProgressChanged: _refreshActivityStats);
      case 2:
        return SmartAssistantScreen(
          notes: _notes,
          flashcards: _flashcards,
          questions: _questions,
          descriptive: _descriptive,
        );
      case 3:
        return QuizModule(questions: _questions, directMode: false, onProgressChanged: _refreshActivityStats);
      case 4:
        return AnalyticsReportScreen(
          questions: _questions,
          audios: const [],
          onProgressReset: _refreshActivityStats,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildDashboardAndCourses() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final hasGeneralContent = _hasGeneralContentCache;

    final baseCourses = CurriculumData.courses.where((c) => c.packId != 'GENERAL' || hasGeneralContent).toList();
    final visibleCourses = _selectedGrade == 'همه دروس'
        ? baseCourses
        : baseCourses.where((c) => c.grade == _selectedGrade).toList();

    final wrongCount = (_activity.totalAnsweredTests - _activity.totalCorrectTests).clamp(0, 99999);
    final engCards = _flashcards.where((c) => CurriculumData.isEnglishFlashcard(c.bookName, c.tag)).toList();
    final engVocabCount = engCards.length;

    // تغییر خودکار نکته طلایی با هر بار باز شدن برنامه (بدون نمایش رفرنس درس و پودمان)
    final List<String> tipPool = [];
    final specCards = _flashcards
        .where((c) => !CurriculumData.isEnglishFlashcard(c.bookName, c.tag))
        .toList();
    if (specCards.isNotEmpty) {
      for (final c in specCards) {
        tipPool.add("${c.front.trim()}\n✅ ${c.back.trim()}");
      }
    } else if (_cloudTips.isNotEmpty) {
      tipPool.addAll(_cloudTips);
    } else {
      tipPool.addAll(CurriculumData.dailyGoldenTips);
    }
    final todayTip = tipPool[(_launchTipSeed + _tipOffset) % tipPool.length];

    return LayoutBuilder(
      builder: (context, constraints) {
        final int gridCols = constraints.maxWidth >= 820 ? 3 : (constraints.maxWidth >= 520 ? 2 : 1);

        Widget glassActionBtn({
          required IconData icon,
          required String label,
          required Color tint,
          required VoidCallback onTap,
        }) {
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: tint.withOpacity(isDark ? 0.24 : 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: tint.withOpacity(0.65), width: 1.2),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 17, color: isDark ? Colors.amber : tint),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isDark ? Colors.white : tint),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ۱. باکس شیشه‌ای و بزرگ نکته طلایی روز (اتوماتیک با هر بار باز شدن تغییر می‌کند)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withOpacity(0.06) : Colors.white.withOpacity(0.92),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.55), width: 1.4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.lightbulb_rounded, color: Color(0xFFF59E0B), size: 22),
                            SizedBox(width: 8),
                            Text("نکته طلایی", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFFF59E0B))),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: () => setState(() => _tipOffset++),
                          icon: const Icon(Icons.refresh_rounded, size: 15, color: Colors.amber),
                          label: const Text("نکته بعدی", style: TextStyle(fontSize: 11.5, color: Colors.amber)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      todayTip,
                      style: const TextStyle(fontSize: 13.5, height: 1.8, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // یادآور مرورهای امروز (صبح و عصر) + زنجیره مطالعه و نشان‌ها
              Builder(
                builder: (_) {
                  final hour = DateTime.now().hour;
                  final isMorning = hour < 14;
                  final sessionGreeting = isMorning
                      ? "یادآور مرور صبحگاهی امروز"
                      : "یادآور مرور عصرگاهی امروز";
                  final sessionIcon = isMorning ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded;

                  final List<String> earnedBadges = [];
                  if (_currentStudyStreak >= 3) earnedBadges.add("نشان استمرار ۳ روزه");
                  if (_currentStudyStreak >= 7) earnedBadges.add("نشان قهرمان هفته");
                  if (_weeklyPlanPercent >= 100 && _weeklyPlanPercent > 0) earnedBadges.add("تکمیل ۱۰۰٪ برنامه");
                  if (_overallProgressPercent >= 50) earnedBadges.add("تسلط نیمه‌راه");

                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isMorning
                            ? [const Color(0xFF1E3A8A).withOpacity(0.32), const Color(0xFF0F766E).withOpacity(0.28)]
                            : [const Color(0xFF312E81).withOpacity(0.35), const Color(0xFF881337).withOpacity(0.28)],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.amber.withOpacity(0.45)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(sessionIcon, color: Colors.amber, size: 20),
                                const SizedBox(width: 7),
                                Text(sessionGreeting, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.amber)),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B).withOpacity(0.2),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.local_fire_department_rounded, color: Colors.amber, size: 15),
                                  const SizedBox(width: 4),
                                  Text(
                                    "زنجیره مطالعه: $_currentStudyStreak روز (رکورد: $_bestStudyStreak)",
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.amber),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "مرورهای سررسیدشده امروز: $_dueLeitnerCount کارت لایتنر • $_dueEbbinghausCount نکته ابینگهاوس • $_todayPlanRemainingCount برنامه باقی‌مانده امروز",
                          style: const TextStyle(fontSize: 12, height: 1.6),
                        ),
                        if (earnedBadges.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: earnedBadges
                                .map((b) => Chip(
                                      visualDensity: VisualDensity.compact,
                                      avatar: const Icon(Icons.military_tech_rounded, color: Colors.amber, size: 16),
                                      label: Text(b, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                    ))
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),

              const SizedBox(height: 16),

              // ۲. کارت شیشه‌ای پیشرفت کلی + نقشه استمرار + شبکه دسترسی سریع
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.42), width: 1.3),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.pie_chart_rounded, color: Color(0xFFF59E0B), size: 21),
                            SizedBox(width: 8),
                            Text("پیشرفت کلی و استمرار مطالعه", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: const Color(0xFF10B981).withOpacity(0.16), borderRadius: BorderRadius.circular(20)),
                          child: Text("دقت آزمون‌ها: ${_activity.accuracyPercent.round()}٪", style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF10B981))),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        SizedBox(
                          width: 78,
                          height: 78,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CircularProgressIndicator(
                                value: (_overallProgressPercent / 100.0).clamp(0.0, 1.0),
                                strokeWidth: 8,
                                backgroundColor: const Color(0xFF10B981).withOpacity(0.18),
                                valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF10B981)),
                              ),
                              Center(
                                child: Text(
                                  "${_overallProgressPercent.round()}٪",
                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF10B981)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text("پیشرفت کل دروس کنکور", style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 5),
                              Text(
                                "تست صحیح: ${_activity.totalCorrectTests}/${_activity.totalQuestionsInScope} • خانه ۵ لایتنر: ${_activity.totalMasteredCards}/${_activity.totalFlashcardsInScope} • خلاصه: ${_activity.totalReadNotes}/${_activity.totalNotesInScope} • تشریحی: ${_activity.totalLearnedDescriptive}/${_activity.totalDescriptiveInScope}",
                                style: const TextStyle(fontSize: 11.5, color: Colors.grey, height: 1.5),
                              ),

                            ],
                          ),
                        ),
                      ],
                    ),

                    _buildHeatmapWidget(isDark),

                    const SizedBox(height: 14),

                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 3.1,
                      children: [
                        glassActionBtn(
                          icon: Icons.calendar_month_rounded,
                          label: "برنامه هفتگی (${_weeklyPlanPercent.round()}٪)",
                          tint: const Color(0xFF059669),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => WeeklyPlannerScreen(
                                  allQuestions: _questions,
                                  allFlashcards: _flashcards,
                                  allNotes: _notes,
                                  onProgressChanged: _refreshActivityStats,
                                ),
                              ),
                            ).then((_) => _refreshActivityStats());
                          },
                        ),
                        glassActionBtn(
                          icon: Icons.event_repeat_rounded,
                          label: "جدول مرور ابینگهاوس ($_dueEbbinghausCount)",
                          tint: const Color(0xFF0F766E),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => EbbinghausReviewScreen(
                                  allNotes: _notes,
                                  onProgressChanged: _refreshActivityStats,
                                ),
                              ),
                            ).then((_) => _refreshActivityStats());
                          },
                        ),
                        glassActionBtn(
                          icon: Icons.error_outline_rounded,
                          label: "باکس اشتباهات و دشوارها ($_difficultBoxTotalCount)",
                          tint: const Color(0xFFBE123C),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DifficultMistakesBoxScreen(
                                  allQuestions: _questions,
                                  allNotes: _notes,
                                  allFlashcards: _flashcards,
                                  onProgressChanged: _refreshActivityStats,
                                ),
                              ),
                            ).then((_) => _refreshActivityStats());
                          },
                        ),
                        glassActionBtn(
                          icon: Icons.auto_awesome_rounded,
                          label: "آزمون هوشمند",
                          tint: const Color(0xFF881337),
                          onTap: _startSmartWeaknessExam,
                        ),
                        glassActionBtn(
                          icon: Icons.style_rounded,
                          label: "جعبه لایتنر (${specCards.length})",
                          tint: const Color(0xFF1E3A8A),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => Scaffold(
                                  appBar: AppBar(title: const Text("جعبه لایتنر هوشمند")),
                                  body: LeitnerFlashcardsModule(flashcards: specCards, initialCategory: 'تخصصی'),
                                ),
                              ),
                            ).then((_) => _refreshActivityStats());
                          },
                        ),
                        glassActionBtn(
                          icon: Icons.translate_rounded,
                          label: "لایتنر زبان ($engVocabCount)",
                          tint: const Color(0xFFD97706),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => Scaffold(
                                  appBar: AppBar(title: const Text("جعبه لایتنر لغات زبان")),
                                  body: LeitnerFlashcardsModule(flashcards: engCards, initialCategory: 'لغات زبان'),
                                ),
                              ),
                            ).then((_) => _refreshActivityStats());
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // ۳. بخش پایه‌ها (۳×۲ دست‌نخورده)
              const Text("بخش‌ها و پایه‌های آموزشی:", style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  mainAxisExtent: 46,
                ),
                itemCount: CurriculumData.grades.length,
                itemBuilder: (context, idx) {
                  final g = CurriculumData.grades[idx];
                  final selected = _selectedGrade == g;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      await ProgressService.setSelectedGrade(g);
                      setState(() => _selectedGrade = g);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        gradient: selected ? const LinearGradient(colors: [Color(0xFF1E3A8A), Color(0xFF881337)]) : null,
                        color: selected ? null : Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: selected ? Colors.amber : Colors.grey.withOpacity(0.32), width: selected ? 1.5 : 1.0),
                      ),
                      child: Text(
                        g,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                          color: selected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                        ),
                      ),
                    ),
                  );
                },
              ),

              const SizedBox(height: 16),

              // ۴. کارت‌های دروس (دست‌نخورده)
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: gridCols,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  mainAxisExtent: 158,
                ),
                itemCount: visibleCourses.length,
                itemBuilder: (context, idx) {
                  final course = visibleCourses[idx];
                  final bool isComingSoon = course.packId == 'GENERAL';
                  final isPackUnlocked = course.isCounseling || _unlockedPacks.contains(course.packId);
                  final activeCount = _countActiveModulesForCourse(course);

                  String statusText;
                  if (isComingSoon) {
                    statusText = "به زودی ...";
                  } else if (course.isCounseling) {
                    statusText = activeCount > 0 ? "$activeCount مطلب و فایل صوتی فعال" : "مطالب آموزشی و فایل صوتی مشاوره‌ای";
                  } else if (!isPackUnlocked) {
                    statusText = "قفل — لمس برای فعال‌سازی پایه";
                  } else if (course.isPastKonkur) {
                    statusText = activeCount > 0 ? "$activeCount آزمون شبیه‌ساز فعال" : "باز است — فایل شبیه‌ساز را وارد کنید";
                  } else if (course.isEnglish) {
                    statusText = activeCount > 0 ? "بخش جامع فعال" : "باز است — فایل زبان را وارد کنید";
                  } else {
                    statusText = activeCount > 0 ? "$activeCount از ${course.modules.length} بخش فعال" : "باز است — فایل جامع پایه را وارد کنید";
                  }

                  return InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () {
                      if (isComingSoon) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("این بخش به زودی در آپدیت‌های آینده اضافه خواهد شد.")),
                        );
                        return;
                      }
                      if (course.isCounseling) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CounselingScreen(
                              course: course,
                              allNotes: _notes,
                              allAudios: _audios,
                              onImportUpdate: _importNewKonkorUpdate,
                              onProgressChanged: _refreshActivityStats,
                            ),
                          ),
                        ).then((_) => _refreshActivityStats());
                      } else if (course.isPastKonkur) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PastKonkurScreen(
                              course: course,
                              isPackUnlocked: isPackUnlocked,
                              allQuestions: _questions,
                              onUnlockPack: () => _openUnlockModal(course.packId),
                              onImportUpdate: _importNewKonkorUpdate,
                              onProgressChanged: _refreshActivityStats,
                            ),
                          ),
                        ).then((_) => _refreshActivityStats());
                      } else {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CourseModulesScreen(
                              course: course,
                              isPackUnlocked: isPackUnlocked,
                              allQuestions: _questions,
                              allDescriptive: _descriptive,
                              allFlashcards: _flashcards,
                              allNotes: _notes,
                              allAudios: _audios,
                              onUnlockPack: () => _openUnlockModal(course.packId),
                              onImportUpdate: _importNewKonkorUpdate,
                              onProgressChanged: _refreshActivityStats,
                            ),
                          ),
                        ).then((_) => _refreshActivityStats());
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isPackUnlocked ? course.accentColor : course.accentColor.withOpacity(0.32),
                          width: isPackUnlocked ? 1.8 : 1.1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(color: course.accentColor.withOpacity(0.2), borderRadius: BorderRadius.circular(8)),
                                child: Text(course.grade, style: TextStyle(fontSize: 11, color: course.accentColor, fontWeight: FontWeight.bold)),
                              ),
                              Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(color: course.accentColor.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
                                child: Icon(course.icon, color: course.accentColor, size: 22),
                              ),
                            ],
                          ),
                          Text(
                            course.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, height: 1.45),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Icon(
                                      isComingSoon
                                          ? Icons.schedule_rounded
                                          : (isPackUnlocked ? Icons.check_circle_rounded : Icons.lock_outline_rounded),
                                      size: 14,
                                      color: isComingSoon
                                          ? Colors.amberAccent
                                          : (isPackUnlocked ? const Color(0xFF10B981) : const Color(0xFFF59E0B)),
                                    ),
                                    const SizedBox(width: 5),
                                    Expanded(
                                      child: Text(
                                        statusText,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: isComingSoon
                                              ? Colors.amberAccent
                                              : (isPackUnlocked ? const Color(0xFF10B981) : const Color(0xFFF59E0B)),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.arrow_forward_ios_rounded, size: 13, color: Colors.grey),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
