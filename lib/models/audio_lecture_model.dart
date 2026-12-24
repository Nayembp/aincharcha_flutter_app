class AudioLectureModel {
  final int id;
  final String title;
  final int subjectId;
  final String subjectName;
  final int? chapterId;
  final String? chapterName;
  final String topicName;
  final String fileUrl;
  final int fileSize;
  final String formattedSize;
  final int version;
  final String? updatedAt;

  AudioLectureModel({
    required this.id,
    required this.title,
    required this.subjectId,
    required this.subjectName,
    this.chapterId,
    this.chapterName,
    required this.topicName,
    required this.fileUrl,
    required this.fileSize,
    required this.formattedSize,
    required this.version,
    this.updatedAt,
  });

  factory AudioLectureModel.fromJson(Map<String, dynamic> json) {
    return AudioLectureModel(
      id: json['id'] ?? 0,
      title: json['title'] ?? '',
      subjectId: json['subject_id'] ?? 0,
      subjectName: json['subject_name'] ?? 'আইনচর্চা',
      chapterId: json['chapter_id'],
      chapterName: json['chapter_name'],
      topicName: json['topic_name'] ?? '',
      fileUrl: json['file_url'] ?? '',
      fileSize: json['file_size'] ?? 0,
      formattedSize: json['formatted_size'] ?? '0 MB',
      version: json['version'] ?? 1,
      updatedAt: json['updated_at'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'subject_id': subjectId,
      'subject_name': subjectName,
      'chapter_id': chapterId,
      'chapter_name': chapterName,
      'topic_name': topicName,
      'file_url': fileUrl,
      'file_size': fileSize,
      'formatted_size': formattedSize,
      'version': version,
      'updated_at': updatedAt,
    };
  }
}
