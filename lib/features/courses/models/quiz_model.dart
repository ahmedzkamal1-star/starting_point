

/// أنواع الأسئلة
enum QuestionType {
  multipleChoice,
  trueFalse,
  essay,
  matching,
}

/// نموذج السؤال
class QuestionModel {
  final String id;
  final String text;
  final List<String> options;
  final int correctOptionIndex;
  final String? explanation;
  final QuestionType type;
  final int points;
  final String? imageUrl;

  QuestionModel({
    required this.id,
    required this.text,
    required this.options,
    required this.correctOptionIndex,
    this.explanation,
    this.type = QuestionType.multipleChoice,
    this.points = 1,
    this.imageUrl,
  });

  factory QuestionModel.fromMap(Map<String, dynamic> map, [String? id]) {
    return QuestionModel(
      id: id ?? map['id'] ?? '',
      text: map['text'] ?? '',
      options: List<String>.from(map['options'] ?? []),
      correctOptionIndex: map['correctOptionIndex'] ?? 0,
      explanation: map['explanation'],
      type: QuestionType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => QuestionType.multipleChoice,
      ),
      points: map['points'] ?? 1,
      imageUrl: map['imageUrl'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'text': text,
      'options': options,
      'correctOptionIndex': correctOptionIndex,
      'explanation': explanation,
      'type': type.name,
      'points': points,
      'imageUrl': imageUrl,
    };
  }

  QuestionModel copyWith({
    String? id,
    String? text,
    List<String>? options,
    int? correctOptionIndex,
    String? explanation,
    QuestionType? type,
    int? points,
    String? imageUrl,
  }) {
    return QuestionModel(
      id: id ?? this.id,
      text: text ?? this.text,
      options: options ?? this.options,
      correctOptionIndex: correctOptionIndex ?? this.correctOptionIndex,
      explanation: explanation ?? this.explanation,
      type: type ?? this.type,
      points: points ?? this.points,
      imageUrl: imageUrl ?? this.imageUrl,
    );
  }
}

/// نموذج محاولة الاختبار
class QuizAttempt {
  final String id;
  final String quizId;
  final String userId;
  final int score;
  final int totalQuestions;
  final double percentage;
  final bool passed;
  final DateTime startTime;
  final DateTime endTime;
  final int timeSpentSeconds;
  final List<QuestionAnswer> answers;

  QuizAttempt({
    required this.id,
    required this.quizId,
    required this.userId,
    required this.score,
    required this.totalQuestions,
    required this.percentage,
    required this.passed,
    required this.startTime,
    required this.endTime,
    required this.timeSpentSeconds,
    required this.answers,
  });

  factory QuizAttempt.fromMap(Map<String, dynamic> map, String id) {
    return QuizAttempt(
      id: id,
      quizId: (map['quiz_id'] ?? map['quizId'] ?? '').toString(),
      userId: (map['user_id'] ?? map['userId'] ?? '').toString(),
      score: map['score'] ?? 0,
      totalQuestions: map['total_questions'] ?? map['totalQuestions'] ?? 0,
      percentage: (map['percentage'] ?? 0.0).toDouble(),
      passed: map['passed'] ?? false,
      startTime: map['start_time'] != null ? DateTime.tryParse(map['start_time']) ?? DateTime.now() : (map['startTime'] != null ? DateTime.tryParse(map['startTime']) ?? DateTime.now() : DateTime.now()),
      endTime: map['end_time'] != null ? DateTime.tryParse(map['end_time']) ?? DateTime.now() : (map['endTime'] != null ? DateTime.tryParse(map['endTime']) ?? DateTime.now() : DateTime.now()),
      timeSpentSeconds: map['time_spent_seconds'] ?? map['timeSpentSeconds'] ?? 0,
      answers: List<QuestionAnswer>.from(
        map['answers']?.map((x) => QuestionAnswer.fromMap(x)) ?? [],
      ),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'quizId': quizId,
      'userId': userId,
      'score': score,
      'totalQuestions': totalQuestions,
      'percentage': percentage,
      'passed': passed,
      'startTime': startTime.toIso8601String(),
      'endTime': endTime.toIso8601String(),
      'timeSpentSeconds': timeSpentSeconds,
      'answers': answers.map((x) => x.toMap()).toList(),
    };
  }
}

