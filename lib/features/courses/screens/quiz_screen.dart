import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lottie/lottie.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import '../models/quiz_model.dart';
import '../services/course_service.dart';
import '../../auth/providers/auth_provider.dart';

class StudentQuizScreen extends ConsumerStatefulWidget {
  final QuizModel quiz;
  final String courseId;
  final VoidCallback? onComplete;
  
  const StudentQuizScreen({
    super.key, 
    required this.quiz, 
    required this.courseId,
    this.onComplete
  });

  @override
  ConsumerState<StudentQuizScreen> createState() => _StudentQuizScreenState();
}

class _StudentQuizScreenState extends ConsumerState<StudentQuizScreen> {
  final CourseService _courseService = CourseService();
  int _currentQuestionIndex = 0;
  int? _selectedOptionIndex;
  int _score = 0;
  bool _isFinished = false;
  bool _isSending = false;
  bool _showExplanation = false;
  
  late Timer _timer;
  int _remainingSeconds = 0;
  final List<int?> _userAnswers = [];
  late DateTime _startTime;

  @override
  void initState() {
    super.initState();
    _remainingSeconds = (widget.quiz.timeLimitMinutes > 0 ? widget.quiz.timeLimitMinutes : 10) * 60;
    _startTime = DateTime.now();
    _startTimer();
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 0) {
        if (mounted) setState(() => _remainingSeconds--);
      } else {
        _finishQuiz();
      }
    });
  }

  void _handleOptionSelect(int index) {
    if (_showExplanation) return;
    
    HapticFeedback.lightImpact();
    setState(() {
      _selectedOptionIndex = index;
    });
  }

  void _nextQuestion() {
    if (_selectedOptionIndex == null) return;
    
    // تسجيل الإجابة وحساب النقاط دون إظهار النتيجة فوراً
    final correctIndex = widget.quiz.questions[_currentQuestionIndex].correctOptionIndex;
    if (_selectedOptionIndex == correctIndex) {
      _score += widget.quiz.questions[_currentQuestionIndex].points;
    }
    _userAnswers.add(_selectedOptionIndex);
    
    // الانتقال المباشر للسؤال التالي
    if (_currentQuestionIndex < widget.quiz.questions.length - 1) {
      setState(() {
        _currentQuestionIndex++;
        _selectedOptionIndex = null;
        _showExplanation = false; // للتأكد من عدم ظهورها
      });
    } else {
      _finishQuiz();
    }
  }

  Future<void> _finishQuiz() async {
    // حماية ضد الإرسال المتكرر
    if (_isSending || _isFinished) return;
    
    _timer.cancel();
    if (mounted) setState(() => _isSending = true);

    final double percentage = (widget.quiz.totalPoints > 0) 
        ? (_score / widget.quiz.totalPoints) * 100 
        : 0;
    final bool passed = percentage >= widget.quiz.passPercentage;
    
    try {
      final user = ref.read(userModelProvider).valueOrNull;
      if (user != null) {
        await _courseService.saveQuizResult(
          userId: user.uid,
          quizId: widget.quiz.id,
          courseId: widget.courseId,
          score: _score,
          totalPoints: widget.quiz.totalPoints,
          percentage: percentage,
          passed: passed,
          startTime: _startTime,
          timeSpentSeconds: DateTime.now().difference(_startTime).inSeconds,
        );
        
        if (widget.onComplete != null) {
          widget.onComplete!();
        }
      }
    } catch (e) {
      debugPrint("❌ Quiz Completion Error: $e");
    }

    if (mounted) {
      setState(() {
        _isSending = false;
        _isFinished = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isFinished) return _buildResultScreen();

    final currentQuestion = widget.quiz.questions[_currentQuestionIndex];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        appBar: _buildAppBar(isDark),
        body: Center(
          child: SizedBox(
            width: MediaQuery.of(context).size.width > 900 ? 850 : MediaQuery.of(context).size.width,
            child: Column(
              children: [
                _buildProgressBar(isDark),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildQuestionCard(currentQuestion, isDark),
                        const SizedBox(height: 32),
                        ...List.generate(
                          currentQuestion.options.length,
                          (index) => _buildOptionCard(index, currentQuestion.options[index], isDark),
                        ),
                        if (_showExplanation && currentQuestion.explanation != null && currentQuestion.explanation!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 24),
                            child: Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.blue.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.lightbulb_outline_rounded, color: Colors.blue),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('الشرح المرفق:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue, fontSize: 16)),
                                        const SizedBox(height: 8),
                                        Text(currentQuestion.explanation!, style: TextStyle(color: isDark ? Colors.white : Colors.black87, height: 1.5, fontSize: 15)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.2),
                          ),
                      ],
                    ),
                  ),
                ),
                _buildActionFooter(isDark),
              ],
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(bool isDark) {
    return AppBar(
      title: Text(widget.quiz.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      centerTitle: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.close_rounded),
        onPressed: () => _showExitConfirmation(),
      ),
      actions: [
        _buildTimerWidget(),
      ],
    );
  }

  Widget _buildTimerWidget() {
    final bool isLowTime = _remainingSeconds < 60;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: (isLowTime ? Colors.red : Colors.blue).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Center(
        child: Row(
          children: [
            Icon(Icons.timer_outlined, color: isLowTime ? Colors.red : Colors.blue, size: 16),
            const SizedBox(width: 6),
            Text(
              '${(_remainingSeconds / 60).floor().toString().padLeft(2, '0')}:${(_remainingSeconds % 60).toString().padLeft(2, '0')}',
              style: TextStyle(
                fontWeight: FontWeight.bold, 
                color: isLowTime ? Colors.red : Colors.blue,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressBar(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'السؤال ${(_currentQuestionIndex + 1)} من ${widget.quiz.questions.length}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
              ),
              Text(
                '${((_currentQuestionIndex + 1) / widget.quiz.questions.length * 100).toInt()}%',
                style: const TextStyle(fontSize: 12, color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: (_currentQuestionIndex + 1) / widget.quiz.questions.length,
              minHeight: 8,
              backgroundColor: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
              valueColor: const AlwaysStoppedAnimation(AppTheme.primaryColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard(QuestionModel question, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 20)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (question.imageUrl != null)
             ClipRRect(
               borderRadius: BorderRadius.circular(20),
               child: Image.network(question.imageUrl!, fit: BoxFit.cover, height: 200, width: double.infinity),
             ).animate().fadeIn(),
          if (question.imageUrl != null) const SizedBox(height: 20),
          Text(
            question.text,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, height: 1.5),
          ).animate().fadeIn(delay: 200.ms).slideX(begin: 0.1),
        ],
      ),
    );
  }

  Widget _buildOptionCard(int index, String text, bool isDark) {
    final isSelected = _selectedOptionIndex == index;
    final isCorrect = widget.quiz.questions[_currentQuestionIndex].correctOptionIndex == index;
    
    Color borderColor = isDark ? Colors.white12 : Colors.black12;
    Color bgColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    Color textColor = isDark ? Colors.white70 : Colors.black87;
    IconData? trailingIcon;
    Color? trailingIconColor;

    if (_showExplanation) {
      if (isCorrect) {
        borderColor = Colors.green;
        bgColor = Colors.green.withValues(alpha: isDark ? 0.2 : 0.1);
        textColor = Colors.green;
        trailingIcon = Icons.check_circle_rounded;
        trailingIconColor = Colors.green;
      } else if (isSelected) {
        borderColor = Colors.red;
        bgColor = Colors.red.withValues(alpha: isDark ? 0.2 : 0.1);
        textColor = Colors.red;
        trailingIcon = Icons.cancel_rounded;
        trailingIconColor = Colors.red;
      }
    } else {
      if (isSelected) {
        borderColor = AppTheme.primaryColor;
        bgColor = AppTheme.primaryColor.withValues(alpha: 0.1);
        textColor = AppTheme.primaryColor;
        trailingIcon = Icons.check_circle_rounded;
        trailingIconColor = AppTheme.primaryColor;
      }
    }

    return GestureDetector(
      onTap: () => _handleOptionSelect(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: 2),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: isSelected && !_showExplanation ? AppTheme.primaryColor : (_showExplanation && (isCorrect || isSelected) ? trailingIconColor : (isDark ? Colors.white10 : Colors.grey.shade100)),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  String.fromCharCode(65 + index),
                  style: TextStyle(
                    color: (isSelected || (_showExplanation && (isCorrect || isSelected))) ? Colors.white : (isDark ? Colors.white70 : Colors.black54),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                text,
                style: TextStyle(color: textColor, fontSize: 16, fontWeight: isSelected || (_showExplanation && isCorrect) ? FontWeight.bold : FontWeight.normal),
              ),
            ),
            if (trailingIcon != null) Icon(trailingIcon, color: trailingIconColor, size: 24).animate().scale(duration: 200.ms),
          ],
        ),
      ),
    ).animate().fadeIn(delay: (index * 100).ms);
  }

  Widget _buildActionFooter(bool isDark) {
    final bool isLast = _currentQuestionIndex == widget.quiz.questions.length - 1;
    String buttonText = isLast ? 'إنهاء الاختبار 🏁' : 'السؤال التالي ➡️';

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -2))],
      ),
      child: ElevatedButton(
        onPressed: _selectedOptionIndex != null && !_isSending ? _nextQuestion : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: _showExplanation ? (isLast ? Colors.purple : Colors.indigo) : AppTheme.primaryColor,
          minimumSize: const Size.fromHeight(60),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          elevation: 5,
        ),
        child: _isSending 
          ? const CircularProgressIndicator(color: Colors.white)
          : Text(
              buttonText,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
            ),
      ),
    );
  }

  Widget _buildResultScreen() {
    final double percentage = (widget.quiz.totalPoints > 0) ? (_score / widget.quiz.totalPoints) * 100 : 0;
    final bool passed = percentage >= widget.quiz.passPercentage;
    
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Stack(
        children: [
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                   Lottie.network(
                    passed 
                      ? 'https://lottie.host/79a32c4e-5b12-4217-a065-985698b58a18/Yg7Z3y7G9r.json'
                      : 'https://lottie.host/ef59392d-9669-450f-9076-2342ef99827a/6z5447x8z9.json',
                    height: 200,
                  ),
                  const SizedBox(height: 40),
                  Text(
                    passed ? 'أحسنت! لقد نجحت 🎉' : 'تجربة جديدة.. استمر في التعلم! 💪',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold),
                  ).animate().fadeIn().scale(),
                  const SizedBox(height: 24),
                  _buildResultScoreCard(percentage, passed),
                  const SizedBox(height: 40),
                  
                  _buildActionButtons(passed),
                ],
              ),
            ),
          ),
          if (passed) 
            IgnorePointer(
              child: Lottie.network(
                'https://lottie.host/02058098-9642-45e6-aac8-4b2b2913e51a/Z45Z9f8F9H.json',
                fit: BoxFit.cover, width: double.infinity, height: double.infinity,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildResultScoreCard(double percentage, bool passed) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(35),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          Text(
            '$_score / ${widget.quiz.totalPoints}',
            style: const TextStyle(color: Colors.white, fontSize: 42, fontWeight: FontWeight.w900),
          ).animate().shimmer(duration: 2.seconds),
          const SizedBox(height: 4),
          Text(
            'نقاطك المحققة',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13),
          ),
          const Divider(height: 40, color: Colors.white10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _resultStat('النسبة', '${percentage.toStringAsFixed(1)}%'),
              _resultStat('النتيجة', passed ? 'ناجح' : 'راسب'),
              _resultStat('الأسئلة', '${widget.quiz.questions.length}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _resultStat(String label, String value) {
    return Column(
      children: [
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 11)),
      ],
    );
  }

  Widget _buildActionButtons(bool passed) {
    return Column(
      children: [
         OutlinedButton.icon(
            onPressed: () => _showReviewDialog(),
            icon: const Icon(Icons.fact_check_rounded, color: Colors.white70),
            label: const Text('مراجعة الإجابات', style: TextStyle(color: Colors.white70)),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(55),
              side: const BorderSide(color: Colors.white12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: passed ? Colors.green : AppTheme.primaryColor,
              minimumSize: const Size.fromHeight(60),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            child: const Text('العودة للمنهج 🚀', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          ),
      ],
    );
  }

  void _showReviewDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        builder: (context, scrollController) => Column(
          children: [
            const SizedBox(height: 12),
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10))),
            const Padding(
              padding: EdgeInsets.all(24.0),
              child: Text('مراجعة إجاباتك ودليل التصحيح', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
            ),
            Expanded(
              child: ListView.builder(
                controller: scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                itemCount: widget.quiz.questions.length,
                itemBuilder: (context, index) {
                  final q = widget.quiz.questions[index];
                  final userAns = _userAnswers.length > index ? _userAnswers[index] : null;
                  
                  return Container(
                    margin: const EdgeInsets.only(bottom: 24),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.03), borderRadius: BorderRadius.circular(20)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('س ${index + 1}: ${q.text}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 12),
                        ...List.generate(q.options.length, (i) {
                          bool isCorrect = i == q.correctOptionIndex;
                          bool isUser = i == userAns;
                          Color color = isCorrect ? Colors.green : (isUser ? Colors.red : Colors.grey);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                Icon(isCorrect ? Icons.check_circle : (isUser ? Icons.cancel : Icons.radio_button_off), color: color, size: 16),
                                const SizedBox(width: 8),
                                Expanded(child: Text(q.options[i], style: TextStyle(color: color, fontSize: 13))),
                              ],
                            ),
                          );
                        }),
                        if (q.explanation != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: Colors.blue.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(12)),
                            child: Text('💡 شرح: ${q.explanation}', style: const TextStyle(color: Colors.blue, fontSize: 11, fontStyle: FontStyle.italic)),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showExitConfirmation() {
     showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('هل تود الانسحاب؟ 🛑'),
        content: const Text('إذا خرجت الآن لن يتم حفظ درجتك وستخسر إحدى محاولاتك.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إكمال الاختبار')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            }, 
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('انسحاب', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

