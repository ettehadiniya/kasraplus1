import 'package:flutter/material.dart';
import '../core/curriculum_data.dart';
import '../models/content_models.dart';
import 'audio_player_module.dart';
import 'notes_module.dart';

class CounselingScreen extends StatelessWidget {
  final CourseInfo course;
  final List<GoldenNote> allNotes;
  final List<Map<String, dynamic>> allAudios;
  final Future<void> Function() onImportUpdate;
  final VoidCallback onProgressChanged;

  const CounselingScreen({
    super.key,
    required this.course,
    required this.allNotes,
    required this.allAudios,
    required this.onImportUpdate,
    required this.onProgressChanged,
  });

  static final List<GoldenNote> _defaultCounselingGuides = [
    GoldenNote(
      code: 'CNS-DEF-1',
      bookName: 'مشاوره تحصیلی',
      moduleNumber: '1',
      title: 'اصول طلایی برنامه‌ریزی مطالعه برای کنکور کاردانی تربیت بدنی',
      content:
          '۱. قانون ضرایب را جدی بگیرید: شایستگی‌های فنی ضریب ۴ دارند؛ بیش از نیمی از زمان مطالعه هفتگی خود را به دروس تخصصی و پودمان‌های کلیدی اختصاص دهید.\n'
          '۲. مطالعه در بازه‌های ۴۵ دقیقه‌ای با ۱۰ دقیقه استراحت، تمرکز ذهن را تا ۴۰٪ افزایش می‌دهد.\n'
          '۳. هر شب ۱۵ دقیقه را به مرور جعبه لایتنر و تست‌های اشتباه‌زده اختصاص دهید تا مطالب به حافظه بلندمدت منتقل شوند.',
      imageFileName: '',
    ),
    GoldenNote(
      code: 'CNS-DEF-2',
      bookName: 'مشاوره تحصیلی',
      moduleNumber: '1',
      title: 'تکنیک‌های حرفه‌ای تست‌زنی و مدیریت زمان در جلسه آزمون',
      content:
          '۱. در دور اول فقط به سوالاتی پاسخ دهید که در زیر ۴۵ ثانیه از پاسخ آن‌ها مطمئن هستید.\n'
          '۲. به دلیل نمره منفی کنکور، اگر بین بیش از دو گزینه شک دارید، سوال را نزده بگذارید.\n'
          '۳. پس از پایان هر آزمون در بخش «آزمون‌ساز» یا «شبیه‌ساز کنکور»، حتماً پاسخ تشریحی و تله‌های تستی سوالات غلط را تحلیل کنید.',
      imageFileName: '',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final loadedNotes = allNotes.where((n) => CurriculumData.matchesCourse(n.bookName, course)).toList();
    final loadedAudios = allAudios.where((a) => CurriculumData.matchesCourse(a['نام کتاب']?.toString() ?? '', course)).toList();

    final displayNotes = loadedNotes.isNotEmpty ? loadedNotes : _defaultCounselingGuides;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("مشاوره تحصیلی و برنامه‌ریزی", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              Text("روش‌های مطالعه، تست‌زنی، برنامه‌ریزی و فایل‌های صوتی", style: TextStyle(fontSize: 11, color: Colors.amber)),
            ],
          ),
          actions: [
            IconButton(
              tooltip: "بارگذاری بسته مشاوره (.konkor)",
              onPressed: () async {
                await onImportUpdate();
                if (context.mounted) Navigator.pop(context);
              },
              icon: const Icon(Icons.add_circle_outline, color: Colors.greenAccent),
            ),
          ],
          bottom: const TabBar(
            indicatorColor: Colors.amber,
            labelColor: Colors.amber,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(icon: Icon(Icons.menu_book_rounded), text: "مطالب آموزشی و برنامه‌ریزی"),
              Tab(icon: Icon(Icons.headphones_rounded), text: "فایل‌های صوتی مشاوره‌ای"),
            ],
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: TabBarView(
              children: [
                Column(
                  children: [
                    if (loadedNotes.isEmpty)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withOpacity(0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF10B981).withOpacity(0.5)),
                        ),
                        child: const Text(
                          "این بخش شامل مطالب پایه مشاوره‌ای است. با بارگذاری فایل بسته «مشاوره تحصیلی (.konkor)»، مقالات و برنامه‌های جدید آکادمی به صورت خودکار اینجا نمایش داده می‌شوند.",
                          style: TextStyle(fontSize: 12, height: 1.6),
                        ),
                      ),
                    Expanded(
                      child: NotesModule(
                        notes: displayNotes,
                        onProgressChanged: onProgressChanged,
                      ),
                    ),
                  ],
                ),
                loadedAudios.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.headphones_rounded, size: 54, color: Colors.amber),
                              const SizedBox(height: 12),
                              const Text(
                                "هنوز فایل صوتی مشاوره‌ای بارگذاری نشده است.",
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                "برای گوش دادن به پادکست‌های روش مطالعه، تست‌زنی و مدیریت استرس، فایل بسته مشاوره (.konkor) را بارگذاری کنید.",
                                style: TextStyle(fontSize: 12.5, color: Colors.grey, height: 1.6),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
                                onPressed: () async {
                                  await onImportUpdate();
                                  if (context.mounted) Navigator.pop(context);
                                },
                                icon: const Icon(Icons.upload_file_rounded),
                                label: const Text("بارگذاری فایل مشاوره (.konkor)"),
                              ),
                            ],
                          ),
                        ),
                      )
                    : AudioPlayerModule(audios: loadedAudios),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