/// نموذج إجابة السؤال
class QuestionAnswer {
  final String questionId;
  final int selectedAnswerIndex;
  final bool isCorrect;
  final int pointsEarned;

  QuestionAnswer({
    required this.questionId,
    required this.selectedAnswerIndex,
    required this.isCorrect,
    required this.pointsEarned,
  });

  factory QuestionAnswer.fromMap(Map<String, dynamic> map) {
    return QuestionAnswer(
      questionId: (map['question_id'] ?? map['questionId'] ?? '').toString(),
      selectedAnswerIndex: map['selected_answer_index'] ?? map['selectedAnswerIndex'] ?? 0,
      isCorrect: map['is_correct'] ?? map['isCorrect'] ?? false,
      pointsEarned: map['points_earned'] ?? map['pointsEarned'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'questionId': questionId,
      'selectedAnswerIndex': selectedAnswerIndex,
      'isCorrect': isCorrect,
      'pointsEarned': pointsEarned,
    };
  }
}

/// نموذج الاختبار الكامل
class QuizModel {
  final String id;
  final String title;
  final String description;
  final List<QuestionModel> questions;
  final int timeLimitMinutes;
  final int passPercentage;
  final int attemptsAllowed;
  final bool showAnswersAfterCompletion;
  final DateTime? publishedAt;
  final String? courseId;
  final int order;

  QuizModel({
    required this.id,
    required this.title,
    required this.description,
    required this.questions,
    this.timeLimitMinutes = 10,
    this.passPercentage = 50,
    this.attemptsAllowed = 1,
    this.showAnswersAfterCompletion = true,
    this.publishedAt,
    this.courseId,
    this.order = 0,
  });

  factory QuizModel.fromMap(Map<String, dynamic> map, String id) {
    return QuizModel(
      id: id,
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      questions: (map['questions'] as List? ?? [])
          .asMap()
          .entries
          .map((entry) => QuestionModel.fromMap(entry.value, 'q${entry.key}'))
          .toList(),
      timeLimitMinutes: map['timeLimitMinutes'] ?? 10,
      passPercentage: map['passPercentage'] ?? 50,
      attemptsAllowed: map['attemptsAllowed'] ?? 1,
      showAnswersAfterCompletion: map['showAnswersAfterCompletion'] ?? true,
      publishedAt: map['publishedAt'] != null 
          ? DateTime.tryParse(map['publishedAt']) 
          : null,
      courseId: map['courseId'],
      order: map['order'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'questions': questions.map((q) => q.toMap()).toList(),
      'timeLimitMinutes': timeLimitMinutes,
      'passPercentage': passPercentage,
      'attemptsAllowed': attemptsAllowed,
      'showAnswersAfterCompletion': showAnswersAfterCompletion,
      'publishedAt': publishedAt?.toIso8601String(),
      'courseId': courseId,
      'order': order,
    };
  }

  QuizModel copyWith({
    String? id,
    String? title,
    String? description,
    List<QuestionModel>? questions,
    int? timeLimitMinutes,
    int? passPercentage,
    int? attemptsAllowed,
    bool? showAnswersAfterCompletion,
    DateTime? publishedAt,
    String? courseId,
    int? order,
  }) {
    return QuizModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      questions: questions ?? this.questions,
      timeLimitMinutes: timeLimitMinutes ?? this.timeLimitMinutes,
      passPercentage: passPercentage ?? this.passPercentage,
      attemptsAllowed: attemptsAllowed ?? this.attemptsAllowed,
      showAnswersAfterCompletion: showAnswersAfterCompletion ?? this.showAnswersAfterCompletion,
      publishedAt: publishedAt ?? this.publishedAt,
      courseId: courseId ?? this.courseId,
      order: order ?? this.order,
    );
  }

  int get totalPoints => questions.fold(0, (sum, q) => sum + q.points);
  int get totalQuestions => questions.length;
}
