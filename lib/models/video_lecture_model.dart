class VideoLectureModel {
  final int id;
  final String title;
  final int subjectId;
  final String subjectName;
  final int? chapterId;
  final String? chapterName;
  final String topicName;
  final String sourceType; // 'upload', 'url', 'youtube'
  final String videoUrl;
  final String? youtubeVideoId;
  final int fileSize;
  final String formattedSize;
  final int version;
  final String? updatedAt;

  String? get effectiveYoutubeId {
    if (youtubeVideoId != null && youtubeVideoId!.trim().isNotEmpty) {
      return youtubeVideoId!.trim();
    }
    final regExp = RegExp(
      r'(?:youtube\.com\/(?:[^\/\n\s]+\/\S+\/|(?:v|e(?:mbed)?)\/|\S*?[?&]v=)|youtu\.be\/|youtube\.com\/shorts\/)([a-zA-Z0-9_-]{11})',
      caseSensitive: false,
    );
    final match = regExp.firstMatch(videoUrl);
    return match?.group(1);
  }

  String get embedUrl {
    final yId = effectiveYoutubeId;
    if (yId != null) {
      return 'https://www.youtube.com/embed/$yId?autoplay=1&playsinline=1&rel=0&modestbranding=1';
    }
    return videoUrl;
  }

  VideoLectureModel({
    required this.id,
    required this.title,
    required this.subjectId,
    required this.subjectName,
    this.chapterId,
    this.chapterName,
    required this.topicName,
    required this.sourceType,
    required this.videoUrl,
    this.youtubeVideoId,
    required this.fileSize,
    required this.formattedSize,
    required this.version,
    this.updatedAt,
  });

  factory VideoLectureModel.fromJson(Map<String, dynamic> json) {
    return VideoLectureModel(
      id: json['id'] ?? 0,
      title: json['title'] ?? '',
      subjectId: json['subject_id'] ?? 0,
      subjectName: json['subject_name'] ?? 'আইনচর্চা',
      chapterId: json['chapter_id'],
      chapterName: json['chapter_name'],
      topicName: json['topic_name'] ?? '',
      sourceType: json['source_type'] ?? 'upload',
      videoUrl: json['video_url'] ?? '',
      youtubeVideoId: json['youtube_video_id'],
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
      'source_type': sourceType,
      'video_url': videoUrl,
      'youtube_video_id': youtubeVideoId,
      'file_size': fileSize,
      'formatted_size': formattedSize,
      'version': version,
      'updated_at': updatedAt,
    };
  }
}
