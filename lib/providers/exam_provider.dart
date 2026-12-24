import 'package:dio/dio.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import '../core/api/api_client.dart';
import '../core/api/api_endpoints.dart';
import '../models/exam_model.dart';
import '../models/question_model.dart';

class ExamProvider extends ChangeNotifier {
  // === CENTRAL APP EXAMS (Admin Created) ===
  List<ExamModel> _centralLiveExams = [];
  List<ExamModel> _centralUpcomingExams = [];
  List<Map<String, dynamic>> _centralRoutine = [];
  Map<String, dynamic>? _modelTestStats;
  List<Map<String, dynamic>> _modelTestHistory = [];
  List<Map<String, dynamic>> _centralArchives = [];

  // === PRIVATE BATCH EXAMS (Teacher Created) ===
  List<ExamModel> _batchLiveExams = [];
  List<ExamModel> _batchUpcomingExams = [];
  List<ExamModel> _batchPastExams = [];

  // === ACTIVE EXAM SESSION STATE ===
  ExamModel? _currentExam;
  List<McqQuestion> _questions = [];
  Map<int, int> _selectedAnswers = {}; // { questionId: selectedOptionNumber }
  Timer? _timer;
  int _remainingSeconds = 0;
  bool _isTimeUp = false;
  bool _isLoading = false;
  bool _isSubmitting = false;
  bool _alreadySubmitted = false;
  String? _errorMessage;
  Map<String, dynamic>? _lastResult;

  // Getters - Central App Exams
  List<ExamModel> get centralLiveExams => _centralLiveExams;
  List<ExamModel> get centralUpcomingExams => _centralUpcomingExams;
  List<Map<String, dynamic>> get centralRoutine => _centralRoutine;
  Map<String, dynamic>? get modelTestStats => _modelTestStats;
  List<Map<String, dynamic>> get modelTestHistory => _modelTestHistory;
  List<Map<String, dynamic>> get centralArchives => _centralArchives;

  // Getters - Batch Exams
  List<ExamModel> get liveExams => _batchLiveExams;
  List<ExamModel> get upcomingExams => _batchUpcomingExams;
  List<ExamModel> get pastExams => _batchPastExams;
  List<ExamModel> get completedExams => _batchPastExams;

  // Getters - Active Session
  ExamModel? get currentExam => _currentExam;
  List<McqQuestion> get questions => _questions;
  Map<int, int> get selectedAnswers => _selectedAnswers;
  int get remainingSeconds => _remainingSeconds;
  bool get isTimeUp => _isTimeUp;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  bool get alreadySubmitted => _alreadySubmitted;
  String? get errorMessage => _errorMessage;
  Map<String, dynamic>? get lastResult => _lastResult;

  // ==========================================
  // 1. CENTRAL APP EXAMS (Admin Created)
  // ==========================================

  Future<void> fetchGlobalLiveExams() async {
    if (_centralLiveExams.isEmpty) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      final response = await ApiClient.dio.get(ApiEndpoints.globalLiveExams);
      if (response.data['success'] == true) {
        final live = response.data['live_exams'] as List? ?? [];
        final upcoming = response.data['upcoming_exams'] as List? ?? [];

        _centralLiveExams = live.map((e) => ExamModel.fromJson(e)).toList();
        _centralUpcomingExams = upcoming.map((e) => ExamModel.fromJson(e)).toList();
      }
    } catch (_) {}

