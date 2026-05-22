import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'dart:ui' as ui;

import 'package:one_pixel/core/theme/app_design_system.dart';
import 'package:one_pixel/core/widgets/app_design_components.dart';
import 'package:one_pixel/core/services/cache_service.dart';
import 'package:one_pixel/features/auth/providers/auth_provider.dart';

// ── Providers ──

final smartUserIdProvider = Provider<String?>((ref) {
  return ref.watch(userModelProvider).valueOrNull?.uid;
});

final smartNotificationsStreamProvider = StreamProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, uid) {
  if (uid.isEmpty) return const Stream.empty();

  return Supabase.instance.client
      .from('notifications')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .limit(100);
});

final smartSelectedCategoryProvider = StateProvider.autoDispose<String>((ref) => 'all');

final smartFilteredNotificationsProvider = Provider.autoDispose<List<Map<String, dynamic>>>((ref) {
  final category = ref.watch(smartSelectedCategoryProvider);
  final uid = ref.watch(smartUserIdProvider) ?? '';
  final asyncNotifs = ref.watch(smartNotificationsStreamProvider(uid));

  return asyncNotifs.when(
    data: (list) {
      final userList = list.where((n) => n['user_id'] == uid || n['user_id'] == null).toList();
      
      // Save to cache for offline/immediate display
      const cacheKey = 'user_notifications_cache';
      AppCacheService.saveData(cacheKey, userList);

      switch (category) {
        case 'important':
          return userList.where((n) => n['type'] == 'announcement' || n['type'] == 'security' || n['type'] == 'alert').toList();
        case 'lessons':
          return userList.where((n) => n['type'] == 'lesson' || n['type'] == 'education' || n['type'] == 'exam').toList();
        case 'rewards':
          return userList.where((n) => n['type'] == 'payment' || n['type'] == 'points' || n['type'] == 'financial').toList();
        default:
          return userList;
      }
    },
    loading: () {
      const cacheKey = 'user_notifications_cache';
      final cachedList = List<Map<String, dynamic>>.from(AppCacheService.getData(cacheKey) ?? []);
      return cachedList;
    },
    error: (_, __) {
      const cacheKey = 'user_notifications_cache';
      final cachedList = List<Map<String, dynamic>>.from(AppCacheService.getData(cacheKey) ?? []);
      return cachedList;
    },
  );
});

// ── UI ──

