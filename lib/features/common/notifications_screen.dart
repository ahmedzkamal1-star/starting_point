import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../auth/providers/auth_provider.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

// ── Providers ──

// مزود لجلب معرف المستخدم الحالي
final currentUserIdProvider = Provider<String?>((ref) {
  return ref.watch(userModelProvider).valueOrNull?.uid;
});

// مزود الإشعارات كـ Stream (يتم تصفيته بشكل آمن وتلقائي عبر RLS على خادم Supabase)
final notificationsStreamProvider = StreamProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, uid) {
  if (uid.isEmpty) return const Stream.empty();

  return Supabase.instance.client
      .from('notifications')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .limit(100);
});

// حالة الفئة النشطة
final selectedCategoryProvider = StateProvider.autoDispose<String>((ref) => 'all');

// مزود الإشعارات المفلترة ديناميكياً
final filteredNotificationsProvider = Provider.autoDispose<List<Map<String, dynamic>>>((ref) {
  final category = ref.watch(selectedCategoryProvider);
  final uid = ref.watch(currentUserIdProvider) ?? '';
  final asyncNotifs = ref.watch(notificationsStreamProvider(uid));

  return asyncNotifs.when(
    data: (list) {
      // فلترة برمجية للتأكد من ملكية البيانات للمستخدم أو كونها عامة
      final userList = list.where((n) => n['user_id'] == uid || n['user_id'] == null).toList();
      switch (category) {
        case 'important':
          return userList.where((n) => n['type'] == 'announcement' || n['type'] == 'security' || n['type'] == 'alert').toList();
        case 'lessons':
          return userList.where((n) => n['type'] == 'lesson' || n['type'] == 'education' || n['type'] == 'exam').toList();
        case 'rewards':
          return userList.where((n) => n['type'] == 'payment' || n['type'] == 'points' || n['type'] == 'financial' || n['type'] == 'recharge').toList();
        default:
          return userList;
      }
    },
    loading: () => [],
    error: (_, __) => [],
  );
});

