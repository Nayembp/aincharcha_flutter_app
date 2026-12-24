class ExamModel {
  final int id;
  final int? batchId;
  final String? batchTitle;
  final String name;
  final String examType; // 'mcq' or 'written'
  final double totalMarks;
  final int timeMinutes;
  final String? startTime;
  final String? endTime;
  final bool isLive;
  final bool isEnded;
  final int? questionCount;
  final String? questionFileUrl;
  final String? instructions;
  final String? writtenQuestions;
  final bool hasSubmitted;

  ExamModel({
    required this.id,
    this.batchId,
    this.batchTitle,
    required this.name,
    required this.examType,
    required this.totalMarks,
    required this.timeMinutes,
    this.startTime,
    this.endTime,
    this.isLive = false,
    this.isEnded = false,
    this.questionCount,
    this.questionFileUrl,
    this.instructions,
    this.writtenQuestions,
    this.hasSubmitted = false,
  });

  factory ExamModel.fromJson(Map<String, dynamic> json) {
    return ExamModel(
      id: json['id'] ?? 0,
      batchId: json['batch_id'],
      batchTitle: json['batch_title'],
      name: json['name'] ?? '',
      examType: json['exam_type'] ?? 'mcq',
      totalMarks: (json['total_marks'] as num?)?.toDouble() ?? 50.0,
      timeMinutes: json['time_minutes'] ?? json['time'] ?? 30,
      startTime: json['start_time'],
      endTime: json['end_time'],
      isLive: json['is_live'] ?? false,
      isEnded: json['is_ended'] ?? false,
      questionCount: json['question_count'] ?? json['questions_count'],
      questionFileUrl: json['question_file_url'],
      instructions: json['instructions'],
      writtenQuestions: json['written_questions'],
      hasSubmitted: json['has_submitted'] ?? false,
    );
  }
}