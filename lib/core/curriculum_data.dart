import 'package:flutter/material.dart';

class ModuleSpec {
  final int number;
  final String key; // '1', '2', '3', '4', '5', '5_boys', '5_girls', 'all'
  final String label;
  final String title;
  final String shortNum;

  const ModuleSpec({
    required this.number,
    required this.key,
    required this.label,
    required this.title,
    required this.shortNum,
  });
}

class CourseInfo {
  final String id;
  final String packId; // 'pack_10' | 'pack_11' | 'pack_12' | 'pack_gold' | 'COUNSELING'
  final String title;
  final String grade;
  final IconData icon;
  final Color accentColor;
  final List<String> keywords;
  final List<ModuleSpec> modules;
  final bool isPastKonkur;
  final bool isEnglish;
  final bool isCounseling;

  const CourseInfo({
    required this.id,
    required this.packId,
    required this.title,
    required this.grade,
    required this.icon,
    required this.accentColor,
    required this.keywords,
    required this.modules,
    this.isPastKonkur = false,
    this.isEnglish = false,
    this.isCounseling = false,
  });
}

class CurriculumData {
  // ۴ بسته اصلی دارای قفل سخت‌افزاری + مشاوره رایگان
  static const Map<String, String> packTitles = {
    'pack_10': 'بسته دروس تخصصی پایه دهم',
    'pack_11': 'بسته دروس تخصصی پایه یازدهم',
    'pack_12': 'بسته دروس تخصصی پایه دوازدهم',
    'pack_gold': 'بسته جامع طلایی',
    'COUNSELING': 'مشاوره تحصیلی و برنامه‌ریزی (رایگان)',
  };

  // بخش‌های رایگان هدیه که با فعال‌سازی هر یک از ۴ بسته اصلی باز می‌شوند
  static const Set<String> freeBonusCourseIds = {
    'academic_counseling', // مشاوره تحصیلی
    'eng_general',         // زبان عمومی
    'eng_specialized',     // زبان تخصصی
    'past_konkur',         // آزمون‌های شبیه‌ساز کنکور
    'g10_basic_tech',      // دانش فنی پایه دهم
  };

  // ۶ دکمه در چیدمان دقیق دو ردیف سه‌تایی (۳×۲)
  static const List<String> grades = [
    'همه دروس',
    'پایه دهم',
    'پایه یازدهم',
    'پایه دوازدهم',
    'زبان انگلیسی',
    'شبیه‌ساز کنکور',
  ];

  // بخش کنکور: ۶ سال اخیر کنکور + ۵ کنکور آزمایشی
  static const List<String> defaultKonkurYears = [
    '1405', '1404', '1403', '1402', '1401', '1400',
  ];

  static const List<String> defaultMockExams = [
    'کنکور آزمایشی شماره ۱',
    'کنکور آزمایشی شماره ۲',
    'کنکور آزمایشی شماره ۳',
    'کنکور آزمایشی شماره ۴',
    'کنکور آزمایشی شماره ۵',
  ];

  static const List<String> dailyGoldenTips = [
    'در کنکور کاردانی هنرستان، شایستگی‌های فنی ضریب ۴ دارند؛ تسلط بر پودمان‌های تخصصی، کلید اصلی رتبه‌های زیر ۵۰۰ است.',
    'در درس پرورش مهارت‌های جسمانی پایه دهم، پودمان ۱ تا ۴ مشترک و پودمان ۵ برای پسران کشتی و برای دختران ایروبیک است.',
    'مرور مستمر تست‌های اشتباه‌زده در آزمون هوشمند، سرعت یادگیری شما را تا ۲ برابر افزایش می‌دهد.',
    'در دانش فنی تخصصی، تفاوت بین رشد حرکتی، تکامل حرکتی و یادگیری حرکتی از پرتکرارترین سوالات کنکور است.',
    'برای تسلط بر لغات زبان انگلیسی تخصصی تربیت بدنی، روزانه ۱۵ دقیقه کارت‌های جعبه لایتنر زبان را مرور کنید.',
  ];

