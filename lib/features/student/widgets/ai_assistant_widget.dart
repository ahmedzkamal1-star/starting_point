import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/services/ai_service.dart';
import '../quiz_screen.dart';

/// مساعد الذكاء الاصطناعي المتطور
/// 
/// يقوم بتحليل محتوى الدرس وتوليد ملخصات واختبارات تفاعلية
class AiAssistantWidget extends StatefulWidget {
  final String lessonDescription;
  final String? courseContext;

  const AiAssistantWidget({
    super.key, 
    required this.lessonDescription,
    this.courseContext,
  });

  @override
  State<AiAssistantWidget> createState() => _AiAssistantWidgetState();
}

class _AiAssistantWidgetState extends State<AiAssistantWidget> {
  bool _isLoading = false;
  String? _summary;
  List<Map<String, dynamic>>? _quiz;

  Future<void> _fetchAIContent() async {
    setState(() => _isLoading = true);

    try {
      final summary = await AiService.generateSummary(
        '${widget.courseContext ?? ""}: ${widget.lessonDescription}'
      );
      final quiz = await AiService.generateQuiz(
        '${widget.courseContext ?? ""}: ${widget.lessonDescription}'
      );

      if (mounted) {
        setState(() {
          _summary = summary;
          _quiz = quiz;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('عذراً، حدث خطأ في التواصل مع الذكاء الاصطناعي')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(isDark),
          const SizedBox(height: 24),
          Expanded(
            child: _buildContent(isDark),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.bolt, color: AppTheme.primaryColor),
        ),
        const SizedBox(width: 16),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'مساعد الذكاء الاصطناعي ✨',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Text(
                'دعنا نلخص الدرس ونختبر ذكاءك!',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    );
  }

  Widget _buildContent(bool isDark) {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: AppTheme.primaryColor),
            const SizedBox(height: 16),
            const Text(
              'جاري التفكير والتحليل... 🧠',
              style: TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
            ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 2.seconds),
          ],
        ),
      );
    }

    if (_summary == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.auto_awesome, size: 64, color: AppTheme.primaryColor),
            const SizedBox(height: 16),
            const Text(
              'جاهز للمساعدة؟',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'سأقوم بتلخص الدرس وتوليد أهم الأسئلة المتوقعة لك.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _fetchAIContent,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text(
                'ابدأ التحليل الآن 🚀',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ).animate().fadeIn().scale(),
      );
    }

    return ListView(
      physics: const BouncingScrollPhysics(),
      children: [
        _buildSectionHeader('📌 ملخص الدرس السريع'),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 10,
              ),
            ],
          ),
          child: Text(
            _summary!,
            style: TextStyle(
              fontSize: 15,
              height: 1.8,
              color: isDark ? Colors.white70 : Colors.black87,
            ),
          ),
        ).animate().fadeIn().slideY(begin: 0.1),
        const SizedBox(height: 32),
        _buildSectionHeader('🎯 اختبر مدى استيعابك'),
        if (_quiz != null && _quiz!.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF4F46E5), Color(0xFF6366F1)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                const Text(
                  'لقد قمت بتوليد اختبار مخصص لهذا الدرس!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => QuizScreen(questions: _quiz!),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF4F46E5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('ابدأ التحدي الآن ✨'),
                ),
              ],
            ),
          ).animate().fadeIn().scale(),
          const SizedBox(height: 24),
          const Text(
            'معاينة لأحد الأسئلة:',
            style: TextStyle(fontSize: 13, color: Colors.grey, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          _buildQuizPreviewCard(_quiz![0], isDark),
        ] else
          const Center(child: Text('لم أستطع توليد اختبار لهذا المحتوى.')),
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildQuizPreviewCard(Map<String, dynamic> quizData, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            quizData['question'] ?? '',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 12),
          Text(
            'هذا السؤال مأخوذ من صلب المحتوى الذي درسته الآن.',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }
}