// ── UI ──

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUserIdProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (uid == null) {
      return Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: AppTheme.primaryColor),
              const SizedBox(height: 16),
              Text(
                'جارٍ التحقق من بيانات حسابك... 🔒',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white70 : Colors.black54,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        body: Stack(
          children: [
            // Atmospheric Background Elements
            Positioned(
              top: -100,
              left: -100,
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 80, sigmaY: 80),
                child: Container(
                  width: 300,
                  height: 300,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.primaryColor.withValues(alpha: isDark ? 0.05 : 0.03),
                  ),
                ),
              ),
            ),
            
            CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                _buildModernAppBar(context, ref, uid, isDark),
                _buildCategoryFilter(ref, isDark),
                _buildNotificationsList(context, ref, uid, isDark),
                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernAppBar(BuildContext context, WidgetRef ref, String uid, bool isDark) {
    return SliverAppBar(
      expandedHeight: 140,
      pinned: true,
      stretch: true,
      backgroundColor: isDark ? AppTheme.backgroundDark.withValues(alpha: 0.8) : Colors.white.withValues(alpha: 0.8),
      elevation: 0,
      flexibleSpace: FlexibleSpaceBar(
        centerTitle: true,
        title: Text(
          'مركز التنبيهات الذكي 🔔',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 16,
            color: isDark ? Colors.white : const Color(0xFF1E293B),
            letterSpacing: -0.5,
          ),
        ),
        background: ClipRRect(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(color: Colors.transparent),
          ),
        ),
      ),
      actions: [
        _buildCircleAction(
          icon: Icons.done_all_rounded,
          onTap: () => _markAllAsRead(context, ref, uid),
          isDark: isDark,
          tooltip: 'قراءة الكل',
        ),
        _buildCircleAction(
          icon: Icons.delete_sweep_rounded,
          onTap: () => _deleteAllNotifications(context, ref, uid),
          isDark: isDark,
          color: Colors.redAccent,
          tooltip: 'مسح الكل',
        ),
        const SizedBox(width: 16),
      ],
    );
  }

  Widget _buildCircleAction({
    required IconData icon,
    required VoidCallback onTap,
    required bool isDark,
    Color? color,
    required String tooltip,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: IconButton(
        icon: Icon(icon, color: color ?? (isDark ? Colors.white70 : Colors.black87), size: 20),
        onPressed: onTap,
        tooltip: tooltip,
        style: IconButton.styleFrom(
          backgroundColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Widget _buildCategoryFilter(WidgetRef ref, bool isDark) {
    final selected = ref.watch(selectedCategoryProvider);
    final categories = [
      {'id': 'all', 'label': 'الكل', 'icon': Icons.grid_view_rounded},
      {'id': 'important', 'label': 'هام 🚨', 'icon': Icons.priority_high_rounded},
      {'id': 'lessons', 'label': 'دروس 📚', 'icon': Icons.play_lesson_rounded},
      {'id': 'rewards', 'label': 'مكافآت ✨', 'icon': Icons.stars_rounded},
    ];

    return SliverToBoxAdapter(
      child: Container(
        height: 60,
        margin: const EdgeInsets.symmetric(vertical: 10),
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: categories.length,
          itemBuilder: (context, index) {
            final cat = categories[index];
            final isSelected = selected == cat['id'];
            return Padding(
              padding: const EdgeInsets.only(left: 12),
              child: ChoiceChip(
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(cat['icon'] as IconData, size: 16, color: isSelected ? Colors.white : (isDark ? Colors.white38 : Colors.grey)),
                    const SizedBox(width: 8),
                    Text(cat['label'] as String),
                  ],
                ),
                selected: isSelected,
                onSelected: (val) => ref.read(selectedCategoryProvider.notifier).state = cat['id'] as String,
                selectedColor: AppTheme.primaryColor,
                backgroundColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                  fontWeight: isSelected ? FontWeight.w900 : FontWeight.bold,
                  fontSize: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16), 
                  side: BorderSide(
                    color: isSelected 
                        ? Colors.transparent 
                        : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                  ),
                ),
                elevation: isSelected ? 8 : 0,
                shadowColor: AppTheme.primaryColor.withValues(alpha: 0.4),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildNotificationsList(BuildContext context, WidgetRef ref, String uid, bool isDark) {
    final asyncNotifs = ref.watch(notificationsStreamProvider(uid));

    return asyncNotifs.when(
      loading: () => const SliverFillRemaining(
        child: Center(child: CircularProgressIndicator(color: AppTheme.primaryColor)),
      ),
      error: (err, stack) => const SliverFillRemaining(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Text(
              'حدث خطأ غير متوقع أثناء تحميل الإشعارات ⚠️\nيرجى التحقق من اتصالك بالإنترنت.',
              style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
      data: (rawList) {
        final list = ref.watch(filteredNotificationsProvider);
        if (list.isEmpty) {
          return SliverFillRemaining(child: _buildEmptyState(isDark));
        }

        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final data = list[index];
                final String nid = data['id'].toString();
                
                return Dismissible(
                  key: Key(nid),
                  direction: DismissDirection.startToEnd,
                  onDismissed: (_) => _deleteNotification(ref, nid, uid),
                  background: Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.redAccent.withValues(alpha: 0.3), Colors.transparent],
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 24),
                    child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 28),
                  ),
                  child: _buildNotificationItem(context, ref, nid, data, isDark, uid)
                      .animate()
                      .fadeIn(delay: (index * 50).ms)
                      .slideX(begin: 0.1, curve: Curves.easeOutCubic),
                );
              },
              childCount: list.length,
            ),
          ),
        );
      },
    );
  }

  Widget _buildNotificationItem(
    BuildContext context, 
    WidgetRef ref, 
    String nid, 
    Map<String, dynamic> data, 
    bool isDark, 
    String uid,
  ) {
    final bool isRead = data['is_read'] ?? false;
    final String type = data['type'] ?? 'default';
    final IconData icon = _getIconForType(type);
    final Color typeColor = _getColorForType(type);
    final String title = data['title'] ?? 'تنبيه ذكي';
    final String description = data['description'] ?? data['desc'] ?? data['message'] ?? data['body'] ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isRead 
            ? (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03))
            : typeColor.withValues(alpha: 0.3),
          width: isRead ? 1 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: isRead ? Colors.transparent : typeColor.withValues(alpha: 0.05),
            blurRadius: 15,
            spreadRadius: 2,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.03),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              if (!isRead && data['user_id'] != null) {
                _markAsRead(ref, nid, uid);
              }
              _handleNotificationClick(context, data);
            },
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Icon Container with dynamic glow
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [typeColor.withValues(alpha: 0.2), typeColor.withValues(alpha: 0.05)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                      boxShadow: isRead ? [] : [
                        BoxShadow(color: typeColor.withValues(alpha: 0.2), blurRadius: 10, spreadRadius: 2)
                      ],
                    ),
                    child: Icon(icon, color: typeColor, size: 24),
                  ).animate(onPlay: (c) => isRead ? c.stop() : c.repeat(reverse: true))
                   .scale(begin: const Offset(1, 1), end: const Offset(1.1, 1.1), duration: 1.seconds),
                  
                  const SizedBox(width: 16),
                  
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                style: TextStyle(
                                  fontWeight: isRead ? FontWeight.bold : FontWeight.w900,
                                  fontSize: 16,
                                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                            if (!isRead)
                              Container(
                                width: 8, height: 8,
                                decoration: BoxDecoration(color: typeColor, shape: BoxShape.circle),
                              ).animate(onPlay: (c) => c.repeat()).scale(duration: 1.seconds, begin: const Offset(1, 1), end: const Offset(1.5, 1.5)).fadeOut(),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          description,
                          style: TextStyle(
                            color: isDark ? Colors.white60 : Colors.grey.shade600,
                            fontSize: 13,
                            height: 1.5,
                            fontWeight: isRead ? FontWeight.normal : FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Icon(Icons.schedule_rounded, size: 12, color: Colors.grey),
                            const SizedBox(width: 4),
                            Text(
                              _formatRelativeDate(data['created_at']),
                              style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold),
                            ),
                            const Spacer(),
                            Text(
                              isRead ? 'تمت القراءة' : 'جديد ✨',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: isRead ? Colors.grey : typeColor,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Animate(
            effects: const [ScaleEffect(duration: Duration(seconds: 1), curve: Curves.elasticOut)],
            child: Container(
              padding: const EdgeInsets.all(40),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.05),
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.1), width: 2),
              ),
              child: Icon(Icons.notifications_off_rounded, size: 80, color: AppTheme.primaryColor.withValues(alpha: 0.2)),
            ),
          ),
          const SizedBox(height: 30),
          const Text('هدوء تام... 🕊️', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          Text(
            'لا توجد تنبيهات في هذا التصنيف حالياً.\nابحث في الأقسام الأخرى أو انتظر الجديد!',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade500, height: 1.6, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 800.ms).slideY(begin: 0.05);
  }

  void _handleNotificationClick(BuildContext context, Map<String, dynamic> data) {
    // منطق مخصص للتنقل عند النقر على إشعار معين
  }

  IconData _getIconForType(String type) {
    switch (type) {
      case 'lesson':
      case 'education': return Icons.play_circle_filled_rounded;
      case 'exam': return Icons.psychology_rounded;
      case 'payment':
      case 'recharge':
      case 'financial':
      case 'points': return Icons.stars_rounded;
      case 'announcement': return Icons.campaign_rounded;
      case 'alert':
      case 'security': return Icons.verified_user_rounded;
      default: return Icons.notifications_active_rounded;
    }
  }

  Color _getColorForType(String type) {
    switch (type) {
      case 'lesson':
      case 'education': return Colors.indigoAccent;
      case 'exam': return Colors.orangeAccent;
      case 'payment':
      case 'recharge':
      case 'financial':
      case 'points': return Colors.tealAccent;
      case 'announcement': return Colors.deepPurpleAccent;
      case 'alert':
      case 'security': return Colors.pinkAccent;
      default: return AppTheme.primaryColor;
    }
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

  // ========== عمليات القراءة/الحذف الآمنة التحقق (على الخادم وبمعرفة الـ UID) ==========
  
  Future<void> _markAsRead(WidgetRef ref, String nid, String uid) async {
    try {
      await Supabase.instance.client
          .from('notifications')
          .update({'is_read': true})
          .eq('id', nid)
          .eq('user_id', uid); // التحقق من هوية المالك
    } catch (e) {
      debugPrint('Error marking as read: $e');
    }
  }

  Future<void> _deleteNotification(WidgetRef ref, String nid, String uid) async {
    try {
      await Supabase.instance.client
          .from('notifications')
          .delete()
          .eq('id', nid)
          .eq('user_id', uid); // حماية التحقق من الهوية لمنع الثغرات
      ref.invalidate(notificationsStreamProvider(uid)); // تحديث القائمة فورياً
    } catch (e) {
      debugPrint('Error deleting notification: $e');
    }
  }

  Future<void> _markAllAsRead(BuildContext context, WidgetRef ref, String uid) async {
    try {
      await Supabase.instance.client
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', uid)
          .eq('is_read', false);
      ref.invalidate(notificationsStreamProvider(uid));
      if (context.mounted) showSuccessSnackBar(context, 'تم تحديث كافة التنبيهات بنجاح! ✅');
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, 'فشل تحديث الإشعارات');
    }
  }

  Future<void> _deleteAllNotifications(BuildContext context, WidgetRef ref, String uid) async {
    try {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('تطهير التنبيهات 🗑️', style: TextStyle(fontWeight: FontWeight.w900)),
          content: const Text('هل أنت متأكد من مسح السجل بالكامل؟ لا يمكن التراجع عن هذه الخطوة.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء', style: TextStyle(color: Colors.grey))),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true), 
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent, 
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('مسح الكل', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );

      if (confirm == true) {
        await Supabase.instance.client
            .from('notifications')
            .delete()
            .eq('user_id', uid);
        ref.invalidate(notificationsStreamProvider(uid));
        if (context.mounted) showSuccessSnackBar(context, 'تم تطهير السجل بنجاح ✨');
      }
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, 'حدث خطأ أثناء المسح');
    }
  }
}
