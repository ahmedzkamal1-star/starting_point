import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';

class FileDropZone extends StatefulWidget {
  final Widget child;
  final Function(List<String> paths) onFilesDropped;

  const FileDropZone({
    super.key,
    required this.child,
    required this.onFilesDropped,
  });

  @override
  State<FileDropZone> createState() => _FileDropZoneState();
}

class _FileDropZoneState extends State<FileDropZone> {
  bool _isDragging = false;

  @override
  Widget build(BuildContext context) {
    return DropTarget(
      onDragDone: (details) {
        final paths = details.files.map((f) => f.path).toList();
        widget.onFilesDropped(paths);
      },
      onDragEntered: (details) => setState(() => _isDragging = true),
      onDragExited: (details) => setState(() => _isDragging = false),
      child: Stack(
        children: [
          widget.child,
          if (_isDragging)
            Container(
              color: Colors.blue.withValues(alpha: 0.3),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.file_upload, size: 64, color: Colors.white),
                    SizedBox(height: 16),
                    Text(
                      'أفلت الملفات هنا للرفع',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