    _isLoading = false;
    notifyListeners();
  }


  Future<void> fetchExamArchives() async {
    try {
      final response = await ApiClient.dio.get(ApiEndpoints.examArchives);
      if (response.data['success'] == true) {
        final data = response.data['archives'] ?? response.data['data'];
        final list = (data is Map && data['data'] is List) ? data['data'] : (data is List ? data : []);
        _centralArchives = list.map((e) => Map<String, dynamic>.from(e)).toList();
        notifyListeners();
      }
    } catch (_) {}
  }
  Future<void> fetchExamRoutine() async {
    try {
      final response = await ApiClient.dio.get(ApiEndpoints.examRoutine);
      if (response.data['success'] == true) {
        final list = response.data['routines'] ?? response.data['routine'] as List? ?? [];
        _centralRoutine = (list as List).map((e) => Map<String, dynamic>.from(e)).toList();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<bool> startModelTestSession({
    int? sectionId,
    int? topicId,
    int questionCount = 50,
    List<dynamic>? offlinePool,
  }) async {
    _isLoading = true;
    _questions = [];
    _selectedAnswers = {};
    _lastResult = null;
    _isTimeUp = false;
    notifyListeners();

    // 1. Try remote API first if online
    if (!ApiClient.isOffline) {
      try {
        final response = await ApiClient.dio.get(
          ApiEndpoints.generateModelTest(sectionId: sectionId, topicId: topicId, questionCount: questionCount),
        );

        if (response.data['success'] == true) {
          final qList = response.data['questions'] as List? ?? [];
          if (qList.isNotEmpty) {
            _questions = qList.map((q) => McqQuestion.fromJson(q)).toList();

            _currentExam = ExamModel(
              id: 0,
              name: response.data['exam_title'] ?? 'মডেল টেস্ট অনুশীলন',
              examType: 'mcq',
              totalMarks: _questions.length.toDouble(),
              timeMinutes: 30, // Strictly hardcoded to 30 mins
              isLive: true,
              questionCount: _questions.length,
            );

            _startTimer(_currentExam!.timeMinutes * 60);
            _isLoading = false;
            notifyListeners();
            return true;
          }
        }
      } on DioException catch (e) {
        if (e.response?.statusCode == 403) {
          final data = e.response?.data;
          String msg = 'আপনি ইতিমধ্যে ফ্রি মডেল টেস্টের সীমা (৩টি) অতিক্রম করেছেন। আনলিমিটেড পরীক্ষা দিতে প্যাকেজ কিনুন।';
          if (data is Map && data['message'] != null && data['message'].toString().isNotEmpty) {
            msg = data['message'].toString();
          }
          _isLoading = false;
          notifyListeners();
          throw Exception('PREMIUM_REQUIRED:$msg');
        }
      } catch (_) {}
    }

    // 2. Offline Fallback: Generate instantly from local synchronized cache
    if (offlinePool != null && offlinePool.isNotEmpty) {
      List<dynamic> candidates = List.from(offlinePool);
      if (topicId != null) {
        final filtered = candidates.where((q) {
          final tid = q['topic_id'] ?? q['category_id'] ?? q['subject_id'];
          return tid == topicId;
        }).toList();
        if (filtered.isNotEmpty) {
          candidates = filtered;
        }
      }

      candidates.shuffle();
      final selectedSlice = candidates.take(questionCount).toList();

      _questions = selectedSlice
          .map((q) => McqQuestion.fromJson(Map<String, dynamic>.from(q)))
          .toList();

      _currentExam = ExamModel(
        id: 0,
        name: 'সেলফ মডেল টেস্ট (অফলাইন মোড)',
        examType: 'mcq',
        totalMarks: _questions.length.toDouble(),
        timeMinutes: 30, // 30 minutes fixed for offline mode as well
        isLive: true,
        questionCount: _questions.length,
      );

      _startTimer(_currentExam!.timeMinutes * 60);
      _isLoading = false;
      notifyListeners();
      return true;
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<Map<String, dynamic>?> submitModelTest() async {
    _isSubmitting = true;
    notifyListeners();

    final qIds = _questions.map((q) => q.id).toList();
    final answers = <String, dynamic>{};
    _selectedAnswers.forEach((k, v) => answers[k.toString()] = v);

    // 1. If online, submit to server
    if (!ApiClient.isOffline) {
      try {
        final response = await ApiClient.dio.post(
          ApiEndpoints.submitModelTest,
          data: {
            'question_ids': qIds,
            'answers': answers,
          },
        );

        if (response.data['success'] == true) {
          _stopTimer();
          _lastResult = Map<String, dynamic>.from(response.data);
          _isSubmitting = false;
          notifyListeners();
          return _lastResult;
        }
      } catch (_) {}
    }

    // 2. Offline / Local evaluation: Instant calculation
    _stopTimer();
    int correctCount = 0;
    int wrongCount = 0;
    int notAnswered = 0;

    for (final q in _questions) {
      final userAns = _selectedAnswers[q.id];
      if (userAns == null) {
        notAnswered++;
      } else if (q.answer != null && userAns == q.answer) {
        correctCount++;
      } else {
        wrongCount++;
      }
    }

    final double score = (correctCount - (wrongCount * 0.25)).clamp(0.0, _questions.length.toDouble());
    final bool isPassed = score >= (_questions.length * 0.30);

    _lastResult = {
      'success': true,
      'result_id': 0,
      'score': score,
      'is_passed': isPassed,
      'status_label': isPassed ? 'উত্তীর্ণ (Passed)' : 'অকৃতকার্য (Fail)',
      'total_questions': _questions.length,
      'total_correct': correctCount,
      'correct_answers': correctCount,
      'total_incorrect': wrongCount,
      'incorrect_answers': wrongCount,
      'not_answered': notAnswered,
      'is_offline_eval': true,
      'submitted_at': DateTime.now().toIso8601String(),
    };

    _isSubmitting = false;
    notifyListeners();
    return _lastResult;
  }

  /// Build in-memory answer sheet for instant zero-latency display
  List<Map<String, dynamic>> buildAnswerSheetForCurrentQuestions() {
    return _questions.map((q) {
      final userAns = _selectedAnswers[q.id];
      final isCorrect = q.answer != null && userAns == q.answer;
      return {
        'id': q.id,
        'question': q.question,
        'option_1': q.option1,
        'option_2': q.option2,
        'option_3': q.option3,
        'option_4': q.option4,
        'correct_answer': q.answer?.toString() ?? '1',
        'user_answer': userAns?.toString(),
        'is_correct': isCorrect,
        'explanation': q.explanation ?? '',
      };
    }).toList();
  }

  Future<void> fetchModelTestResults() async {
    try {
      final response = await ApiClient.dio.get(ApiEndpoints.modelTestResults);
      if (response.data['success'] == true) {
        _modelTestStats = response.data['stats'] != null
            ? Map<String, dynamic>.from(response.data['stats'])
            : null;

        final rawResults = response.data['results'];
        if (rawResults != null && rawResults['data'] is List) {
          _modelTestHistory = (rawResults['data'] as List)
              .map((r) => Map<String, dynamic>.from(r))
              .toList();
        } else if (rawResults is List) {
          _modelTestHistory = rawResults.map((r) => Map<String, dynamic>.from(r)).toList();
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  /// Start Central Global Live Exam Session
  Future<dynamic> startGlobalLiveExam(int examId) async {
    _isLoading = true;
    _questions = [];
    _selectedAnswers = {};
    _lastResult = null;
    _isTimeUp = false;
    notifyListeners();

    try {
      final response = await ApiClient.dio.get('/live-exams/$examId/start');
      if (response.data['success'] == true) {
        final examData = response.data['exam'];
        _currentExam = ExamModel(
          id: examData['id'] as int? ?? examId,
          name: examData['name'] ?? 'লাইভ পরীক্ষা',
          examType: 'mcq',
          totalMarks: (examData['total_marks'] as num?)?.toDouble() ?? 50.0,
          timeMinutes: (examData['time_minutes'] as int?) ?? 30,
          isLive: true,
          questionCount: (examData['questions'] as List?)?.length ?? 0,
        );

        final qList = examData['questions'] as List? ?? [];
        _questions = qList.map((q) => McqQuestion(
          id: q['id'] as int? ?? 0,
          question: q['question'] ?? '',
          option1: q['option_a'] ?? q['option_1'] ?? '',
          option2: q['option_b'] ?? q['option_2'] ?? '',
          option3: q['option_c'] ?? q['option_3'] ?? '',
          option4: q['option_d'] ?? q['option_4'] ?? '',
          answer: 1,
        )).toList();

        _startTimer((_currentExam!.timeMinutes > 0 ? _currentExam!.timeMinutes : 30) * 60);
        _isLoading = false;
        notifyListeners();
        return true;
      }
    } on DioException catch (e) {
      _isLoading = false;
      notifyListeners();
      if (e.response?.data != null && e.response?.data['already_attempted'] == true) {
        return e.response?.data;
      }
    } catch (_) {}

    _isLoading = false;
    notifyListeners();
    return false;
  }

  /// Submit Central Global Live Exam
  Future<Map<String, dynamic>?> submitGlobalLiveExam(int examId) async {
    _isSubmitting = true;
    notifyListeners();

    try {
      final answers = <String, dynamic>{};
      _selectedAnswers.forEach((k, v) => answers[k.toString()] = v);

      final response = await ApiClient.dio.post(
        '/live-exams/submit',
        data: {
          'exam_id': examId,
          'answers': answers,
        },
      );

      if (response.data['success'] == true) {
        _stopTimer();
        _lastResult = Map<String, dynamic>.from(response.data);
        _isSubmitting = false;
        notifyListeners();
        return _lastResult;
      }
    } catch (_) {}

    _isSubmitting = false;
    notifyListeners();
    return null;
  }

  // ==========================================
  // 2. PRIVATE BATCH EXAMS (Teacher Created)
  // ==========================================

  Future<void> fetchBatchExams(int batchId) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await ApiClient.dio.get(ApiEndpoints.batchExams(batchId));
      if (response.data['success'] == true) {
        final live = response.data['live_exams'] as List? ?? [];
        final upcoming = response.data['upcoming_exams'] as List? ?? [];
        final past = response.data['past_exams'] as List? ?? [];

        _batchLiveExams = live.map((e) => ExamModel.fromJson(e)).toList();
        _batchUpcomingExams = upcoming.map((e) => ExamModel.fromJson(e)).toList();
        _batchPastExams = past.map((e) => ExamModel.fromJson(e)).toList();
      }
    } catch (_) {}

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> startBatchExam(int batchId, int examId) async {
    _isLoading = true;
    _alreadySubmitted = false;
    _errorMessage = null;
    _questions = [];
    _selectedAnswers = {};
    _lastResult = null;
    _isTimeUp = false;
    notifyListeners();

    try {
      final response = await ApiClient.dio.get(ApiEndpoints.startBatchExam(batchId, examId));
      if (response.data['success'] == true) {
        _currentExam = ExamModel.fromJson(response.data['exam']);
        final qList = response.data['questions'] as List? ?? [];
        _questions = qList.map((q) => McqQuestion.fromJson(q)).toList();

        _startTimer(_currentExam!.timeMinutes * 60);
        _isLoading = false;
        notifyListeners();
        return true;
      }
    } on DioException catch (e) {
      _isLoading = false;
      final data = e.response?.data;
      if (data is Map && data['already_attempted'] == true) {
        _alreadySubmitted = true;
        _errorMessage = data['message']?.toString() ?? 'আপনি ইতিমধ্যে এই পরীক্ষার উত্তরপত্র জমা দিয়েছেন।';
      } else if (data is Map && data['message'] != null) {
        _errorMessage = data['message'].toString();
      }
      notifyListeners();
      return false;
    } catch (_) {
      _isLoading = false;
      notifyListeners();
      return false;
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<bool> submitBatchMcqExam(int batchId, int examId) async {
    _isSubmitting = true;
    notifyListeners();

    try {
      final response = await ApiClient.dio.post(
        ApiEndpoints.submitBatchMcq(batchId, examId),
        data: {
          'answers': _selectedAnswers.map((key, value) => MapEntry(key.toString(), value)),
        },
      );

      if (response.data['success'] == true) {
        _stopTimer();
        _lastResult = response.data['result'] != null
            ? Map<String, dynamic>.from(response.data['result'])
            : Map<String, dynamic>.from(response.data);
        _isSubmitting = false;
        notifyListeners();
        return true;
      }
    } catch (_) {}

    _isSubmitting = false;
    notifyListeners();
    return false;
  }

    Future<bool> startExam(int batchId, int examId) => startBatchExam(batchId, examId);

  Future<bool> submitWrittenExam({
    required int batchId,
    required int examId,
    List<XFile>? files,
    List<String>? filePaths,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final formData = FormData();

      if (files != null && files.isNotEmpty) {
        for (int i = 0; i < files.length; i++) {
          final bytes = await files[i].readAsBytes();
          final name = files[i].name.isNotEmpty ? files[i].name : 'page_${i + 1}.jpg';
          formData.files.add(MapEntry(
            'files[]',
            MultipartFile.fromBytes(bytes, filename: name),
          ));
        }
      } else if (filePaths != null && filePaths.isNotEmpty) {
        for (int i = 0; i < filePaths.length; i++) {
          if (kIsWeb) {
            final xFile = XFile(filePaths[i]);
            final bytes = await xFile.readAsBytes();
            formData.files.add(MapEntry(
              'files[]',
              MultipartFile.fromBytes(bytes, filename: 'page_${i + 1}.jpg'),
            ));
          } else {
            formData.files.add(MapEntry(
              'files[]',
              await MultipartFile.fromFile(filePaths[i], filename: 'page_${i + 1}.jpg'),
            ));
          }
        }
      } else {
        _isSubmitting = false;
        _errorMessage = 'কোনো ছবি নির্বাচন করা হয়নি।';
        notifyListeners();
        return false;
      }

      final response = await ApiClient.dio.post(
        ApiEndpoints.submitBatchWritten(batchId, examId),
        data: formData,
      );

      _isSubmitting = false;
      notifyListeners();
      return response.data['success'] == true;
    } on DioException catch (e) {
      _isSubmitting = false;
      final data = e.response?.data;
      if (data is Map && data['message'] != null) {
        _errorMessage = data['message'].toString();
      } else {
        _errorMessage = 'খাতা জমা দেওয়া সম্ভব হয়নি। অনুগ্রহ করে আবার চেষ্টা করুন।';
      }
      notifyListeners();
      return false;
    } catch (e) {
      _isSubmitting = false;
      _errorMessage = 'খাতা প্রসেস করতে সমস্যা হয়েছে: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  void selectAnswer(int questionId, int optionIndex) {
    if (_selectedAnswers[questionId] == optionIndex) {
      _selectedAnswers.remove(questionId); // unselect if tapped again
    } else {
      _selectedAnswers[questionId] = optionIndex;
    }
    notifyListeners();
  }

  void _startTimer(int totalSeconds) {
    _stopTimer();
    _remainingSeconds = totalSeconds;
    _isTimeUp = false;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 0) {
        _remainingSeconds--;
        notifyListeners();
      } else {
        _stopTimer();
        _isTimeUp = true;
        notifyListeners();
      }
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stopTimer();
    super.dispose();
  }
}