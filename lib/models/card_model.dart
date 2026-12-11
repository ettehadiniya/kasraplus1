class CardModel {
  final int? id;
  final String code;
  final String bookName;
  final String moduleNumber;
  final String tag;
  final String question;
  final String answer;
  final String exampleEn;
  final String exampleFa;
  final int box; // 0 = backlog (not yet admitted to box 1), 1..5 = Leitner boxes
  final int nextReviewAt; // epoch millis
  final int createdAt; // epoch millis
  final int correctStreak;
  final int isMastered; // 0 or 1

  const CardModel({
    this.id,
    required this.code,
    this.bookName = '',
    this.moduleNumber = '',
    this.tag = '',
    required this.question,
    required this.answer,
    this.exampleEn = '',
    this.exampleFa = '',
    this.box = 0,
    required this.nextReviewAt,
    required this.createdAt,
    this.correctStreak = 0,
    this.isMastered = 0,
  });

  CardModel copyWith({
    int? id,
    String? code,
    String? bookName,
    String? moduleNumber,
    String? tag,
    String? question,
    String? answer,
    String? exampleEn,
    String? exampleFa,
    int? box,
    int? nextReviewAt,
    int? createdAt,
    int? correctStreak,
    int? isMastered,
  }) {
    return CardModel(
      id: id ?? this.id,
      code: code ?? this.code,
      bookName: bookName ?? this.bookName,
      moduleNumber: moduleNumber ?? this.moduleNumber,
      tag: tag ?? this.tag,
      question: question ?? this.question,
      answer: answer ?? this.answer,
      exampleEn: exampleEn ?? this.exampleEn,
      exampleFa: exampleFa ?? this.exampleFa,
      box: box ?? this.box,
      nextReviewAt: nextReviewAt ?? this.nextReviewAt,
      createdAt: createdAt ?? this.createdAt,
      correctStreak: correctStreak ?? this.correctStreak,
      isMastered: isMastered ?? this.isMastered,
    );
  }

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'code': code,
      'book_name': bookName,
      'module_number': moduleNumber,
      'tag': tag,
      'question': question,
      'answer': answer,
      'example_en': exampleEn,
      'example_fa': exampleFa,
      'box': box,
      'next_review_at': nextReviewAt,
      'created_at': createdAt,
      'correct_streak': correctStreak,
      'is_mastered': isMastered,
    };
    if (id != null) {
      map['id'] = id;
    }
    return map;
  }

  factory CardModel.fromMap(Map<String, dynamic> map) {
    return CardModel(
      id: (map['id'] as num?)?.toInt(),
      code: map['code']?.toString() ?? '',
      bookName: map['book_name']?.toString() ?? '',
      moduleNumber: map['module_number']?.toString() ?? '',
      tag: map['tag']?.toString() ?? '',
      question: map['question']?.toString() ?? '',
      answer: map['answer']?.toString() ?? '',
      exampleEn: map['example_en']?.toString() ?? '',
      exampleFa: map['example_fa']?.toString() ?? '',
      box: (map['box'] as num?)?.toInt() ?? 0,
      nextReviewAt: (map['next_review_at'] as num?)?.toInt() ?? 0,
      createdAt: (map['created_at'] as num?)?.toInt() ?? 0,
      correctStreak: (map['correct_streak'] as num?)?.toInt() ?? 0,
      isMastered: (map['is_mastered'] as num?)?.toInt() ?? 0,
    );
  }
}
