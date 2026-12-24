import '../core/utils/bn_formatter.dart';

class BatchModel {
  final int id;
  final String title;
  final String? description;
  final double monthlyFee;
  final int dueDateDay;
  final String status;
  final String enrollmentStatus; // active, pending_approval, inactive
  final String? paidUntil;
  final bool hasLiveZoom;
  final Map<String, dynamic>? liveZoom;
  final Map<String, dynamic>? teacher;

  BatchModel({
    required this.id,
    required this.title,
    this.description,
    required this.monthlyFee,
    required this.dueDateDay,
    required this.status,
    required this.enrollmentStatus,
    this.paidUntil,
    this.hasLiveZoom = false,
    this.liveZoom,
    this.teacher,
  });

  factory BatchModel.fromJson(Map<String, dynamic> json) {
    return BatchModel(
      id: json['id'] ?? 0,
      title: json['title'] ?? '',
      description: json['description'],
      monthlyFee: BnFormatter.parseDouble(json['monthly_fee']),
      dueDateDay: BnFormatter.parseInt(json['due_date_day'], 1),
      status: json['status'] ?? 'active',
      enrollmentStatus: json['enrollment_status'] ?? json['pivot']?['status'] ?? 'pending_approval',
      paidUntil: json['paid_until'] ?? json['pivot']?['paid_until'],
      hasLiveZoom: json['has_live_zoom'] ?? (json['live_zoom'] != null),
      liveZoom: json['live_zoom'] as Map<String, dynamic>?,
      teacher: json['teacher'] as Map<String, dynamic>?,
    );
  }

  String get teacherName => teacher?['name']?.toString() ?? 'শিক্ষক';
  String get academyName {
    final a = teacher?['academy_name'] ??
        teacher?['institution'] ??
        teacher?['institute'] ??
        teacher?['institution_name'];
    return (a != null && a.toString().trim().isNotEmpty) ? a.toString().trim() : '';
  }
}