  static const List<ModuleSpec> _defaultFiveModules = [
    ModuleSpec(number: 1, key: '1', label: 'پودمان ۱', title: 'پودمان اول', shortNum: '۱'),
    ModuleSpec(number: 2, key: '2', label: 'پودمان ۲', title: 'پودمان دوم', shortNum: '۲'),
    ModuleSpec(number: 3, key: '3', label: 'پودمان ۳', title: 'پودمان سوم', shortNum: '۳'),
    ModuleSpec(number: 4, key: '4', label: 'پودمان ۴', title: 'پودمان چهارم', shortNum: '۴'),
    ModuleSpec(number: 5, key: '5', label: 'پودمان ۵', title: 'پودمان پنجم', shortNum: '۵'),
  ];

  static const List<CourseInfo> courses = [
    // ================= پایه دهم (pack_10) =================
    CourseInfo(
      id: 'g10_physical',
      packId: 'pack_10',
      title: 'پرورش مهارت‌های جسمانی، حرکتی',
      grade: 'پایه دهم',
      icon: Icons.directions_run_rounded,
      accentColor: Color(0xFF3B82F6),
      keywords: ['جسمانی', 'پرورش مهارت', 'بدنسازی', 'ژیمناستیک', 'دو و میدانی', 'شنا', 'کشتی', 'ایروبیک'],
      modules: [
        ModuleSpec(number: 1, key: '1', label: 'پودمان ۱ (مشترک)', title: 'آمادگی جسمانی (بدنسازی عمومی)', shortNum: '۱'),
        ModuleSpec(number: 2, key: '2', label: 'پودمان ۲ (مشترک)', title: 'ژیمناستیک', shortNum: '۲'),
        ModuleSpec(number: 3, key: '3', label: 'پودمان ۳ (مشترک)', title: 'دو و میدانی', shortNum: '۳'),
        ModuleSpec(number: 4, key: '4', label: 'پودمان ۴ (مشترک)', title: 'شنا', shortNum: '۴'),
        ModuleSpec(number: 5, key: '5_boys', label: 'پودمان ۵ (پسران)', title: 'آموزش مهارت‌های فنی کشتی', shortNum: '۵ پسران'),
        ModuleSpec(number: 5, key: '5_girls', label: 'پودمان ۵ (دختران)', title: 'آموزش مهارت‌ها و تمرینات ایروبیک', shortNum: '۵ دختران'),
      ],
    ),
    CourseInfo(
      id: 'g10_agility',
      packId: 'pack_10',
      title: 'توسعه مهارت‌های چابکی - ذهنی',
      grade: 'پایه دهم',
      icon: Icons.psychology_rounded,
      accentColor: Color(0xFF06B6D4),
      keywords: ['چابکی', 'ذهنی'],
      modules: _defaultFiveModules,
    ),
    CourseInfo(
      id: 'g10_basic_tech',
      packId: 'pack_10',
      title: 'دانش فنی پایه',
      grade: 'پایه دهم',
      icon: Icons.architecture_rounded,
      accentColor: Color(0xFF14B8A6),
      keywords: ['دانش فنی پایه', 'فنی پایه'],
      modules: [
        ModuleSpec(number: 1, key: '1', label: 'پودمان ۱', title: 'مبانی بنیادی', shortNum: '۱'),
        ModuleSpec(number: 2, key: '2', label: 'پودمان ۲', title: 'مبانی علوم پایه', shortNum: '۲'),
        ModuleSpec(number: 3, key: '3', label: 'پودمان ۳', title: 'مبانی ساختار اماکن ورزشی', shortNum: '۳'),
        ModuleSpec(number: 4, key: '4', label: 'پودمان ۴', title: 'مبانی اندازه‌گیری و ارزشیابی', shortNum: '۴'),
        ModuleSpec(number: 5, key: '5', label: 'پودمان ۵', title: 'مبانی ارتباطات و رسانه‌های ورزشی', shortNum: '۵'),
      ],
    ),

    // ================= پایه یازدهم (pack_11) =================
    CourseInfo(
      id: 'g11_ball',
      packId: 'pack_11',
      title: 'توسعه مهارت‌های حرکتی با توپ',
      grade: 'پایه یازدهم',
      icon: Icons.sports_basketball_rounded,
      accentColor: Color(0xFFEA580C),
      keywords: ['با توپ', 'حرکتی با توپ'],
      modules: [
        ModuleSpec(number: 1, key: '1', label: 'پودمان ۱', title: 'والیبال', shortNum: '۱'),
        ModuleSpec(number: 2, key: '2', label: 'پودمان ۲', title: 'هندبال', shortNum: '۲'),
        ModuleSpec(number: 3, key: '3', label: 'پودمان ۳', title: 'فوتسال', shortNum: '۳'),
        ModuleSpec(number: 4, key: '4', label: 'پودمان ۴', title: 'فوتبال', shortNum: '۴'),
        ModuleSpec(number: 5, key: '5', label: 'پودمان ۵', title: 'بسکتبال', shortNum: '۵'),
      ],
    ),
    CourseInfo(
      id: 'g11_combat',
      packId: 'pack_11',
      title: 'توسعه مهارت‌های رزمی، هدفی',
      grade: 'پایه یازدهم',
      icon: Icons.sports_martial_arts_rounded,
      accentColor: Color(0xFFF59E0B),
      keywords: ['رزمی', 'هدفی'],
      modules: [
        ModuleSpec(number: 1, key: '1', label: 'پودمان ۱', title: 'تیر و کمان', shortNum: '۱'),
        ModuleSpec(number: 2, key: '2', label: 'پودمان ۲', title: 'تیراندازی', shortNum: '۲'),
        ModuleSpec(number: 3, key: '3', label: 'پودمان ۳', title: 'کاراته', shortNum: '۳'),
        ModuleSpec(number: 4, key: '4', label: 'پودمان ۴', title: 'پینت‌بال', shortNum: '۴'),
        ModuleSpec(number: 5, key: '5', label: 'پودمان ۵', title: 'تکواندو', shortNum: '۵'),
      ],
    ),

    // ================= پایه دوازدهم (pack_12) =================
    CourseInfo(
      id: 'g12_tech',
      packId: 'pack_12',
      title: 'دانش فنی تخصصی تربیت بدنی',
      grade: 'پایه دوازدهم',
      icon: Icons.menu_book_rounded,
      accentColor: Color(0xFFBE123C),
      keywords: ['دانش فنی تخصصی', 'فنی تخصصی'],
      modules: [
        ModuleSpec(number: 1, key: '1', label: 'پودمان ۱', title: 'کاربرد رشد حرکتی در ورزش', shortNum: '۱'),
        ModuleSpec(number: 2, key: '2', label: 'پودمان ۲', title: 'کاربرد ورزش در توسعه مفاهیم تربیتی', shortNum: '۲'),
        ModuleSpec(number: 3, key: '3', label: 'پودمان ۳', title: 'توسعه ارتباطات کلامی در محیط‌های ورزشی بین‌المللی', shortNum: '۳'),
        ModuleSpec(number: 4, key: '4', label: 'پودمان ۴', title: 'کاربرد آزمون‌های ورزشی', shortNum: '۴'),
        ModuleSpec(number: 5, key: '5', label: 'پودمان ۵', title: 'تجزیه‌وتحلیل تکنیک‌های ورزشی', shortNum: '۵'),
      ],
    ),
    CourseInfo(
      id: 'g12_health',
      packId: 'pack_12',
      title: 'توسعه سلامت و سبک زندگی با ورزش',
      grade: 'پایه دوازدهم',
      icon: Icons.favorite_rounded,
      accentColor: Color(0xFF22C55E),
      keywords: ['سلامت', 'سبک زندگی'],
      modules: [
        ModuleSpec(number: 1, key: '1', label: 'پودمان ۱', title: 'برنامه‌ریزی ورزش‌ها و بازی‌های سنتی', shortNum: '۱'),
        ModuleSpec(number: 2, key: '2', label: 'پودمان ۲', title: 'روان‌شناسی ورزشی', shortNum: '۲'),
        ModuleSpec(number: 3, key: '3', label: 'پودمان ۳', title: 'برنامه‌ریزی تغذیه ورزشی', shortNum: '۳'),
        ModuleSpec(number: 4, key: '4', label: 'پودمان ۴', title: 'برنامه‌ریزی ورزش برای سطوح مختلف سلامت', shortNum: '۴'),
        ModuleSpec(number: 5, key: '5', label: 'پودمان ۵', title: 'برنامه‌ریزی ورزش در فضاهای سرپوشیده و روباز', shortNum: '۵'),
      ],
    ),
    CourseInfo(
      id: 'g12_corrective',
      packId: 'pack_12',
      title: 'عملیات تکمیلی - اصلاحی ورزش‌ها',
      grade: 'پایه دوازدهم',
      icon: Icons.accessibility_new_rounded,
      accentColor: Color(0xFF8B5CF6),
      keywords: ['تکمیلی', 'اصلاحی'],
      modules: [
        ModuleSpec(number: 1, key: '1', label: 'پودمان ۱', title: 'برنامه‌ریزی تمرین', shortNum: '۱'),
        ModuleSpec(number: 2, key: '2', label: 'پودمان ۲', title: 'پیشگیری از آسیب‌های ورزشی', shortNum: '۲'),
        ModuleSpec(number: 3, key: '3', label: 'پودمان ۳', title: 'جدول مسابقات ورزشی', shortNum: '۳'),
        ModuleSpec(number: 4, key: '4', label: 'پودمان ۴', title: 'پیکرسنجی', shortNum: '۴'),
        ModuleSpec(number: 5, key: '5', label: 'پودمان ۵', title: 'بدنسازی مدرن', shortNum: '۵'),
      ],
    ),

    // ================= زبان عمومی و زبان تخصصی (pack_gold — رایگان همراه بسته‌ها) =================
    CourseInfo(
      id: 'eng_general',
      packId: 'pack_gold',
      title: 'زبان عمومی',
      grade: 'زبان انگلیسی',
      icon: Icons.translate_rounded,
      accentColor: Color(0xFF0EA5E9),
      keywords: ['زبان عمومی', 'عمومی'],
      modules: [
        ModuleSpec(number: 1, key: 'all', label: 'بخش جامع', title: 'مجموعه کامل زبان عمومی', shortNum: 'جامع'),
      ],
      isEnglish: true,
    ),
    CourseInfo(
      id: 'eng_specialized',
      packId: 'pack_gold',
      title: 'زبان تخصصی',
      grade: 'زبان انگلیسی',
      icon: Icons.menu_book_rounded,
      accentColor: Color(0xFF0284C7),
      keywords: ['زبان تخصصی', 'تخصصی', 'انگلیسی'],
      modules: [
        ModuleSpec(number: 1, key: 'all', label: 'بخش جامع', title: 'مجموعه کامل زبان تخصصی', shortNum: 'جامع'),
      ],
      isEnglish: true,
    ),

    // ================= شبیه‌ساز کنکور (pack_gold — رایگان همراه بسته‌ها) =================
    CourseInfo(
      id: 'past_konkur',
      packId: 'pack_gold',
      title: 'شبیه‌ساز کنکور و ۱۰ سال گذشته',
      grade: 'شبیه‌ساز کنکور',
      icon: Icons.history_edu_rounded,
      accentColor: Color(0xFFD97706),
      keywords: ['کنکور', 'شبیه ساز', 'شبیه‌ساز', 'سال های گذشته', 'سال‌های گذشته'],
      modules: _defaultFiveModules,
      isPastKonkur: true,
    ),

    // ================= دروس غیرفنی (۴ زیرمجموعه — به زودی) =================
    CourseInfo(
      id: 'non_technical_courses',
      packId: 'pack_gold',
      title: 'دروس غیرفنی',
      grade: 'همه دروس',
      icon: Icons.rule_folder_rounded,
      accentColor: Color(0xFFEC4899),
      keywords: ['غیرفنی', 'غیر فنی', 'الزامات محیط کار', 'اخلاق حرفه‌ای'],
      modules: [
        ModuleSpec(number: 1, key: '1', label: 'بخش ۱', title: 'مبحث اول (به زودی ...)', shortNum: '۱'),
        ModuleSpec(number: 2, key: '2', label: 'بخش ۲', title: 'مبحث دوم (به زودی ...)', shortNum: '۲'),
        ModuleSpec(number: 3, key: '3', label: 'بخش ۳', title: 'مبحث سوم (به زودی ...)', shortNum: '۳'),
        ModuleSpec(number: 4, key: '4', label: 'بخش ۴', title: 'مبحث چهارم (به زودی ...)', shortNum: '۴'),
      ],
    ),

    // ================= دروس پایه (۵ زیرمجموعه — به زودی) =================
    CourseInfo(
      id: 'foundational_courses',
      packId: 'pack_gold',
      title: 'دروس پایه',
      grade: 'همه دروس',
      icon: Icons.calculate_rounded,
      accentColor: Color(0xFF6366F1),
      keywords: ['دروس پایه', 'پایه', 'ریاضی', 'فیزیک'],
      modules: [
        ModuleSpec(number: 1, key: '1', label: 'بخش ۱', title: 'مبحث اول (به زودی ...)', shortNum: '۱'),
        ModuleSpec(number: 2, key: '2', label: 'بخش ۲', title: 'مبحث دوم (به زودی ...)', shortNum: '۲'),
        ModuleSpec(number: 3, key: '3', label: 'بخش ۳', title: 'مبحث سوم (به زودی ...)', shortNum: '۳'),
        ModuleSpec(number: 4, key: '4', label: 'بخش ۴', title: 'مبحث چهارم (به زودی ...)', shortNum: '۴'),
        ModuleSpec(number: 5, key: '5', label: 'بخش ۵', title: 'مبحث پنجم (به زودی ...)', shortNum: '۵'),
      ],
    ),

    // ================= مشاوره تحصیلی (COUNSELING - رایگان) =================
    CourseInfo(
      id: 'academic_counseling',
      packId: 'COUNSELING',
      title: 'مشاوره تحصیلی و برنامه‌ریزی',
      grade: 'مشاوره تحصیلی',
      icon: Icons.school_rounded,
      accentColor: Color(0xFF10B981),
      keywords: ['مشاوره', 'روش مطالعه', 'تست زنی', 'تست‌زنی', 'برنامه ریزی مطالعه', 'برنامه‌ریزی مطالعه'],
      modules: [
        ModuleSpec(number: 1, key: 'all', label: 'مشاوره', title: 'روش‌های مطالعه، تست‌زنی و برنامه‌ریزی کنکور', shortNum: 'جامع'),
      ],
      isCounseling: true,
    ),
  ];

