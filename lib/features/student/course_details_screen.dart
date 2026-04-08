import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../auth/providers/auth_provider.dart';
import '../courses/models/quiz_model.dart';
import '../courses/screens/quiz_screen.dart';
import '../../core/theme/app_theme.dart';
import '../courses/services/mux_service.dart';
import '../courses/widgets/secure_video_player.dart';
import 'widgets/ai_assistant_widget.dart';

class CourseDetailsScreen extends ConsumerStatefulWidget {
  const CourseDetailsScreen({super.key});

  @override
  ConsumerState<CourseDetailsScreen> createState() => _CourseDetailsScreenState();
}

class _CourseDetailsScreenState extends ConsumerState<CourseDetailsScreen> {
  late List<Map<String, String>> _lessons;
  int _currentLessonIndex = 0;

  @override
  void initState() {
    super.initState();
    _lessons = MuxService.getDemoVideos();
  }

  @override
  Widget build(BuildContext context) {
    final currentLesson = _lessons[_currentLessonIndex];
    final user = ref.watch(userModelProvider).value;
    final studentInfo = user != null ? '${user.name} - ${user.phone}' : 'طالب تجريبي';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Column(
          children: [
            // مشغل الفيديو الآمن مع العلامة المائية
            SecureVideoPlayer(
              key: ValueKey(currentLesson['playbackId']),
              videoId: 'lesson_${_currentLessonIndex}', // معرف فريد للتحميل
              playbackId: currentLesson['playbackId']!,
              studentName: studentInfo,
            ),

            // تفاصيل الكورس
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // عنوان الدرس الحالي
                    Text(
                      currentLesson['title']!,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.timer_outlined, size: 16, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text(currentLesson['duration']!, style: const TextStyle(color: Colors.grey)),
                        const SizedBox(width: 16),
                        const Icon(Icons.star, color: Colors.amber, size: 16),
                        const SizedBox(width: 4),
                        const Text('4.9', style: TextStyle(color: Colors.grey)),
                        const SizedBox(width: 16),
                        const Icon(Icons.person_outline, size: 16, color: Colors.grey),
                        const SizedBox(width: 4),
                        const Text('د. خالد محمود', style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // التبويبات
                    DefaultTabController(
                      length: 3,
                      child: Column(
                        children: [
                          TabBar(
                            labelColor: AppTheme.primaryColor,
                            unselectedLabelColor: Colors.grey,
                            indicatorColor: AppTheme.primaryColor,
                            tabs: [
                              Tab(text: 'الدروس'),
                              Tab(text: 'عن الكورس'),
                              Tab(text: 'مساعد AI 🤖'),
                            ],
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            height: 400,
                            child: TabBarView(
                              children: [
                                _buildLessonsList(),
                                _buildAboutCourse(),
                                _buildAIAssistant(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLessonsList() {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _lessons.length,
      itemBuilder: (context, index) {
        final lesson = _lessons[index];
        final isPlaying = index == _currentLessonIndex;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: isPlaying ? AppTheme.primaryColor.withOpacity(0.1) : null,
            borderRadius: BorderRadius.circular(12),
            border: isPlaying ? Border.all(color: AppTheme.primaryColor.withOpacity(0.4)) : null,
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: isPlaying ? AppTheme.primaryColor : AppTheme.primaryColor.withOpacity(0.1),
              child: isPlaying
                  ? const Icon(Icons.pause, color: Colors.white, size: 20)
                  : Text('${index + 1}', style: TextStyle(color: AppTheme.primaryColor)),
            ),
            title: Text(
              lesson['title']!,
              style: TextStyle(fontWeight: isPlaying ? FontWeight.bold : FontWeight.normal),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(lesson['duration']!),
                if (isPlaying)
                  TextButton.icon(
                    onPressed: () {
                      // تشغيل اختبار تجريبي
                      Navigator.push(context, MaterialPageRoute(builder: (_) => StudentQuizScreen(
                        quiz: QuizModel(
                          id: 'quiz_${index}',
                          title: 'اختبار: ${lesson['title']}',
                          description: 'اختبر نفسك في مفاهيم هذا الدرس لربح النقاط.',
                          questions: [
                            QuestionModel(text: 'ما هو المفهوم الأساسي لهذا الدرس؟', options: ['الجاذبية', 'السرعة', 'القوة', 'الطاقة'], correctOptionIndex: 0),
                            QuestionModel(text: 'هل هذا الدرس سهل؟', options: ['نعم', 'لا', 'ممكن', 'ليس دائماً'], correctOptionIndex: 0),
                          ],
                        ),
                      )));
                    },
                    icon: const Icon(Icons.quiz_outlined, size: 16, color: AppTheme.primaryColor),
                    label: const Text('ابدأ الاختبار الآن ✍️', style: TextStyle(fontSize: 12, color: AppTheme.primaryColor)),
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                  ),
              ],
            ),
            trailing: isPlaying
                ? const Icon(Icons.equalizer, color: AppTheme.primaryColor)
                : const Icon(Icons.play_circle_outline, color: Colors.grey),
            onTap: () {
              setState(() {
                _currentLessonIndex = index;
              });
            },
          ),
        );
      },
    );
  }

  Widget _buildAboutCourse() {
    return Padding(
      padding: EdgeInsets.all(8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'وصف الكورس',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          SizedBox(height: 12),
          Text(
            'هذا الكورس يتناول أساسيات الفيزياء الحديثة وتطبيقاتها العلمية بطريقة مبسطة وشاملة لطلاب الثانوية العامة. يشمل قوانين نيوتن، الطاقة الكامنة والحركية، والموجات الكهرومغناطيسية.',
            style: TextStyle(fontSize: 15, height: 1.8, color: Colors.grey),
          ),
          SizedBox(height: 24),
          Row(
            children: [
              Icon(Icons.video_library, color: AppTheme.primaryColor),
              SizedBox(width: 8),
              Text('3 فيديوهات'),
              SizedBox(width: 24),
              Icon(Icons.access_time, color: AppTheme.primaryColor),
              SizedBox(width: 8),
              Text('46 دقيقة'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAIAssistant() {
    return AiAssistantWidget(
      lessonDescription: 'هذا الكورس يتناول أساسيات الفيزياء الحديثة وتطبيقاتها العلمية بطريقة مبسطة وشاملة لطلاب الثانوية العامة. يشمل قوانين نيوتن، الطاقة الكامنة والحركية، والموجات الكهرومغناطيسية.',
    );
  }
}
