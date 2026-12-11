class ExamQuestion {
  final String code;
  final String bookName;
  final String moduleNumber;
  final String level;
  final String questionText;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final String testTrap;

  ExamQuestion({
    required this.code,
    required this.bookName,
    required this.moduleNumber,
    required this.level,
    required this.questionText,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    required this.testTrap,
  });

  factory ExamQuestion.fromMap(Map<String, dynamic> map) {
    final ans = int.tryParse(map['پاسخ']?.toString() ?? '1') ?? 1;
    return ExamQuestion(
      code: map['کد سوال']?.toString() ?? '${map.hashCode}',
      bookName: map['نام کتاب']?.toString() ?? '',
      moduleNumber: map['پودمان']?.toString() ?? '',
      level: map['سطح']?.toString() ?? 'متوسط',
      questionText: map['صورت سوال']?.toString() ?? '',
      options: [
        map['گزینه ۱']?.toString() ?? '',
        map['گزینه ۲']?.toString() ?? '',
        map['گزینه ۳']?.toString() ?? '',
        map['گزینه ۴']?.toString() ?? '',
      ],
      correctIndex: (ans - 1).clamp(0, 3),
      explanation: map['پاسخ تشریحی و کلید رد گزینه']?.toString() ?? '',
      testTrap: map['تله تستی']?.toString() ?? '',
    );
  }
}

class SmartFlashcard {
  final String code;
  final String bookName;
  final String moduleNumber;
  final String tag;
  final String front;
  final String back;
  final String exampleEn;
  final String exampleFa;

  SmartFlashcard({
    required this.code,
    required this.bookName,
    required this.moduleNumber,
    required this.tag,
    required this.front,
    required this.back,
    this.exampleEn = '',
    this.exampleFa = '',
  });

  factory SmartFlashcard.fromMap(Map<String, dynamic> map) {
    return SmartFlashcard(
      code: map['کد کارت']?.toString() ?? '${map.hashCode}',
      bookName: map['نام کتاب']?.toString() ?? '',
      moduleNumber: map['پودمان']?.toString() ?? '',
      tag: map['نوع برچسب']?.toString() ?? 'نکته طلایی',
      front: map['روی کارت']?.toString() ?? '',
      back: map['پشت کارت']?.toString() ?? '',
      exampleEn: map['جمله مثال']?.toString() ?? map['مثال انگلیسی']?.toString() ?? '',
      exampleFa: map['ترجمه مثال']?.toString() ?? map['ترجمه جمله']?.toString() ?? '',
    );
  }
}

class GoldenNote {
  final String code;
  final String bookName;
  final String moduleNumber;
  final String title;
  final String content;
  final String imageFileName;

  GoldenNote({
    required this.code,
    required this.bookName,
    required this.moduleNumber,
    required this.title,
    required this.content,
    required this.imageFileName,
  });

  factory GoldenNote.fromMap(Map<String, dynamic> map) {
    return GoldenNote(
      code: map['کد نکته']?.toString() ?? map['کد']?.toString() ?? '${map.hashCode}',
      bookName: map['نام کتاب']?.toString() ?? '',
      moduleNumber: map['پودمان']?.toString() ?? '',
      title: map['عنوان']?.toString() ?? map['تیتر']?.toString() ?? 'نکته طلایی و خلاصه پودمان',
      content: map['متن خلاصه']?.toString() ?? map['متن']?.toString() ?? map['شرح']?.toString() ?? '',
      imageFileName: map['نام فایل تصویر']?.toString() ?? map['تصویر']?.toString() ?? '',
    );
  }
}

class DescriptiveQuestion {
  final String code;
  final String bookName;
  final String moduleNumber;
  final String score;
  final String questionText;
  final String answerText;
  final String imageFileName;

  DescriptiveQuestion({
    required this.code,
    required this.bookName,
    required this.moduleNumber,
    required this.score,
    required this.questionText,
    required this.answerText,
    required this.imageFileName,
  });

  factory DescriptiveQuestion.fromMap(Map<String, dynamic> map) {
    return DescriptiveQuestion(
      code: map['کد سوال تشریحی']?.toString() ?? map['کد']?.toString() ?? '${map.hashCode}',
      bookName: map['نام کتاب']?.toString() ?? '',
      moduleNumber: map['پودمان']?.toString() ?? '',
      score: map['بارم']?.toString() ?? '۱ نمره',
      questionText: map['صورت سوال امتحانی']?.toString() ?? map['صورت سوال']?.toString() ?? '',
      answerText: map['پاسخ تشریحی استاندارد']?.toString() ?? map['پاسخ']?.toString() ?? '',
      imageFileName: map['نام فایل تصویر']?.toString() ?? map['تصویر']?.toString() ?? '',
    );
  }
}
