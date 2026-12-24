import 'package:flutter/foundation.dart';

class ApiEndpoints {
  static String get baseUrl {
    // 1. Custom compile-time override: --dart-define=API_URL=https://aincharcha.com/api/v1
    const customUrl = String.fromEnvironment('API_URL');
    if (customUrl.isNotEmpty) {
      return customUrl;
    }

    // 2. Explicit Local Testing Flag: --dart-define=USE_LOCAL=true
    const useLocal = bool.fromEnvironment('USE_LOCAL', defaultValue: false);
    if (useLocal) {
      return 'http://127.0.0.1:8000/api/v1';
    }

    // 3. Web Browser: dynamically resolves current host
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host == 'localhost' || host == '127.0.0.1') {
        return 'http://$host:8000/api/v1';
      }
      if (host.isNotEmpty && !host.contains('aincharcha.com')) {
        return 'https://$host/api/v1';
      }
      return 'https://aincharcha.com/api/v1';
    }

    // 4. Default Production Live API Server (Play Store & Direct Install APK)
    return 'https://aincharcha.com/api/v1';
  }

  /// Automatically resolves image and media URLs for Flutter Web CanvasKit
  /// and Mobile Devices (rewriting local 127.0.0.1/localhost to active API host)
  static String resolveImageUrl(String? url) {
    if (url == null || url.trim().isEmpty) return '';
    String resolved = url.trim();

    final base = baseUrl.replaceAll('/api/v1', '');

    // 1. Resolve relative path to absolute
    if (!resolved.startsWith('http://') && !resolved.startsWith('https://')) {
      resolved = '$base/${resolved.startsWith('/') ? resolved.substring(1) : resolved}';
    }

    // 2. Normalize localhost/127.0.0.1 across host ports
    if (kIsWeb) {
      final host = Uri.base.host.isNotEmpty ? Uri.base.host : 'localhost';
      if (resolved.contains(':8000') || resolved.contains('localhost') || resolved.contains('127.0.0.1')) {
        resolved = resolved
            .replaceAll('http://127.0.0.1:8000', 'http://$host:8000')
            .replaceAll('http://localhost:8000', 'http://$host:8000');
      }

      // For Flutter Web CanvasKit, route local /storage/ through CORS-safe API endpoint
      if (resolved.contains('/storage/')) {
        final storagePath = resolved.substring(resolved.indexOf('/storage/') + '/storage/'.length);
        resolved = '$baseUrl/media/file/$storagePath';
      }
      return resolved;
    }

    // On Native Mobile (Android/iOS):
    // If backend returned 127.0.0.1:8000 or localhost:8000, mobile cannot connect to phone localhost.
    if (resolved.contains('127.0.0.1:8000') || resolved.contains('localhost:8000')) {
      resolved = resolved
          .replaceAll('http://127.0.0.1:8000', base)
          .replaceAll('http://localhost:8000', base)
          .replaceAll('https://127.0.0.1:8000', base)
          .replaceAll('https://localhost:8000', base);
    }

    // Ensure if base is https, resolved is https to avoid Android cleartext block
    if (base.startsWith('https://') && resolved.startsWith('http://') && !resolved.contains(':8000')) {
      resolved = 'https://${resolved.substring(7)}';
    }

    return resolved;
  }

  // Auth Endpoints
  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String logout = '/auth/logout';
  static const String user = '/auth/user';
  static const String updateFcmToken = '/auth/update-fcm-token';
  static const String resetPassword = '/auth/reset-password';
  static const String updateProfile = '/auth/update-profile';

  // Student Dashboard & Batches
  static const String studentDashboard = '/student/dashboard';
  static const String myBatches = '/student/my-batches';
  static const String browseBatches = '/batches/browse';
  static String enrollBatch(int batchId) => '/batches/$batchId/enroll';
  static String batchDashboard(int batchId) => '/batches/$batchId/dashboard';
  static String batchWorkspace(int batchId) => '/batches/$batchId/workspace';
  static String batchLibrary(int batchId) => '/batches/$batchId/library';

  // Teacher Private Batch Exams (Strictly inside Batch Workspace)
  static String batchExams(int batchId) => '/batches/$batchId/exams';
  static String startBatchExam(int batchId, int examId) => '/batches/$batchId/exams/$examId/start';
  static String submitBatchMcq(int batchId, int examId) => '/batches/$batchId/exams/$examId/submit-mcq';
  static String submitBatchWritten(int batchId, int examId) => '/batches/$batchId/exams/$examId/submit-written';
  static String batchExamResult(int batchId, int examId) => '/batches/$batchId/exams/$examId/result';
  static String batchExamMeritList(int batchId, int examId) => '/batches/$batchId/exams/$examId/merit-list';
  static String batchWrittenSubmission(int batchId, int submissionId) => '/batches/$batchId/written-submissions/$submissionId';
  static String batchMeritList(int batchId) => '/batches/$batchId/merit-list';

  // Central App Platform Exams & Model Tests (Admin Created)
  static const String globalLiveExams = '/live-exams';
  static String startLiveExam(String slug) => '/live-exams/$slug/start';
  static const String submitLiveExam = '/live-exams/submit';
  static const String examRoutine = '/student/routine';
  static const String examArchives = '/exams/archive';
  static String singleArchive(int id) => '/exams/archive/$id';

  // Central Model Test Engine
  static String generateModelTest({int? sectionId, int? topicId, int questionCount = 50}) {
    String url = '/study/model-tests/generate?section_id=${sectionId ?? 1}&question_count=$questionCount';
    if (topicId != null) {
      url += '&topic_id=$topicId';
    }
    return url;
  }
  static const String submitModelTest = '/study/model-tests/submit';
  static const String modelTestResults = '/study/model-tests/results';

  // Base Study Modules
  static const String subjects = '/subjects';
  static String chapters(int subjectId) => '/subjects/$subjectId/chapters';
  static const String suciList = '/study/suci';
  static const String tikasList = '/study/tikas';
  static const String comparisonsList = '/study/comparisons';
  static const String broadQuestionsList = '/study/broad-questions';
  static const String audioLectures = '/study/audios';
  static const String videoLectures = '/study/videos';
  static const String practiceMcqs = '/practice/mcqs';
  static const String syncBundle = '/sync/bundle';

  // Bookmarks
  static String toggleLoveClause(int id) => '/study/clauses/$id/toggle-love';
  static String toggleLoveMcq(int id) => '/practice/mcqs/$id/toggle-love';

  // Wallet & Packages
  static const String walletStatus = '/wallet/status';
  static const String walletRecharge = '/wallet/recharge';
  static const String packages = '/packages';
  static const String buyPackage = '/packages/buy';

  // Platform Info & Helpline
  static const String platformInfo = '/platform/info';

  // Dynamic CMS Pages & Policies (শর্টকাট, পেমেন্ট পলিসি, প্রাইভেসি পলিসি)
  static const String dynamicPages = '/pages';
  static String dynamicPage(String slug) => '/pages/$slug';

  // Previous Years Questions Bank (বিগত সালের প্রশ্ন)
  static const String previousYearsQuestions = '/study/previous-years';

  // Student Progress Report (আমার অগ্রগতি)
  static const String progressReport = '/student/progress-report';

  // Answer Sheet
  static String examAnswerSheet(dynamic id) => '/exams/answer-sheet/$id';
}