class SmartNotificationScreen extends ConsumerWidget {
  const SmartNotificationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(smartUserIdProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (uid == null) {
      return Scaffold(
        backgroundColor: context.bgColor,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: AppColors.primary),
              const SizedBox(height: 16),
              Text(
                'جارٍ التحقق من بيانات حسابك... 🔒',
                style: context.bodyMedium.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      );
    }

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: context.bgColor,
        appBar: AppBar(
          backgroundColor: context.bgColor.withValues(alpha: 0.95),
          elevation: 0,
          centerTitle: true,
          title: Text('مركز التنبيهات 🔔', style: context.titleLarge),
          leading: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: AppSurfaceCard(
              padding: EdgeInsets.zero,
              onTap: () => Navigator.pop(context),
              child: const Icon(Icons.arrow_back_rounded, size: 20),
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: AppSurfaceCard(
                padding: EdgeInsets.zero,
                onTap: () => _markAllAsRead(ref, uid),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.done_all_rounded, size: 20, color: AppColors.primary),
                ),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            _buildCategoryFilter(ref, isDark),
            Expanded(
              child: _buildNotificationsList(context, ref, uid, isDark),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryFilter(WidgetRef ref, bool isDark) {
    final selected = ref.watch(smartSelectedCategoryProvider);
    final categories = [
      {'id': 'all', 'label': 'الكل', 'icon': Icons.grid_view_rounded},
      {'id': 'important', 'label': 'هام 🚨', 'icon': Icons.priority_high_rounded},
      {'id': 'lessons', 'label': 'دروس 📚', 'icon': Icons.play_lesson_rounded},
      {'id': 'rewards', 'label': 'مكافآت ✨', 'icon': Icons.stars_rounded},
    ];

    return Container(
      height: 50,
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final cat = categories[index];
          final isSelected = selected == cat['id'];
          return Padding(
            padding: const EdgeInsets.only(left: 8),
            child: ChoiceChip(
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(cat['icon'] as IconData, size: 14, color: isSelected ? Colors.white : (isDark ? Colors.white38 : Colors.grey)),
                  const SizedBox(width: 6),
                  Text(cat['label'] as String, style: const TextStyle(fontSize: 12)),
                ],
              ),
              selected: isSelected,
              onSelected: (val) => ref.read(smartSelectedCategoryProvider.notifier).state = cat['id'] as String,
              selectedColor: AppColors.primary,
              backgroundColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
              labelStyle: TextStyle(
                color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                fontWeight: isSelected ? FontWeight.w900 : FontWeight.bold,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: isSelected 
                      ? Colors.transparent 
                      : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                ),
              ),
              elevation: isSelected ? 4 : 0,
            ),
          );
        },
      ),
    );
  }

  Widget _buildNotificationsList(BuildContext context, WidgetRef ref, String uid, bool isDark) {
    final asyncNotifs = ref.watch(smartNotificationsStreamProvider(uid));

    return asyncNotifs.when(
      loading: () {
        // Fallback to cache immediately to avoid empty loading screen
        final list = ref.watch(smartFilteredNotificationsProvider);
        if (list.isNotEmpty) {
          return _buildListContent(ref, list, uid, isDark);
        }
        return ListView.builder(
          padding: const EdgeInsets.all(AppSpacing.lg),
          itemCount: 5,
          itemBuilder: (_, __) => AppAnimations.skeletonCard(height: 80),
        );
      },
      error: (err, stack) {
        final list = ref.watch(smartFilteredNotificationsProvider);
        if (list.isNotEmpty) {
          return _buildListContent(ref, list, uid, isDark);
        }
        return _buildEmptyState(context);
      },
      data: (rawList) {
        final list = ref.watch(smartFilteredNotificationsProvider);
        if (list.isEmpty) {
          return _buildEmptyState(context);
        }
        return _buildListContent(ref, list, uid, isDark);
      },
    );
  }

  Widget _buildListContent(WidgetRef ref, List<Map<String, dynamic>> list, String uid, bool isDark) {
    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final note = list[index];
        final String nid = note['id'].toString();
        
        return Dismissible(
          key: Key(nid),
          direction: DismissDirection.startToEnd,
          onDismissed: (_) => _deleteNotification(ref, nid, uid),
          background: Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.md),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.redAccent.withValues(alpha: 0.3), Colors.transparent],
              ),
              borderRadius: AppRadius.borderRadiusMd,
            ),
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 28),
          ),
          child: _buildNotificationCard(ref, context, note, index, isDark, uid),
        );
      },
    );
  }

  Widget _buildNotificationCard(
    WidgetRef ref,
    BuildContext context, 
    Map<String, dynamic> note, 
    int index,
    bool isDark,
    String uid,
  ) {
    final String nid = note['id'].toString();
    final isRead = note['is_read'] ?? false;
    final type = note['type'] ?? 'system';
    
    IconData iconData;
    Color iconColor;
    
    switch(type) {
      case 'lesson':
      case 'education':
      case 'exam':
        iconData = Icons.school_rounded;
        iconColor = Colors.blueAccent;
        break;
      case 'announcement':
      case 'security':
      case 'alert':
        iconData = Icons.gpp_maybe_rounded;
        iconColor = Colors.redAccent;
        break;
      case 'payment':
      case 'points':
      case 'financial':
        iconData = Icons.account_balance_wallet_rounded;
        iconColor = Colors.green;
        break;
      default:
        iconData = Icons.notifications_active_rounded;
        iconColor = AppColors.primary;
    }

    final String title = note['title'] ?? 'تنبيه جديد';
    final String description = note['message'] ?? note['content'] ?? note['description'] ?? note['desc'] ?? note['body'] ?? '';

    return AppSurfaceCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      onTap: () {
        if (!isRead && note['user_id'] != null) {
          _markAsRead(ref, nid, uid);
        }
      },
      border: isRead ? null : Border.all(color: iconColor.withValues(alpha: 0.3), width: 1.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: AppRadius.borderRadiusSm,
            ),
            child: Icon(iconData, color: iconColor, size: 20),
          ).animate(onPlay: (c) => isRead ? c.stop() : c.repeat(reverse: true))
           .scale(begin: const Offset(1, 1), end: const Offset(1.1, 1.1), duration: 1.seconds),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title, 
                        style: context.bodyMedium.copyWith(
                          fontWeight: isRead ? FontWeight.bold : FontWeight.w900,
                          fontSize: 14,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (!isRead)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: iconColor, borderRadius: BorderRadius.circular(10)),
                        child: const Text('جديد', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  description, 
                  style: context.caption.copyWith(
                    fontWeight: isRead ? FontWeight.normal : FontWeight.w500,
                    color: isDark ? Colors.white60 : Colors.grey.shade700,
                  ), 
                  maxLines: 3, 
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded, size: 10, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(
                      _formatRelativeDate(note['created_at']), 
                      style: context.labelSmall.copyWith(fontSize: 9, color: Colors.grey),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: (index * 50).ms).slideX(begin: 0.1, end: 0);
  }

  String _formatRelativeDate(dynamic createdAt) {
    if (createdAt == null) return 'الآن';
    try {
      DateTime dt;
      if (createdAt is DateTime) {
        dt = createdAt.toLocal();
      } else if (createdAt is String) {
        dt = DateTime.parse(createdAt).toLocal();
      } else {
        return 'الآن';
      }
      
      final difference = DateTime.now().difference(dt);
      if (difference.inSeconds < 60) {
        return 'منذ قليل';
      } else if (difference.inMinutes < 60) {
        final minutes = difference.inMinutes;
        if (minutes == 1) return 'منذ دقيقة';
        if (minutes == 2) return 'منذ دقيقتين';
        if (minutes <= 10) return 'منذ $minutes دقائق';
        return 'منذ $minutes دقيقة';
      } else if (difference.inHours < 24) {
        final hours = difference.inHours;
        if (hours == 1) return 'منذ ساعة';
        if (hours == 2) return 'منذ ساعتين';
        if (hours <= 10) return 'منذ $hours ساعات';
        return 'منذ $hours ساعة';
      } else if (difference.inDays < 30) {
        final days = difference.inDays;
        if (days == 1) return 'أمس';
        if (days == 2) return 'منذ يومين';
        if (days <= 10) return 'منذ $days أيام';
        return 'منذ $days يوماً';
      } else {
        final months = (difference.inDays / 30).floor();
        if (months == 1) return 'منذ شهر';
        if (months == 2) return 'منذ شهرين';
        if (months <= 10) return 'منذ $months أشهر';
        return 'منذ $months شهراً';
      }
    } catch (_) {
      return 'الآن';
    }
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.notifications_off_rounded, size: 64, color: context.textSecondary.withValues(alpha: 0.1)),
          const SizedBox(height: AppSpacing.lg),
          Text('لا توجد تنبيهات حالياً', style: context.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Text('سوف تظهر التنبيهات هنا فور وصولها.', style: context.caption),
        ],
      ),
    ).animate().fadeIn();
  }

  // ========== Safe Server Operations verifying uid ==========

  Future<void> _markAsRead(WidgetRef ref, String nid, String uid) async {
    try {
      await Supabase.instance.client
          .from('notifications')
          .update({'is_read': true})
          .eq('id', nid)
          .eq('user_id', uid);
    } catch (e) {
      debugPrint('Error marking as read: $e');
    }
  }

  Future<void> _markAllAsRead(WidgetRef ref, String uid) async {
    try {
      await Supabase.instance.client
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', uid)
          .eq('is_read', false);
      ref.invalidate(smartNotificationsStreamProvider(uid));
    } catch (e) {
      debugPrint('Error marking all as read: $e');
    }
  }

  Future<void> _deleteNotification(WidgetRef ref, String nid, String uid) async {
    try {
      await Supabase.instance.client
          .from('notifications')
          .delete()
          .eq('id', nid)
          .eq('user_id', uid);
      ref.invalidate(smartNotificationsStreamProvider(uid));
    } catch (e) {
      debugPrint('Error deleting notification: $e');
    }
  }
}
