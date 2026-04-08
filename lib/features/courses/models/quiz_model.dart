class QuizModel {
  final String id;
  final String title;
  final String description;
  final List<QuestionModel> questions;
  final int timeLimitMinutes;
  final int passPercentage;

  QuizModel({
    required this.id,
    required this.title,
    required this.description,
    required this.questions,
    this.timeLimitMinutes = 10,
    this.passPercentage = 50,
  });

  factory QuizModel.fromMap(Map<String, dynamic> map, String id) {
    return QuizModel(
      id: id,
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      questions: (map['questions'] as List? ?? [])
          .map((q) => QuestionModel.fromMap(q))
          .toList(),
      timeLimitMinutes: map['timeLimitMinutes'] ?? 10,
      passPercentage: map['passPercentage'] ?? 50,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'questions': questions.map((q) => q.toMap()).toList(),
      'timeLimitMinutes': timeLimitMinutes,
      'passPercentage': passPercentage,
    };
  }
}

class QuestionModel {
  final String text;
  final List<String> options;
  final int correctOptionIndex;
  final String? explanation;

  QuestionModel({
    required this.text,
    required this.options,
    required this.correctOptionIndex,
    this.explanation,
  });

  factory QuestionModel.fromMap(Map<String, dynamic> map) {
    return QuestionModel(
      text: map['text'] ?? '',
      options: List<String>.from(map['options'] ?? []),
      correctOptionIndex: map['correctOptionIndex'] ?? 0,
      explanation: map['explanation'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'text': text,
      'options': options,
      'correctOptionIndex': correctOptionIndex,
      'explanation': explanation,
    };
  }
}
