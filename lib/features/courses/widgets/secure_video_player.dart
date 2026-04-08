import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'dart:io';
import '../../../core/services/offline_service.dart';
import 'dynamic_watermark.dart';
import '../../../core/theme/app_theme.dart';
import '../services/mux_service.dart';

class SecureVideoPlayer extends StatefulWidget {
  final String videoId; // معرف الفيديو للتحميل
  final String playbackId;
  final String studentName;

  const SecureVideoPlayer({
    super.key,
    required this.videoId,
    required this.playbackId,
    required this.studentName,
  });

  @override
  State<SecureVideoPlayer> createState() => _SecureVideoPlayerState();
}

class _SecureVideoPlayerState extends State<SecureVideoPlayer> {
  late VideoPlayerController _videoController;
  ChewieController? _chewieController;
  bool _isLoading = true;
  bool _hasError = false;
  double _downloadProgress = 0;
  bool _isDownloading = false;
  bool _isOffline = false;

  @override
  void initState() {
    super.initState();
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    // التحقق أولاً من وجود الفيديو أوفلاين
    final localPath = await OfflineService.getLocalVideoPath(widget.videoId);
    
    if (localPath != null) {
      _videoController = VideoPlayerController.file(File(localPath));
      _isOffline = true;
    } else {
      final streamUrl = MuxService.getStreamUrl(widget.playbackId);
      _videoController = VideoPlayerController.networkUrl(Uri.parse(streamUrl));
      _isOffline = false;
    }

    try {
      await _videoController.initialize();
      _chewieController = ChewieController(
        videoPlayerController: _videoController,
        autoPlay: false,
        looping: false,
        allowMuting: true,
        allowPlaybackSpeedChanging: true,
        playbackSpeeds: const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0],
        materialProgressColors: ChewieProgressColors(
          playedColor: AppTheme.primaryColor,
          handleColor: AppTheme.primaryColor,
          backgroundColor: Colors.grey.shade800,
          bufferedColor: AppTheme.primaryColor.withOpacity(0.3),
        ),
        placeholder: Container(
          color: Colors.black,
          child: Center(
            child: Image.network(
              MuxService.getThumbnailUrl(widget.playbackId),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(Icons.play_circle_fill, size: 60, color: AppTheme.primaryColor),
            ),
          ),
        ),
        errorBuilder: (context, errorMsg) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, color: Colors.redAccent, size: 40),
                const SizedBox(height: 8),
                const Text('حدث خطأ في تشغيل الفيديو', style: TextStyle(color: Colors.white)),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _isLoading = true;
                      _hasError = false;
                    });
                    _initializePlayer();
                  },
                  child: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          );
        },
      );

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    }
  }

  Future<void> _startDownload() async {
    setState(() => _isDownloading = true);
    final url = MuxService.getStreamUrl(widget.playbackId); // في الحقيقي نحتاج رابط مباشر للتحميل
    
    final path = await OfflineService.downloadVideo(url, widget.videoId, (progress) {
      setState(() => _downloadProgress = progress);
    });

    if (path != null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحميل الفيديو بنجاح! 🎉')));
      _initializePlayer(); // إعادة التشغيل من الملف المحلي
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('فشل تحميل الفيديو')));
    }
    setState(() => _isDownloading = false);
  }

  @override
  void dispose() {
    _chewieController?.dispose();
    _videoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (_isLoading)
          Container(
            height: 250,
            color: Colors.black,
            child: const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: AppTheme.primaryColor),
                  SizedBox(height: 12),
                  Text('جاري تحميل الفيديو...', style: TextStyle(color: Colors.white70)),
                ],
              ),
            ),
          )
        else if (_hasError || _chewieController == null)
          Container(
            height: 250,
            color: Colors.black,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.wifi_off, color: Colors.redAccent, size: 50),
                  const SizedBox(height: 12),
                  const Text('تأكد من اتصالك بالإنترنت', style: TextStyle(color: Colors.white)),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () {
                      setState(() {
                        _isLoading = true;
                        _hasError = false;
                      });
                      _initializePlayer();
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            ),
          )
        else
          DynamicWatermark(
            studentName: widget.studentName,
            child: SizedBox(
              height: 250,
              child: Chewie(controller: _chewieController!),
            ),
          ),
        
        // زر التحميل
        if (!_isOffline)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                if (_isDownloading)
                  Expanded(
                    child: Column(
                      children: [
                        LinearProgressIndicator(value: _downloadProgress, color: AppTheme.primaryColor, backgroundColor: Colors.grey.shade200),
                        Text('جاري التحميل... ${(_downloadProgress * 100).toInt()}%'),
                      ],
                    ),
                  )
                else
                  TextButton.icon(
                    onPressed: _startDownload,
                    icon: const Icon(Icons.download_for_offline, color: AppTheme.primaryColor),
                    label: const Text('مشاهدة بدون إنترنت (تحميل)', style: TextStyle(color: AppTheme.primaryColor)),
                  ),
              ],
            ),
          )
        else
          const Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.offline_pin, color: Colors.green, size: 16),
                SizedBox(width: 8),
                Text('هذا الفيديو متاح الآن للمشاهدة أوفلاين', style: TextStyle(color: Colors.green, fontSize: 12)),
              ],
            ),
          ),
      ],
    );
  }
}
