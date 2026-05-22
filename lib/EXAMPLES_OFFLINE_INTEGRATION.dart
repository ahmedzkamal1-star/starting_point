/**
 * ═══════════════════════════════════════════════════════════════════════════════
 * EXAMPLE: How to Use Offline Features in CourseDetailsScreen
 * ═══════════════════════════════════════════════════════════════════════════════
 * 
 * This file shows EXAMPLES of how to integrate offline features.
 * DO NOT USE THIS FILE DIRECTLY - it's for reference only.
 * Instead, add these code snippets to your actual screens.
 */

/**
 * EXAMPLE 1: CourseDetailsScreen with Offline Support
 * ───────────────────────────────────────────────────────
 */

/*
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:one_pixel/core/providers/offline_provider.dart';
import 'package:one_pixel/core/services/local_db_service.dart';
import 'package:one_pixel/core/services/video_offline_manager.dart';
import 'package:one_pixel/features/common/screens/no_internet_screen.dart';
import 'package:one_pixel/features/common/widgets/video_download_button.dart';

class CourseDetailsScreenExample extends ConsumerWidget {
  final String courseId;
  final String courseName;
  
  const CourseDetailsScreenExample({
    required this.courseId,
    required this.courseName,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOffline = ref.watch(offlineStateProvider);
    
    return Scaffold(
      appBar: AppBar(
        title: Text(courseName),
      ),
      body: OfflineIndicator(
        child: Column(
          children: [
            // Show warning when offline
            if (isOffline)
              Container(
                color: Colors.orange.shade100,
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(Icons.warning_outlined, color: Colors.orange),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'أنت في وضع عدم الاتصال - يمكنك المشاهدة من الفيديوهات المحملة فقط',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            
            // Course content
            Expanded(
              child: ListView.builder(
                itemCount: 5, // Replace with actual lessons count
                itemBuilder: (context, index) {
                  return LessonTile(
                    lessonId: 'lesson_$index',
                    lessonTitle: 'درس رقم ${index + 1}',
                    videoUrl: 'https://example.com/video_$index.mp4',
                    courseId: courseId,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LessonTile extends StatefulWidget {
  final String lessonId;
  final String lessonTitle;
  final String videoUrl;
  final String courseId;
  
  const LessonTile({
    required this.lessonId,
    required this.lessonTitle,
    required this.videoUrl,
    required this.courseId,
  });

  @override
  State<LessonTile> createState() => _LessonTileState();
}

class _LessonTileState extends State<LessonTile> {
  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(widget.lessonTitle),
      subtitle: const Text('استخدم الزر أدناه لتحميل الفيديو'),
      trailing: VideoDownloadButton(
        videoUrl: widget.videoUrl,
        videoId: widget.lessonId,
        videoTitle: widget.lessonTitle,
        onDownloadStart: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('جاري التحميل...')),
          );
        },
        onDownloadComplete: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✓ تم تحميل الفيديو بنجاح'),
              backgroundColor: Colors.green,
            ),
          );
        },
        onError: (error) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ خطأ: $error'),
              backgroundColor: Colors.red,
            ),
          );
        },
      ),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => VideoPlayerScreenExample(
              lessonId: widget.lessonId,
              lessonTitle: widget.lessonTitle,
              courseId: widget.courseId,
              videoUrl: widget.videoUrl,
            ),
          ),
        );
      },
    );
  }
}

class VideoPlayerScreenExample extends StatefulWidget {
  final String lessonId;
  final String lessonTitle;
  final String courseId;
  final String videoUrl;
  
  const VideoPlayerScreenExample({
    required this.lessonId,
    required this.lessonTitle,
    required this.courseId,
    required this.videoUrl,
  });

  @override
  State<VideoPlayerScreenExample> createState() => _VideoPlayerScreenExampleState();
}

class _VideoPlayerScreenExampleState extends State<VideoPlayerScreenExample> {
  int _currentPosition = 0;
  late Future<bool> _isOfflineFuture;

  @override
  void initState() {
    super.initState();
    _isOfflineFuture = VideoOfflineManager.isVideoAvailableOffline(widget.lessonId);
  }

  void _saveProgress() async {
    // Save progress every time video position changes
    await LocalDatabaseService.saveProgressLocally(
      lessonId: widget.lessonId,
      courseId: widget.courseId,
      position: _currentPosition,
    );
    
    debugPrint('Progress saved: $_currentPosition ms');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.lessonTitle),
      ),
      body: FutureBuilder<bool>(
        future: _isOfflineFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final isDownloaded = snapshot.data ?? false;

          return SingleChildScrollView(
            child: Column(
              children: [
                // Video player area
                Container(
                  color: Colors.black,
                  height: 300,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.play_circle_filled, size: 64, color: Colors.white),
                        const SizedBox(height: 16),
                        Text(
                          isDownloaded ? '▶️ فيديو محمل (متاح بدون إنترنت)' : '▶️ فيديو من الإنترنت',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
                
                // Progress bar
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LinearProgressIndicator(
                        value: _currentPosition / 180000, // Assume 3 min video
                      ),
                      const SizedBox(height: 8),
                      Text('${(_currentPosition ~/ 1000)} ثانية'),
                    ],
                  ),
                ),

                // Download button if not downloaded
                if (!isDownloaded)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: VideoDownloadButton(
                      videoUrl: widget.videoUrl,
                      videoId: widget.lessonId,
                      videoTitle: widget.lessonTitle,
                      onDownloadComplete: () {
                        setState(() {
                          _isOfflineFuture = VideoOfflineManager.isVideoAvailableOffline(widget.lessonId);
                        });
                      },
                    ),
                  ),

                // Lesson description
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text('وصف الدرس', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      SizedBox(height: 8),
                      Text('هذا درس تفاعلي يغطي المفاهيم الأساسية للموضوع...'),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _saveProgress(); // Save progress when leaving
    super.dispose();
  }
}
*/