  static String normalizePackId(String rawPackId) {
    final key = rawPackId.trim();
    switch (key.toUpperCase()) {
      case 'PACK_10':
      case 'GRADE10':
        return 'pack_10';
      case 'PACK_11':
      case 'GRADE11':
        return 'pack_11';
      case 'PACK_12':
      case 'GRADE12':
        return 'pack_12';
      case 'PACK_GOLD':
      case 'ALL':
      case 'ENGLISH':
      case 'KONKUR':
      case 'GENERAL':
        return 'pack_gold';
      case 'COUNSELING':
        return 'COUNSELING';
      default:
        return key;
    }
  }

  static bool isCourseFreeBonus(String courseId) {
    return freeBonusCourseIds.contains(courseId);
  }

  static bool isCourseUnlocked({
    required CourseInfo course,
    required Set<String> activePackIds,
  }) {
    if (course.isCounseling || isCourseFreeBonus(course.id)) {
      return true;
    }

    final normalizedActive = activePackIds.map(normalizePackId).toSet();
    if (normalizedActive.contains('pack_gold')) {
      return true;
    }

    final targetPack = normalizePackId(course.packId);
    return normalizedActive.contains(targetPack);
  }

  static String normalizeFa(String input) {
    return input
        .replaceAll('ي', 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll('‌', ' ')
        .replaceAll('،', ' ')
        .replaceAll('-', ' ')
        .replaceAll('(', ' ')
        .replaceAll(')', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String toEnDigits(String input) {
    return input
        .replaceAll('۰', '0')
        .replaceAll('۱', '1')
        .replaceAll('۲', '2')
        .replaceAll('۳', '3')
        .replaceAll('۴', '4')
        .replaceAll('۵', '5')
        .replaceAll('۶', '6')
        .replaceAll('۷', '7')
        .replaceAll('۸', '8')
        .replaceAll('۹', '9');
  }

  static String toFaDigits(String input) {
    return input
        .replaceAll('0', '۰')
        .replaceAll('1', '۱')
        .replaceAll('2', '۲')
        .replaceAll('3', '۳')
        .replaceAll('4', '۴')
        .replaceAll('5', '۵')
        .replaceAll('6', '۶')
        .replaceAll('7', '۷')
        .replaceAll('8', '۸')
        .replaceAll('9', '۹');
  }

  static bool matchesCourse(String rawBookName, CourseInfo course) {
    final normBook = normalizeFa(rawBookName);
    if (normBook.isEmpty) return false;
    final normTitle = normalizeFa(course.title);
    if (normBook == normTitle || normBook.contains(normTitle) || normTitle.contains(normBook)) {
      return true;
    }
    // تفکیک دقیق دانش فنی پایه (دهم) از دانش فنی تخصصی (دوازدهم)
    if (course.id == 'g10_basic_tech') {
      return normBook.contains('دانش فنی') && normBook.contains('پایه');
    }
    if (course.id == 'g12_tech') {
      return normBook.contains('دانش فنی') && !normBook.contains('پایه');
    }
    if (course.id == 'eng_general') {
      return normBook.contains('زبان عمومی') || (normBook.contains('عمومی') && normBook.contains('زبان'));
    }
    if (course.id == 'eng_specialized') {
      return normBook.contains('زبان تخصصی') || (normBook.contains('تخصصی') && normBook.contains('زبان')) || (normBook.contains('انگلیسی') && !normBook.contains('عمومی'));
    }
    if (course.isPastKonkur) {
      return normBook.contains('کنکور') || normBook.contains('شبیه ساز');
    }
    if (course.isCounseling) {
      return normBook.contains('مشاوره') || normBook.contains('روش مطالعه') || normBook.contains('برنامه ریزی مطالعه');
    }
    for (final kw in course.keywords) {
      if (normBook.contains(normalizeFa(kw))) return true;
    }
    return false;
  }

  static bool matchesModuleSpec(String rawBookName, String rawMod, ModuleSpec spec) {
    if (spec.key == 'all') return true;
    final modNum = parseModuleNumber(rawMod);
    if (modNum != spec.number) return false;

    final combined = normalizeFa('$rawBookName $rawMod');
    if (spec.key == '5_boys') {
      return combined.contains('پسران') || combined.contains('کشتی') || (!combined.contains('دختران') && !combined.contains('ایروبیک'));
    }
    if (spec.key == '5_girls') {
      return combined.contains('دختران') || combined.contains('ایروبیک');
    }
    return true;
  }

  static bool isEnglishFlashcard(String bookName, String tag) {
    final b = normalizeFa(bookName);
    final t = normalizeFa(tag);
    return b.contains('انگلیسی') || b.contains('زبان') || t.contains('لغت') || t.contains('انگلیسی') || t.contains('زبان');
  }

  static int parseModuleNumber(String rawMod) {
    final s = toEnDigits(normalizeFa(rawMod));
    if (s.contains('1') && !RegExp(r'1[34]\d\d').hasMatch(s)) return 1;
    if (s.contains('اول') || s.contains('یکم')) return 1;
    if (s.contains('2') && !RegExp(r'1[34]\d\d').hasMatch(s)) return 2;
    if (s.contains('دوم')) return 2;
    if (s.contains('3') && !RegExp(r'1[34]\d\d').hasMatch(s)) return 3;
    if (s.contains('سوم')) return 3;
    if (s.contains('4') && !RegExp(r'1[34]\d\d').hasMatch(s)) return 4;
    if (s.contains('چهارم')) return 4;
    if (s.contains('5') && !RegExp(r'1[34]\d\d').hasMatch(s)) return 5;
    if (s.contains('پنجم')) return 5;
    return 0;
  }

  static String extractKonkurYear(String rawModuleOrBook) {
    final s = toEnDigits(normalizeFa(rawModuleOrBook));
    final m = RegExp(r'(13\d{2}|14\d{2})').firstMatch(s);
    if (m != null) return m.group(1)!;
    return '';
  }

  /// استخراج عنوان آزمون شبیه‌ساز یا سال کنکور
  static String extractSimulatorLabel(String rawModule, String rawBook) {
    final y = extractKonkurYear('$rawModule $rawBook');
    if (y.isNotEmpty) return 'کنکور سال ${toFaDigits(y)}';
    final cleanMod = rawModule.trim();
    if (cleanMod.isNotEmpty) return cleanMod;
    return 'آزمون شبیه‌ساز کنکور';
  }
}
