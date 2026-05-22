import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class UploadTask {
  final String id;
  final String title;
  final double progress;
  final bool isCompleted;
  final bool isFailed;
  final String? error;

  UploadTask({
    required this.id,
    required this.title,
    this.progress = 0.0,
    this.isCompleted = false,
    this.isFailed = false,
    this.error,
  });

  UploadTask copyWith({
    double? progress,
    bool? isCompleted,
    bool? isFailed,
    String? error,
  }) {
    return UploadTask(
      id: id,
      title: title,
      progress: progress ?? this.progress,
      isCompleted: isCompleted ?? this.isCompleted,
      isFailed: isFailed ?? this.isFailed,
      error: error ?? this.error,
    );
  }
}

class UploadNotifier extends StateNotifier<List<UploadTask>> {
  UploadNotifier() : super([]);

  void addTask(UploadTask task) {
    state = [...state, task];
  }

  void updateProgress(String id, double progress) {
    state = [
      for (final task in state)
        if (task.id == id) task.copyWith(progress: progress) else task
    ];
  }

  void completeTask(String id) {
    state = [
      for (final task in state)
        if (task.id == id) task.copyWith(isCompleted: true, progress: 1.0) else task
    ];
    // Remove completed tasks after some delay or keep them for a notification center
    Future.delayed(const Duration(seconds: 5), () {
      removeTask(id);
    });
  }

  void failTask(String id, String error) {
    state = [
      for (final task in state)
        if (task.id == id) task.copyWith(isFailed: true, error: error) else task
    ];
  }

  void removeTask(String id) {
    state = state.where((task) => task.id != id).toList();
  }
}

final uploadProvider = StateNotifierProvider<UploadNotifier, List<UploadTask>>((ref) {
  return UploadNotifier();
});