/**
 * EXAMPLE 2: How to Add Downloaded Videos to Settings Menu
 * ──────────────────────────────────────────────────────────
 */

/*
class SettingsScreenExample extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        ListTile(
          leading: const Icon(Icons.video_library),
          title: const Text('الفيديوهات المحملة'),
          subtitle: const Text('إدارة الفيديوهات المخزنة محليًا'),
          trailing: const Icon(Icons.arrow_forward),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const DownloadedVideosScreen(),
              ),
            );
          },
        ),
        const Divider(),
        // Other settings...
      ],
    );
  }
}
*/

/**
 * EXAMPLE 3: How to Monitor Connectivity in Real Time
 * ──────────────────────────────────────────────────────
 */

/*
class ConnectivityMonitorExample extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOffline = ref.watch(offlineStateProvider);
    
    return StreamBuilder<bool>(
      stream: VideoOfflineManager.connectivityStatus(),
      builder: (context, snapshot) {
        final status = snapshot.data ?? false; // true = online
        
        return Stack(
          children: [
            // Main app content
            YourMainContent(),
            
            // Floating badge showing connection status
            Positioned(
              bottom: 16,
              right: 16,
              child: Chip(
                label: Text(status ? '✓ متصل' : '✗ غير متصل'),
                backgroundColor: status ? Colors.green : Colors.orange,
                labelStyle: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }
}
*/

/**
 * ═══════════════════════════════════════════════════════════════════════════════
 * KEY INTEGRATION POINTS:
 * ═══════════════════════════════════════════════════════════════════════════════
 * 
 * 1. Wrap your app with OfflineIndicator at top level
 * 2. Use offlineStateProvider to detect offline status
 * 3. Add VideoDownloadButton to course/lesson screens
 * 4. Call LocalDatabaseService.saveProgressLocally() when video position changes
 * 5. Navigate to DownloadedVideosScreen from settings
 * 6. Call SyncService.performFullSync() when app resumes
 */
