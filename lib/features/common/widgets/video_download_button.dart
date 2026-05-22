import 'package:flutter/material.dart';
import 'package:one_pixel/core/services/video_offline_manager.dart';
import 'package:one_pixel/core/theme/app_theme.dart';

class VideoDownloadButton extends StatefulWidget {
  final String videoUrl;
  final String videoId;
  final String videoTitle;
  final VoidCallback? onDownloadStart;
  final VoidCallback? onDownloadComplete;
  final Function(String)? onError;

  const VideoDownloadButton({
    super.key,
    required this.videoUrl,
    required this.videoId,
    required this.videoTitle,
    this.onDownloadStart,
    this.onDownloadComplete,
    this.onError,
  });

  @override
  State<VideoDownloadButton> createState() => _VideoDownloadButtonState();
}

class _VideoDownloadButtonState extends State<VideoDownloadButton> {
  bool _isDownloading = false;
  double _downloadProgress = 0;
  bool _isDownloaded = false;

  @override
  void initState() {
    super.initState();
    _checkIfDownloaded();
  }

  Future<void> _checkIfDownloaded() async {
    final isAvailable = await VideoOfflineManager.isVideoAvailableOffline(widget.videoId);
    setState(() => _isDownloaded = isAvailable);
  }

  Future<void> _startDownload() async {
    setState(() => _isDownloading = true);
    widget.onDownloadStart?.call();

    try {
      final success = await VideoOfflineManager.downloadVideoForOffline(
        widget.videoUrl,
        widget.videoId,
        widget.videoTitle,
        (progress) {
          if (mounted) {
            setState(() => _downloadProgress = progress);
          }
        },
      );

      if (success) {
        setState(() => _isDownloaded = true);
        widget.onDownloadComplete?.call();
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('✓ تم تحميل الفيديو بنجاح'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        widget.onError?.call('فشل تحميل الفيديو');
      }
    } catch (e) {
      widget.onError?.call('خطأ: $e');
    } finally {
      if (mounted) {
        setState(() => _isDownloading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isDownloading) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: _downloadProgress,
            backgroundColor: Colors.grey.shade300,
            valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primaryColor),
          ),
          const SizedBox(height: 8),
          Text(
            '${(_downloadProgress * 100).toStringAsFixed(0)}%',
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      );
    }

    if (_isDownloaded) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.green.shade100,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.green),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 20),
            const SizedBox(width: 8),
            const Text(
              'محمل ✓',
              style: TextStyle(
                color: Colors.green,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    return ElevatedButton.icon(
      onPressed: _startDownload,
      icon: const Icon(Icons.download),
      label: const Text('تحميل الفيديو'),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }
}
