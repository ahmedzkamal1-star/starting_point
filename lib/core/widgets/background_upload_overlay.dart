import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/upload_provider.dart';
import '../theme/app_theme.dart';

class BackgroundUploadOverlay extends ConsumerWidget {
  const BackgroundUploadOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uploads = ref.watch(uploadProvider);
    if (uploads.isEmpty) return const SizedBox.shrink();

    return Positioned(
      bottom: 100,
      left: 20,
      right: 20,
      child: Material(
        color: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: uploads.map((task) => _buildUploadCard(context, task, ref)).toList(),
        ),
      ),
    );
  }

  Widget _buildUploadCard(BuildContext context, UploadTask task, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B).withValues(alpha: 0.9) : Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: task.isFailed ? Colors.red.withValues(alpha: 0.3) : AppTheme.primaryColor.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                task.isCompleted ? Icons.check_circle_rounded : (task.isFailed ? Icons.error_rounded : Icons.cloud_upload_rounded),
                color: task.isFailed ? Colors.red : (task.isCompleted ? Colors.green : AppTheme.primaryColor),
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  task.title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (task.isFailed || task.isCompleted)
                IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  onPressed: () => ref.read(uploadProvider.notifier).removeTask(task.id),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
            ],
          ),
          if (!task.isCompleted && !task.isFailed) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: task.progress,
              backgroundColor: isDark ? Colors.white10 : Colors.black12,
              valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primaryColor),
              borderRadius: BorderRadius.circular(10),
              minHeight: 6,
            ),
            const SizedBox(height: 4),
            Text(
              '${(task.progress * 100).toInt()}% - جاري الرفع في الخلفية...',
              style: TextStyle(fontSize: 10, color: isDark ? Colors.white54 : Colors.black54),
            ),
          ],
          if (task.isFailed) ...[
            const SizedBox(height: 4),
            Text(
              'فشل الرفع: ${task.error}',
              style: const TextStyle(fontSize: 10, color: Colors.red),
            ),
          ],
        ],
      ),
    );
  }
}
