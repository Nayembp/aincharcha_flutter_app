class McqQuestion {
  final int id;
  final String question;
  final String option1;
  final String option2;
  final String option3;
  final String option4;
  final int? answer;
  final String? explanation;
  final int? subjectId;
  final int? topicId;
  int? userSelectedOption; // 1, 2, 3, 4

  McqQuestion({
    required this.id,
    required this.question,
    required this.option1,
    required this.option2,
    required this.option3,
    required this.option4,
    this.answer,
    this.explanation,
    this.subjectId,
    this.topicId,
    this.userSelectedOption,
  });

  static int? parseAnswer(dynamic val) {
    if (val == null) return null;
    final s = val.toString().trim().toLowerCase();
    if (s == '1' || s == 'option_1' || s == 'a' || s == 'ক') return 1;
    if (s == '2' || s == 'option_2' || s == 'b' || s == 'খ') return 2;
    if (s == '3' || s == 'option_3' || s == 'c' || s == 'গ') return 3;
    if (s == '4' || s == 'option_4' || s == 'd' || s == 'ঘ') return 4;
    return int.tryParse(s);
  }

  factory McqQuestion.fromJson(Map<String, dynamic> json) {
    return McqQuestion(
      id: json['id'] is int ? json['id'] : (int.tryParse(json['id']?.toString() ?? '0') ?? 0),
      question: json['question'] ?? '',
      option1: json['option_1'] ?? json['option_a'] ?? '',
      option2: json['option_2'] ?? json['option_b'] ?? '',
      option3: json['option_3'] ?? json['option_c'] ?? '',
      option4: json['option_4'] ?? json['option_d'] ?? '',
      answer: parseAnswer(json['answer']),
      explanation: json['explanation'] ?? json['note'] ?? '',
      subjectId: json['subject_id'] ?? json['category_id'],
      topicId: json['topic_id'],
    );
  }
}