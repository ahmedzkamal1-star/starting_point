import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../courses/services/ai_service.dart';
import '../quiz_screen.dart';

class AiAssistantWidget extends StatefulWidget {
  final String lessonDescription;

  const AiAssistantWidget({super.key, required this.lessonDescription});

  @override
  State<AiAssistantWidget> createState() => _AiAssistantWidgetState();
}

class _AiAssistantWidgetState extends State<AiAssistantWidget> {
  bool _isLoading = false;
  String? _summary;
  List<Map<String, dynamic>>? _quiz;

  Future<void> _fetchAIContent() async {
    setState(() {
      _isLoading = true;
    });

    final summary = await AiService.generateSummary(widget.lessonDescription);
    final quiz = await AiService.generateQuiz(widget.lessonDescription);

    if (mounted) {
      setState(() {
        _summary = summary;
        _quiz = quiz;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_summary == null && !_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.auto_awesome, size: 60, color: AppTheme.primaryColor),
            const SizedBox(height: 16),
            const Text('مساعدك الذكي مستعد 🤖', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('انقر لبدء تحليل الدرس وتوليد الملخص والأسئلة', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _fetchAIContent,
              icon: const Icon(Icons.flash_on),
              label: const Text('حلل الدرس الآن'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      );
    }

    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: AppTheme.primaryColor),
            SizedBox(height: 16),
            Text('جاري التفكير والتحليل... 🧠', style: TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold)),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('📌 ملخص الدرس'),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.05),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.primaryColor.withOpacity(0.2)),
            ),
            child: Text(
              _summary ?? '',
              style: const TextStyle(fontSize: 15, height: 1.6),
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionTitle('🎯 اختبر نفسك'),
          if (_quiz != null && _quiz!.isNotEmpty) ...[
            const Text('مستعد لقياس مستواك؟ الأسئلة جاهزة بناءً على ما شاهدته.', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => QuizScreen(questions: _quiz!),
                    ),
                  );
                },
                icon: const Icon(Icons.assignment_turned_in),
                label: const Text('ابدأ الاختبار الآن'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text('معاينة سريعة للأسئلة:', style: TextStyle(color: Colors.grey[600], fontSize: 13)),
            const SizedBox(height: 8),
            ..._quiz!.take(1).map((q) => _buildQuizCard(q)).toList()
          ] else
            const Text('لم يتم توليد أسئلة لهذا الدرس.', style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildQuizCard(Map<String, dynamic> quizData) {
    final List<String> options = List<String>.from(quizData['options']);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              quizData['question'],
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            ...options.map((opt) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.withOpacity(0.3)),
                ),
                child: RadioListTile<String>(
                  title: Text(opt),
                  value: opt,
                  groupValue: null, // لم يتم ربط المنطق الداخلي للإجابات بعد للاختصار
                  onChanged: (val) {},
                  activeColor: AppTheme.primaryColor,
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
