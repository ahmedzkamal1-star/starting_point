import 'dart:ui' as ui;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:screen_protector/screen_protector.dart';
import '../../core/theme/app_theme.dart';
import '../../core/services/security_service.dart';
import '../common/widgets/error_state_widget.dart';

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
//  QuizScreen — Premium Secure Edition 🏆
//  التحسينات:
//  1. حماية الشاشة من التصوير (ScreenProtector)
//  2. تصميم Glassmorphic عصري
//  3. RepaintBoundary لعزل التايمر وتحسين الأداء
//  4. أنيميشن تبديل الأسئلة (Slide & Fade)
//  5. نظام مكافآت (Points) مرئي ومحفز
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class QuizScreen extends StatefulWidget {
  final List<Map<String, dynamic>> questions;

  const QuizScreen({super.key, required this.questions});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  int _currentIndex = 0;
  int _score = 0;
  int? _selectedOptionIndex;
  bool _isAnswered = false;
  
  int _secondsLeft = 30;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _activateSecurity();
    _startTimer();
  }

  Future<void> _activateSecurity() async {
    try {
      await ScreenProtector.preventScreenshotOn();
      await SecurityService.enableScreenProtection();
    } catch (_) {}
  }

  void _startTimer() {
    _timer?.cancel();
    _secondsLeft = 30;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft > 0) {
        setState(() { _secondsLeft--; });
      } else {
        _handleNext(); 
      }
    });
  }

  void _handleOptionSelected(int index) {
    if (_isAnswered) return;

    setState(() {
      _selectedOptionIndex = index;
      _isAnswered = true;
      if (index == widget.questions[_currentIndex]['correctAnswerIndex']) {
        _score++;
      }
    });
    
    _timer?.cancel();
  }

  void _handleNext() {
    if (_currentIndex < widget.questions.length - 1) {
      setState(() {
        _currentIndex++;
        _selectedOptionIndex = null;
        _isAnswered = false;
      });
      _startTimer();
    } else {
      _showResult();
    }
  }

  Future<void> _showResult() async {
    _timer?.cancel();
    
    final user = Supabase.instance.client.auth.currentUser;
    if (user != null) {
      try {
        final client = Supabase.instance.client;
        
        await client.from('quiz_results').insert({
          'student_id': user.id,
          'score': _score,
          'total_questions': widget.questions.length,
          'percentage': (_score / widget.questions.length) * 100,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });

        final userDoc = await client.from('profiles').select('completed_items, points').eq('id', user.id).maybeSingle();
        final currentCompleted = List<String>.from(userDoc?['completed_items'] ?? userDoc?['completedItems'] ?? []);
        currentCompleted.add('quiz_completed_${DateTime.now().millisecondsSinceEpoch}');
        final currentPoints = (userDoc?['points'] ?? 0) as int;
        
        await client.from('profiles').update({
          'completed_items': currentCompleted,
          'points': currentPoints + (_score * 5),
        }).eq('id', user.id);

      } catch (e) {
        debugPrint('Failed to save quiz result: $e');
      }
    }

    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 16),
              Container(
                width: 80, height: 80,
                decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), shape: BoxShape.circle),
                child: const Icon(Icons.emoji_events_rounded, color: AppTheme.primaryColor, size: 40),
              ).animate().scale(duration: 600.ms, curve: Curves.easeOutBack),
              const SizedBox(height: 24),
              const Text('انتهى الاختبار! 🎉', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text('درجتك النهائية هي:', style: TextStyle(color: Colors.grey[600], fontSize: 14)),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                decoration: BoxDecoration(color: AppTheme.primaryColor, borderRadius: BorderRadius.circular(20)),
                child: Text(
                  '$_score / ${widget.questions.length}',
                  style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Colors.white),
                ),
              ),
              const SizedBox(height: 20),
              Text('لقد حصلت على +${_score * 5} نقطة! 🌟', style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context); 
                    Navigator.pop(context); 
                  },
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const Text('العودة للدرس', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    ScreenProtector.preventScreenshotOff();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    if (widget.questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('اختبار'), centerTitle: true),
        body: ErrorStateWidget(
          title: 'لا توجد أسئلة حالياً',
          subtitle: 'يرجى مراجعة الإدارة أو المحاولة لاحقاً',
          onRetry: () => Navigator.pop(context),
        ),
      );
    }

    final question = widget.questions[_currentIndex];
    final List<String> options = List<String>.from(question['options']);

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text('اختبر معلوماتك 📝', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          centerTitle: true,
          automaticallyImplyLeading: false,
        ),
        body: Column(
          children: [
            // Progress Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: (_currentIndex + 1) / widget.questions.length,
                  backgroundColor: isDark ? Colors.white10 : Colors.grey[200],
                  color: AppTheme.primaryColor,
                  minHeight: 8,
                ),
              ),
            ),
            
            // Timer Card
            RepaintBoundary(
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 16),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: _secondsLeft < 10 ? Colors.red.withValues(alpha: 0.1) : AppTheme.primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.timer_outlined, size: 18, color: _secondsLeft < 10 ? Colors.red : AppTheme.primaryColor),
                    const SizedBox(width: 8),
                    Text(
                      '00:$_secondsLeft',
                      style: TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w900, 
                        color: _secondsLeft < 10 ? Colors.red : AppTheme.primaryColor,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Question Text Card
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: isDark ? AppTheme.surfaceDark : Colors.white,
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 20, offset: const Offset(0, 10))],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'سؤال ${_currentIndex + 1} من ${widget.questions.length}',
                            style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            question['question'],
                            style: TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w900, 
                              color: isDark ? Colors.white : Colors.black87,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ).animate(key: ValueKey(_currentIndex)).fadeIn().slideX(begin: 0.2, curve: Curves.easeOutCubic),
                    
                    const SizedBox(height: 24),
                    
                    // Options List
                    ...List.generate(options.length, (index) {
                      final opt = options[index];
                      bool isCorrect = _isAnswered && index == question['correctAnswerIndex'];
                      bool isWrong = _isAnswered && index == _selectedOptionIndex && index != question['correctAnswerIndex'];
                      
                      Color cardColor = isDark ? AppTheme.surfaceDark : Colors.white;
                      Color borderColor = Colors.transparent;
                      if (isCorrect) borderColor = Colors.green;
                      if (isWrong) borderColor = Colors.red;

                      return GestureDetector(
                        onTap: () => _handleOptionSelected(index),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 400),
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: borderColor, width: 2),
                            boxShadow: [
                              if (isCorrect) BoxShadow(color: Colors.green.withValues(alpha: 0.2), blurRadius: 10),
                              if (isWrong) BoxShadow(color: Colors.red.withValues(alpha: 0.2), blurRadius: 10),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 32, height: 32,
                                decoration: BoxDecoration(
                                  color: isCorrect ? Colors.green : (isWrong ? Colors.red : (isDark ? Colors.white10 : Colors.grey[100])),
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: isCorrect || isWrong 
                                    ? Icon(isCorrect ? Icons.check : Icons.close, color: Colors.white, size: 18)
                                    : Text(String.fromCharCode(65 + index), style: const TextStyle(fontWeight: FontWeight.bold)),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Text(
                                  opt, 
                                  style: TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.bold,
                                    color: isDark ? Colors.white : Colors.black87,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ).animate(delay: (index * 100).ms).fadeIn().slideY(begin: 0.1);
                    }),
                  ],
                ),
              ),
            ),
            
            // Next Button
            if (_isAnswered)
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _handleNext,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      elevation: 8,
                      shadowColor: AppTheme.primaryColor.withValues(alpha: 0.4),
                    ),
                    child: Text(
                      _currentIndex < widget.questions.length - 1 ? 'السؤال التالي ⬅️' : 'عرض النتيجة النهائية 🏁',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                    ),
                  ),
                ).animate().fadeIn().scale(),
              ),
          ],
        ),
      ),
    );
  }
}
