import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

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
  
  // نظام المؤقت (Timer)
  int _secondsLeft = 30;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _secondsLeft = 30;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft > 0) {
        setState(() {
          _secondsLeft--;
        });
      } else {
        _handleNext(); // التوجه للسؤال التالي تلقائياً عند انتهاء الوقت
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

  void _showResult() {
    _timer?.cancel();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Center(child: Text('انتهى الاختبار! 🎉')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('أحسنت صنعاً في مذاكرة هذا الدرس.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[600])),
              const SizedBox(height: 24),
              const Text('درجتك النهائية:', style: TextStyle(fontSize: 18)),
              const SizedBox(height: 8),
              Text(
                '$_score من ${widget.questions.length}',
                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context); // غلق الديالوج
                  Navigator.pop(context); // العودة للدرس
                },
                child: const Text('العودة للدرس'),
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final question = widget.questions[_currentIndex];
    final List<String> options = List<String>.from(question['options']);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('اختبر معلوماتك 📝'),
          centerTitle: true,
          automaticallyImplyLeading: false,
        ),
        body: Column(
          children: [
            // شريط التقدم والمؤقت
            LinearProgressIndicator(
              value: (_currentIndex + 1) / widget.questions.length,
              backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
              color: AppTheme.primaryColor,
              minHeight: 8,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.timer_outlined, color: _secondsLeft < 10 ? Colors.red : Colors.grey),
                const SizedBox(width: 8),
                Text(
                  '00:$_secondsLeft',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: _secondsLeft < 10 ? Colors.red : null,
                  ),
                ),
              ],
            ),
            
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'سؤال ${_currentIndex + 1}:',
                      style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      question['question'],
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 40),
                    
                    ...List.generate(options.length, (index) {
                      final opt = options[index];
                      Color? borderColor = Colors.grey.withOpacity(0.3);
                      Color? bgColor = Colors.transparent;

                      if (_isAnswered) {
                        if (index == question['correctAnswerIndex']) {
                          borderColor = Colors.green;
                          bgColor = Colors.green.withOpacity(0.1);
                        } else if (index == _selectedOptionIndex) {
                          borderColor = Colors.red;
                          bgColor = Colors.red.withOpacity(0.1);
                        }
                      }

                      return GestureDetector(
                        onTap: () => _handleOptionSelected(index),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: bgColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: borderColor!, width: 2),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(child: Text(opt, style: const TextStyle(fontSize: 16))),
                              if (_isAnswered)
                                Icon(
                                  index == question['correctAnswerIndex']
                                      ? Icons.check_circle
                                      : (index == _selectedOptionIndex ? Icons.cancel : null),
                                  color: index == question['correctAnswerIndex'] ? Colors.green : Colors.red,
                                ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            
            if (_isAnswered)
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: ElevatedButton(
                  onPressed: _handleNext,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                  ),
                  child: Text(_currentIndex < widget.questions.length - 1 ? 'السؤال التالي' : 'عرض النتيجة'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
