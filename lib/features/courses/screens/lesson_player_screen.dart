import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/course_model.dart';
import '../models/quiz_model.dart';
import '../services/course_service.dart';
import '../widgets/secure_video_player.dart';
import '../../common/pdf_view_screen.dart';
import 'quiz_screen.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/services/secure_download_service.dart';

class LessonPlayerScreen extends ConsumerStatefulWidget {
  final String courseId;
  final CourseItem lesson;
  final List<CourseItem> attachments;
  final VoidCallback? onComplete;

  const LessonPlayerScreen({
    super.key,
    required this.courseId,
    required this.lesson,
    this.attachments = const [],
    this.onComplete,
  });

  @override
  ConsumerState<LessonPlayerScreen> createState() => _LessonPlayerScreenState();
}

class _LessonPlayerScreenState extends ConsumerState<LessonPlayerScreen> {
  final CourseService _courseService = CourseService();
  bool _isCompleted = false;
  bool _isLoading = true;
  QuizModel? _quiz;
  CourseModel? _course;

  @override
  void initState() {
    super.initState();
    _initScreen();
  }

  Future<void> _initScreen() async {
    // تشغيل العمليات بالتوازي لسرعة التحميل
    await Future.wait([
      _checkCompletionStatus(),
      _loadQuizIfNeeded(),
      _loadCourseData(),
    ]);
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _checkCompletionStatus() async {
    final user = ref.read(userModelProvider).valueOrNull;
    if (user == null) return;

    final completionKey = '${widget.courseId}_${widget.lesson.id}';
    final isCompleted = user.completedItems.contains(completionKey);
    
    if (mounted) {
      setState(() => _isCompleted = isCompleted);
    }
  }

  Future<void> _loadQuizIfNeeded() async {
    if (widget.lesson.quizId == null || widget.lesson.quizId!.isEmpty) return;
    
    try {
      final doc = await _courseService.getQuiz(widget.lesson.quizId!);
      if (doc != null && mounted) {
        setState(() {
          _quiz = QuizModel.fromMap(doc, doc['id'].toString());
        });
      }
    } catch (e) {
      debugPrint('Error loading quiz: $e');
    }
  }

  Future<void> _loadCourseData() async {
    try {
      final doc = await Supabase.instance.client.from('courses').select().eq('id', widget.courseId).single();
      if (mounted) {
        setState(() {
          _course = CourseModel.fromMap(doc, doc['id'].toString());
        });
        _prefetchNextLesson();
      }
    } catch (e) {
      debugPrint('Error loading course data: $e');
    }
  }

  void _prefetchNextLesson() {
    if (_course == null) return;
    
    // البحث عن الدرس الحالي في المنهج لتحديد الدرس التالي
    try {
      CourseItem? nextItem;
      bool foundCurrent = false;
      
      for (var week in _course!.weeks) {
        for (var item in week.items) {
          if (foundCurrent) {
            nextItem = item;
            break;
          }
          if (item.id == widget.lesson.id) {
            foundCurrent = true;
          }
        }
        if (nextItem != null) break;
      }

      if (nextItem != null && nextItem.url != null) {
        if (nextItem.type == CourseItemType.video) {
          // يمكن هنا تجهيز رابط الفيديو مستقبلاً إذا كان المحرك يدعم ذلك
          debugPrint('🚀 Prefetching next video: ${nextItem.title}');
        } else if (nextItem.type == CourseItemType.pdf) {
          debugPrint('📄 Prefetching next PDF: ${nextItem.title}');
          // التحميل المسبق للـ PDF (اختياري)
        }
      }
    } catch (e) {
      debugPrint('Error in prefetch: $e');
    }
  }

  Future<void> _markAsCompleted() async {
    // 1. حماية ضد الضغط المتعدد (Race Condition Guard)
    if (_isCompleted || _isLoading) return;

    final user = ref.read(userModelProvider).valueOrNull;
    if (user == null) {
      showErrorSnackBar(context, 'الرجاء تسجيل الدخول أولاً');
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _courseService.markLessonComplete(
        userId: user.uid,
        courseId: widget.courseId,
        lessonId: widget.lesson.id,
        pointsToAdd: 5,
        isFreeCourse: _course?.isFree ?? false,
      );

      if (mounted) {
        HapticFeedback.mediumImpact();
        setState(() {
          _isCompleted = true;
          _isLoading = false;
        });
        showSuccessSnackBar(context, '🎉 تهانينا! لقد أكملت هذا الدرس بنجاح، استمر في التقدم!');
        if (widget.onComplete != null) widget.onComplete!();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        showErrorSnackBar(context, 'فشل حفظ التقدم: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = ref.watch(userModelProvider).valueOrNull;
    final studentName = user?.name ?? 'طالب';

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        body: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverAppBar(
              title: Text(
                widget.lesson.title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                overflow: TextOverflow.ellipsis,
              ),
              pinned: true,
              backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
              foregroundColor: isDark ? Colors.white : Colors.black,
              elevation: 0,
              actions: [
                if (widget.lesson.duration != null)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.access_time, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          widget.lesson.duration!,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                if (widget.lesson.canDownload && widget.lesson.url != null && widget.lesson.url!.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.download_for_offline_rounded, color: AppTheme.primaryColor),
                    onPressed: () => _downloadFile(widget.lesson.url!, widget.lesson.title),
                    tooltip: 'تحميل الدرس',
                  ),
              ],
            ),
            
            SliverToBoxAdapter(
              child: Center(
                child: SizedBox(
                  width: MediaQuery.of(context).size.width > 1100 ? 1000 : MediaQuery.of(context).size.width,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.lesson.type == CourseItemType.video)
                        _buildVideoPlayer(studentName, isDark)
                      else if (widget.lesson.type == CourseItemType.pdf)
                        _buildPdfPreview(context, isDark)
                      else if (widget.lesson.type == CourseItemType.exam)
                        _buildQuizPreview(context, isDark),

                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.lesson.title,
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : Colors.black87,
                              ),
                            ).animate().fadeIn().slideX(begin: -0.1),
                            
                            const SizedBox(height: 8),
                            
                            Text(
                              widget.lesson.type == CourseItemType.exam
                                ? 'اختبر معلوماتك لفتح المحتوى القادم 🏆'
                                : 'استمتع بالدرس وركز في أهم النقاط التعليمية 🏔️',
                              style: const TextStyle(color: Colors.grey, fontSize: 13),
                            ),
                            
                            const SizedBox(height: 32),
                            
                            if (widget.attachments.isNotEmpty) ...[
                              _buildAttachmentsSection(isDark),
                              const SizedBox(height: 24),
                            ],

                            if (_quiz != null) ...[
                              _buildQuizBanner(context, isDark),
                              const SizedBox(height: 24),
                            ],

                            _buildCompletionButton(isDark),
                            
                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideoPlayer(String studentName, bool isDark) {
    final user = ref.watch(userModelProvider).valueOrNull;
    
    // [SECURITY CHECK] Final gatekeeper for content access
    final bool isEnrolled = user?.enrolledCourses.contains(widget.courseId.toString()) ?? false;
    final bool isContentAccessible = isEnrolled || !(_course?.isFree == false && widget.lesson.isLocked);

    if (!isContentAccessible) {
      return Container(
        height: 250,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.black,
          image: _course?.coverImageUrl != null 
            ? DecorationImage(image: NetworkImage(_course!.coverImageUrl!), fit: BoxFit.cover, opacity: 0.3)
            : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_outline_rounded, color: AppTheme.primaryColor, size: 50),
            const SizedBox(height: 16),
            const Text(
              'هذا المحتوى مخصص للمشتركين فقط 🔐',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
              child: const Text('العودة للاشتراك'),
            ),
          ],
        ),
      );
    }

    if (widget.lesson.url == null || widget.lesson.url!.isEmpty) {
      return Container(
        height: 250,
        color: Colors.black,
        child: const Center(child: Text('لا يوجد رابط فيديو', style: TextStyle(color: Colors.white))),
      );
    }

    return SecureVideoPlayer(
      videoId: widget.lesson.id,
      playbackId: widget.lesson.url!,
      studentName: studentName,
      studentPhone: user?.phone,
      courseTitle: _course?.title,
      videoTitle: widget.lesson.title,
    );
  }

  Widget _buildPdfPreview(BuildContext context, bool isDark) {
    return GestureDetector(
      onTap: () {
        if (widget.lesson.url != null && widget.lesson.url!.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PdfViewScreen(
                pdfUrl: widget.lesson.url!,
                title: widget.lesson.title,
                canDownload: widget.lesson.canDownload,
              ),
            ),
          );
        }
      },
      child: Container(
        height: 200,
        width: double.infinity,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.grey[200],
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(Icons.picture_as_pdf, size: 80, color: isDark ? Colors.white24 : Colors.red.shade200),
            Positioned(
              bottom: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text('اضغط لفتح ملف PDF 📄', style: TextStyle(color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuizPreview(BuildContext context, bool isDark) {
    return Container(
      height: 200,
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [Color(0xFF1e40af), Color(0xFF3b82f6)]),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.quiz_rounded, size: 60, color: Colors.white),
            const SizedBox(height: 12),
            Text(
              widget.lesson.title,
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: () => _startQuiz(context),
              icon: const Icon(Icons.play_arrow),
              label: const Text('بدء الاختبار'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.blue,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttachmentsSection(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.folder_open_rounded, color: AppTheme.primaryColor),
            SizedBox(width: 12),
            Text('الملفات المرفقة 📂', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 16),
        ...widget.attachments.map((att) => _buildAttachmentCard(att, isDark)).toList(),
      ],
    );
  }

  Widget _buildAttachmentCard(CourseItem att, bool isDark) {
    final bool isPdf = att.type == CourseItemType.pdf;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: (isPdf ? Colors.red : Colors.blue).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            isPdf ? Icons.picture_as_pdf_outlined : Icons.link,
            color: isPdf ? Colors.red : Colors.blue,
            size: 24,
          ),
        ),
        title: Text(att.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        subtitle: Text(isPdf ? 'ملف PDF تعليمي' : 'رابط خارجي', style: const TextStyle(fontSize: 11, color: Colors.grey)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (att.canDownload && att.url != null && att.url!.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.download_rounded, color: AppTheme.primaryColor, size: 20),
                onPressed: () => _downloadFile(att.url!, att.title),
                tooltip: 'تحميل الملف',
              ),
            const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
          ],
        ),
        onTap: () async {
          if (att.url == null || att.url!.isEmpty) {
            showErrorSnackBar(context, 'الرابط غير متوفر حالياً ⚠️');
            return;
          }

          if (isPdf) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PdfViewScreen(
                  pdfUrl: att.url!,
                  title: att.title,
                  canDownload: att.canDownload,
                ),
              ),
            );
          } else {
            // فتح الروابط الخارجية في المتصفح مباشرة
            final uri = Uri.parse(att.url!.trim());
            if (await canLaunchUrl(uri)) {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            } else {
              showErrorSnackBar(context, 'تعذر فتح هذا الرابط 🛑');
            }
          }
        },
      ),
    ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1);
  }

  Widget _buildQuizBanner(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)]),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6366F1).withValues(alpha: 0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.quiz_rounded, color: Colors.white, size: 36),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('اختبار قصير 📝', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                Text(
                  '${_quiz!.totalQuestions} أسئلة - ${_quiz!.timeLimitMinutes} دقائق',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () => _startQuiz(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF6366F1),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('ابدأ الآن', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildCompletionButton(bool isDark) {
    if (_isCompleted) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: Colors.green.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 12),
            Text('تم إكمال هذا الدرس ✓', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
          ],
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 60,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _markAsCompleted,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primaryColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          elevation: 0,
        ),
        child: _isLoading
            ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
            : const Text('تمييز كـ "مكتمل" ✅', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
      ),
    ).animate().shimmer(delay: 1.seconds, duration: 2.seconds);
  }

  void _startQuiz(BuildContext context) {
    if (_quiz == null) return;
    
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => StudentQuizScreen(
          quiz: _quiz!,
          courseId: widget.courseId,
          onComplete: () {
            _checkCompletionStatus();
          },
        ),
      ),
    );
  }

  Future<void> _downloadFile(String url, String title) async {
    final user = ref.read(userModelProvider).valueOrNull;
    final isPdf = widget.lesson.type == CourseItemType.pdf || url.toLowerCase().contains('.pdf');

    if (isPdf && user != null) {
      await SecureDownloadService.downloadAndWatermarkPdf(
        context: context,
        url: url,
        fileName: title,
        studentName: user.name,
        studentPhone: user.phone,
      );
      return;
    }

    final uri = Uri.parse(url.trim());
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (mounted) showSuccessSnackBar(context, 'جاري فتح الرابط للتحميل... 📥');
      } else {
        if (mounted) showErrorSnackBar(context, 'تعذر بدء التحميل 🛑');
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'خطأ في التحميل: $e');
    }
  }
}

