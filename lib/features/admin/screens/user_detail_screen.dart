import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/services/financial_service.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import '../../chat/community_chat_tab.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import 'package:one_pixel/features/auth/providers/auth_provider.dart';
import 'package:one_pixel/features/auth/models/user_model.dart' as app;
import 'package:one_pixel/core/models/user_role.dart';

// ── PROVIDERS ──

// Managed User ID Provider
final managedUserIdProvider = StateProvider.autoDispose<String>((ref) => '');

// Live Managed User Profile Stream
final managedUserProvider = StreamProvider.autoDispose.family<Map<String, dynamic>?, String>((ref, uid) {
  if (uid.isEmpty) return const Stream.empty();
  return Supabase.instance.client
      .from('profiles')
      .stream(primaryKey: ['id'])
      .eq('id', uid)
      .map((list) => list.isNotEmpty ? list.first : null);
});

// Admin validation provider (Verifies if CURRENT user is an admin)
final isCurrentUserAdminProvider = Provider<bool>((ref) {
  final currentUser = ref.watch(userModelProvider).valueOrNull;
  return currentUser?.role == UserRole.admin;
});

// Stats model to hold aggregations safely
class ManagedUserStats {
  final int violationsCount;
  final int teacherCoursesCount;
  final double teacherEarnings;
  ManagedUserStats({
    required this.violationsCount,
    required this.teacherCoursesCount,
    required this.teacherEarnings,
  });
}

// Managed User Stats Future Provider
final managedUserStatsProvider = FutureProvider.autoDispose.family<ManagedUserStats, String>((ref, uid) async {
  final sb = Supabase.instance.client;
  
  // Fetch user role first
  final profileRes = await sb.from('profiles').select('role').eq('id', uid).single();
  final role = profileRes['role'] ?? 'student';
  final isTeacher = role == 'teacher';

  final results = await Future.wait([
    sb.from('violations').select('id').eq('user_id', uid).then((r) => r as List, onError: (_) => []),
    isTeacher 
        ? sb.from('courses').select('id').eq('teacher_id', uid).then((r) => r as List, onError: (_) => [])
        : Future.value([]),
    isTeacher 
        ? sb.from('transactions').select('amount').eq('teacher_id', uid).eq('status', 'completed').then((r) => r as List, onError: (_) => [])
        : Future.value([]),
  ]);

  final double earnings = (results[2]).fold(0.0, (sum, item) {
    final amt = double.tryParse(item['amount']?.toString() ?? '0') ?? 0.0;
    return sum + amt;
  });

  return ManagedUserStats(
    violationsCount: results[0].length,
    teacherCoursesCount: results[1].length,
    teacherEarnings: earnings,
  );
});

// Live Student Enrollments Future
final studentEnrollmentsProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, List<String>>((ref, enrolledIds) async {
  if (enrolledIds.isEmpty) return [];
  try {
    final res = await Supabase.instance.client
        .from('courses')
        .select()
        .inFilter('id', enrolledIds);
    return List<Map<String, dynamic>>.from(res);
  } catch (_) {
    return [];
  }
});

// Live Teacher Courses Stream
final teacherCoursesProvider = StreamProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, teacherId) {
  return Supabase.instance.client
      .from('courses')
      .stream(primaryKey: ['id'])
      .eq('teacher_id', teacherId);
});

// Live Student Quiz Results Stream
final studentQuizResultsProvider = StreamProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, studentId) {
  return Supabase.instance.client
      .from('quiz_results')
      .stream(primaryKey: ['id'])
      .eq('student_id', studentId)
      .order('id', ascending: false)
      .limit(10);
});

// Student Points Log Future
final studentPointsLogProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, studentId) async {
  final res = await Supabase.instance.client
      .from('points_log')
      .select()
      .eq('user_id', studentId)
      .order('created_at', ascending: false)
      .limit(5);
  return List<Map<String, dynamic>>.from(res);
});

// Teacher Transactions Future
final teacherTransactionsProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, teacherId) async {
  final res = await Supabase.instance.client
      .from('transactions')
      .select()
      .eq('teacher_id', teacherId)
      .order('created_at', ascending: false)
      .limit(10);
  return List<Map<String, dynamic>>.from(res);
});

// Independent Loading State Providers for each Action Button
final freezeLoadingProvider = StateProvider.autoDispose<bool>((ref) => false);
final resetDeviceLoadingProvider = StateProvider.autoDispose<bool>((ref) => false);
final rechargeLoadingProvider = StateProvider.autoDispose<bool>((ref) => false);
final deleteLoadingProvider = StateProvider.autoDispose<bool>((ref) => false);
final notificationLoadingProvider = StateProvider.autoDispose<bool>((ref) => false);

// ── UI SCREEN ──

class UserDetailScreen extends ConsumerWidget {
  final String uid;
  final Map<String, dynamic> userData;
 
  const UserDetailScreen({
    super.key, 
    required this.uid, 
    required this.userData,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isAdmin = ref.watch(isCurrentUserAdminProvider);
    final userAsync = ref.watch(managedUserProvider(uid));
    final statsAsync = ref.watch(managedUserStatsProvider(uid));

    // Security Gate check
    if (!isAdmin) {
      return Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF0F4FF),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.security_rounded, size: 80, color: Colors.redAccent),
              const SizedBox(height: 24),
              const Text(
                'غير مصرح لك بعرض هذه الصفحة 🔒',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.redAccent),
              ),
              const SizedBox(height: 8),
              Text(
                'هذه الشاشة مخصصة لمدراء النظام فقط.',
                style: TextStyle(fontSize: 13, color: isDark ? Colors.white38 : Colors.grey),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
                child: const Text('رجوع للرئيسية', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      );
    }

    return userAsync.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator(color: AppTheme.primaryColor))),
      error: (e, _) => Scaffold(body: Center(child: Text('حدث خطأ أثناء تحميل البيانات: $e'))),
      data: (user) {
        if (user == null) {
          return const Scaffold(body: Center(child: Text('المستخدم غير موجود أو تم حذفه ⚠️')));
        }
        
        final isFrozen = user['is_frozen'] ?? false;
        final role = user['role'] ?? 'student';
        final isTeacher = role == 'teacher';

        return Directionality(
          textDirection: ui.TextDirection.rtl,
          child: Scaffold(
            backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF0F4FF),
            body: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                _buildSliverHeader(context, user, isDark),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                    child: Column(
                      children: [
                        const SizedBox(height: 20),
                        _buildQuickActions(context, ref, user, isDark, isFrozen),
                        const SizedBox(height: 20),
                        statsAsync.when(
                          loading: () => const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
                          error: (e, _) => const Center(child: Text('فشل تحميل الإحصائيات الأكاديمية')),
                          data: (stats) => _buildStatsRow(user, stats, isDark),
                        ),
                        const SizedBox(height: 20),
                        if (isTeacher) ...[
                          _buildSectionHeader('الكورسات المُدارة 🎓', isDark),
                          const SizedBox(height: 12),
                          _buildTeacherCourses(ref, uid, isDark),
                        ] else ...[
                          _buildSectionHeader('الكورسات المشترك بها 📚', isDark),
                          const SizedBox(height: 12),
                          _buildStudentEnrollments(ref, user, isDark),
                        ],
                        const SizedBox(height: 20),
                        _buildSectionHeader('سجل النشاط الأكاديمي والنتائج 🕒', isDark),
                        const SizedBox(height: 12),
                        _buildActivityLog(ref, uid, isTeacher, isDark),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  SliverAppBar _buildSliverHeader(BuildContext context, Map<String, dynamic> user, bool isDark) {
    final role = user['role'] ?? 'student';
    final roleColor = role == 'admin'
        ? Colors.red
        : (role == 'teacher' ? Colors.orange : Colors.blue);
    final roleIcon = role == 'admin'
        ? Icons.admin_panel_settings_rounded
        : (role == 'teacher'
            ? Icons.history_edu_rounded
            : Icons.school_rounded);
 
    return SliverAppBar(
      expandedHeight: 200,
      pinned: true,
      stretch: true,
      backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
      elevation: 0,
      leading: IconButton(
        icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: isDark ? Colors.white : Colors.black87),
        onPressed: () => Navigator.pop(context), // Safe context pop
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: isDark
                  ? [AppTheme.surfaceDark, AppTheme.backgroundDark]
                  : [const Color(0xFFE2E8F0), const Color(0xFFF8FAFC)],
            ),
          ),
          child: SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 30),
                Hero(
                  tag: 'user_avatar_$uid',
                  child: Container(
                    width: 70, height: 70,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: roleColor.withValues(alpha: 0.3), width: 3),
                      boxShadow: [BoxShadow(color: roleColor.withValues(alpha: 0.2), blurRadius: 15)],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(35),
                      child: user['photo_url'] != null && user['photo_url'].toString().startsWith('http')
                          ? Image.network(user['photo_url'], fit: BoxFit.cover, errorBuilder: (c, e, s) => Icon(roleIcon, color: roleColor))
                          : Container(color: roleColor.withValues(alpha: 0.1), child: Icon(roleIcon, color: roleColor, size: 30)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(user['name'] ?? 'مستخدم', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: isDark ? Colors.white : AppTheme.surfaceDark)),
                const SizedBox(height: 4),
                _roleBadge(role),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActions(BuildContext context, WidgetRef ref, Map<String, dynamic> user, bool isDark, bool isFrozen) {
    final width = MediaQuery.of(context).size.width;
    final crossAxisCount = width > 1200 ? 6 : (width > 600 ? 3 : 2);
    final String? deviceId = user['device_id'];

    final isFreezeLoading = ref.watch(freezeLoadingProvider);
    final isResetDeviceLoading = ref.watch(resetDeviceLoadingProvider);
    final isRechargeLoading = ref.watch(rechargeLoadingProvider);
    final isDeleteLoading = ref.watch(deleteLoadingProvider);
    final isNotificationLoading = ref.watch(notificationLoadingProvider);
    
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.02) : Colors.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.02)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 20,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('إجراءات سريعة ⚡', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          const SizedBox(height: 20),
          GridView.count(
            shrinkWrap: true,
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: width > 1200 ? 2.5 : (width > 600 ? 2.2 : 1.4),
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _actionButton(
                isDark: isDark, 
                icon: isFrozen ? Icons.lock_open_rounded : Icons.lock_rounded, 
                label: isFrozen ? 'تفعيل الحساب' : 'تجميد الحساب', 
                color: isFrozen ? Colors.green : Colors.blue, 
                isLoading: isFreezeLoading, 
                onTap: () => _toggleFreeze(context, ref, uid, isFrozen),
              ),
              _actionButton(
                isDark: isDark, 
                icon: Icons.phonelink_erase_rounded, 
                label: 'إلغاء ربط الجهاز', 
                color: Colors.orange, 
                isLoading: isResetDeviceLoading, 
                enabled: deviceId != null, 
                onTap: () => _resetDeviceId(context, ref, uid),
              ),
              _actionButton(
                isDark: isDark, 
                icon: Icons.chat_bubble_outline_rounded, 
                label: 'إرسال رسالة شات', 
                color: Colors.purple, 
                onTap: () => _sendMessage(context, user),
              ),
              _actionButton(
                isDark: isDark, 
                icon: Icons.account_balance_wallet_rounded, 
                label: 'شحن رصيد يدوي', 
                color: Colors.teal, 
                isLoading: isRechargeLoading, 
                onTap: () => _manualRecharge(context, ref, uid),
              ),
              _actionButton(
                isDark: isDark, 
                icon: Icons.notifications_active_rounded, 
                label: 'إرسال تنبيه خاص', 
                color: Colors.indigo, 
                isLoading: isNotificationLoading,
                onTap: () => _sendNotification(context, ref, uid),
              ),
              _actionButton(
                isDark: isDark, 
                icon: Icons.delete_outline_rounded, 
                label: 'حذف الحساب نهائياً', 
                color: Colors.red, 
                isLoading: isDeleteLoading,
                onTap: () => _safeDeleteAccount(context, ref, uid),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required bool isDark,
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    bool isLoading = false,
    bool enabled = true,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: enabled ? color.withValues(alpha: 0.08) : Colors.grey.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: enabled ? color.withValues(alpha: 0.15) : Colors.grey.withValues(alpha: 0.1)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled && !isLoading ? onTap : null,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                isLoading
                    ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: color, strokeWidth: 2))
                    : Icon(icon, color: enabled ? color : Colors.grey, size: 22),
                const SizedBox(height: 6),
                Text(
                  label, 
                  style: TextStyle(
                    fontSize: 10, 
                    fontWeight: FontWeight.w900, 
                    color: enabled ? color : Colors.grey
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    ).animate().fadeIn(delay: 100.ms).scale(begin: const Offset(0.95, 0.95));
  }

  Widget _buildStatsRow(Map<String, dynamic> user, ManagedUserStats stats, bool isDark) {
    final role = user['role'] ?? 'student';
    final isTeacher = role == 'teacher';
    final enrolled = (user['enrolled_courses'] ?? []).length;
    final balance = user['balance'] ?? 0;
    final points = user['points'] ?? 0;

    final statsList = isTeacher
        ? [
            (value: '${stats.teacherCoursesCount}', unit: 'كورس', desc: 'الكورسات المُدارة', color: Colors.blue),
            (value: '${stats.teacherEarnings.toStringAsFixed(0)}', unit: 'ج.م', desc: 'الأرباح الإجمالية', color: Colors.green),
          ]
        : [
            (value: '$enrolled', unit: 'كورس', desc: 'مشترك في', color: Colors.blue),
            (value: '${double.tryParse(balance.toString())?.toStringAsFixed(1) ?? balance}', unit: 'ج.م', desc: 'رصيد المحفظة', color: Colors.green),
            (value: '$points', unit: 'نقطة', desc: 'النقاط الحالية', color: Colors.purple),
            (value: '${stats.violationsCount}/5', unit: 'المخالفات', desc: 'النشطة', color: Colors.redAccent),
          ];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.02) : Colors.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.02)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: statsList
            .map((s) => Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 5),
                    padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 6),
                    decoration: BoxDecoration(
                      color: s.color.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: s.color.withValues(alpha: 0.15), width: 1.2),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          s.value, 
                          style: TextStyle(
                            fontSize: isTeacher ? 22 : 18, 
                            fontWeight: FontWeight.w900, 
                            color: s.color, 
                            letterSpacing: -0.5
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.unit, 
                          style: TextStyle(
                            fontSize: 11, 
                            fontWeight: FontWeight.bold, 
                            color: s.color
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          s.desc, 
                          style: TextStyle(
                            fontSize: 9, 
                            fontWeight: FontWeight.bold, 
                            color: isDark ? Colors.white38 : Colors.grey.shade500
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ))
            .toList(),
      ),
    ).animate().fadeIn(delay: 200.ms);
  }

  Widget _buildSectionHeader(String title, bool isDark) {
    return Align(
      alignment: Alignment.centerRight,
      child: Text(
        title,
        style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: isDark ? Colors.white : Colors.black87),
      ),
    );
  }

  Widget _roleBadge(String role) {
    final color = role == 'admin'
        ? Colors.red
        : (role == 'teacher' ? Colors.orange : Colors.blue);
    final text = role == 'admin'
        ? 'مدير النظام'
        : (role == 'teacher' ? 'معلم / دكتور' : 'طالب');
 
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(text,
          style: TextStyle(
              color: color, fontSize: 12, fontWeight: FontWeight.bold)),
    );
  }

  String _formatRelativeDate(dynamic createdAt) {
    if (createdAt == null) return 'غير متاح';
    try {
      DateTime dt;
      if (createdAt is DateTime) {
        dt = createdAt.toLocal();
      } else if (createdAt is String) {
        dt = DateTime.parse(createdAt).toLocal();
      } else {
        return 'غير متاح';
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
      return 'غير متاح';
    }
  }

  Widget _buildTeacherCourses(WidgetRef ref, String teacherId, bool isDark) {
    final stream = ref.watch(teacherCoursesProvider(teacherId));
    return stream.when(
      loading: () => const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
      error: (e, _) => Center(child: Text('خطأ في الاتصال: $e')),
      data: (courses) {
        if (courses.isEmpty) {
          return _buildEmptyCourses(isDark, 'لا توجد كورسات مضافة بعد');
        }
        return _buildCoursesList(courses, true, isDark);
      },
    );
  }

  Widget _buildStudentEnrollments(WidgetRef ref, Map<String, dynamic> user, bool isDark) {
    final enrolledIds = List<String>.from(user['enrolled_courses'] ?? user['enrolledCourses'] ?? []);
 
    if (enrolledIds.isEmpty) {
      return _buildEmptyCourses(isDark, 'لم يشترك في أي كورس بعد');
    }
 
    final stream = ref.watch(studentEnrollmentsProvider(enrolledIds));
    return stream.when(
      loading: () => const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
      error: (e, _) => Center(child: Text('خطأ في الاتصال: $e')),
      data: (courses) {
        return _buildCoursesList(courses, false, isDark);
      },
    );
  }

  Widget _buildEmptyCourses(bool isDark, String message) {
    return Container(
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.04),
        ),
      ),
      child: Text(message,
          style: TextStyle(
              color: isDark ? Colors.white38 : Colors.black38,
              fontSize: 13)),
    );
  }

  Widget _buildCoursesList(List<Map<String, dynamic>> courses, bool isTeacher, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.04),
        ),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: courses.length,
        separatorBuilder: (_, __) =>
            const Divider(height: 1, thickness: 0.5, indent: 16, endIndent: 16),
        itemBuilder: (context, i) {
          final c = courses[i];
          return ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.play_lesson_rounded,
                  color: AppTheme.primaryColor, size: 20),
            ),
            title: Text(c['title'] ?? '',
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: isDark ? Colors.white : Colors.black87)),
            subtitle: Text(
                isTeacher
                    ? 'المشتركين: ${c['enrolled_count'] ?? 0}'
                    : 'المعلم: ${c['teacher_name'] ?? c['teacherName'] ?? 'غير محدد'}',
                style: TextStyle(
                    fontSize: 11,
                    color: isDark ? Colors.white38 : Colors.black38)),
            trailing: isTeacher
                ? Text('${c['price'] ?? 0} ج.م',
                    style: const TextStyle(
                        color: Colors.green, fontWeight: FontWeight.bold))
                : const Icon(Icons.check_circle_rounded,
                    color: Colors.green, size: 18),
          );
        },
      ),
    );
  }

  Widget _buildActivityLog(WidgetRef ref, String userId, bool isTeacher, bool isDark) {
    if (isTeacher) {
      return _buildTeacherFinancialActivity(ref, userId, isDark);
    }
    return _buildStudentAcademicActivity(ref, userId, isDark);
  }

  Widget _buildStudentAcademicActivity(WidgetRef ref, String studentId, bool isDark) {
    final quizStream = ref.watch(studentQuizResultsProvider(studentId));

    return quizStream.when(
      loading: () => const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(color: AppTheme.primaryColor))),
      error: (e, _) => Center(child: Text('خطأ في الاتصال: $e')),
      data: (results) {
        return Column(
          children: [
            Container(
              decoration: BoxDecoration(
                color: isDark ? AppTheme.surfaceDark : Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04)),
              ),
              child: results.isEmpty 
                ? const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('لا توجد اختبارات مكتملة بعد 📝', style: TextStyle(color: Colors.grey, fontSize: 12))))
                : ListView.separated(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: results.length,
                    separatorBuilder: (_, __) => const Divider(height: 1, indent: 16, endIndent: 16),
                    itemBuilder: (ctx, i) {
                      final res = results[i];
                      final score = res['score']?.toInt() ?? 0;
                      final total = res['total_questions'] ?? 100;
                      final date = res['created_at'];

                      return ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(color: (score >= (total/2) ? Colors.green : Colors.red).withValues(alpha: 0.1), shape: BoxShape.circle),
                          child: Icon(
                            score >= (total/2) ? Icons.emoji_events_rounded : Icons.warning_amber_rounded,
                            color: score >= (total/2) ? Colors.green : Colors.red,
                            size: 20,
                          ),
                        ),
                        title: Text(res['quiz_title'] ?? 'اختبار غير معروف', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        subtitle: Text(_formatRelativeDate(date), style: const TextStyle(fontSize: 10, color: Colors.grey)),
                        trailing: Text('$score / $total', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                      );
                    },
                  ),
            ),
            const SizedBox(height: 16),
            _buildPointsActivityLog(ref, studentId, isDark),
          ],
        );
      }
    );
  }

  Widget _buildPointsActivityLog(WidgetRef ref, String studentId, bool isDark) {
    final pointsFuture = ref.watch(studentPointsLogProvider(studentId));

    return pointsFuture.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (logs) {
        if (logs.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Text('سجل المكافآت والنقاط 🏆', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            ),
            Container(
              decoration: BoxDecoration(
                color: isDark ? AppTheme.surfaceDark : Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04)),
              ),
              child: ListView.separated(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: logs.length,
                separatorBuilder: (_, __) => const Divider(height: 1, indent: 16, endIndent: 16),
                itemBuilder: (ctx, i) {
                  final log = logs[i];
                  final amt = log['amount'] ?? 0;
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: (amt >= 0 ? Colors.amber : Colors.red).withValues(alpha: 0.1),
                      child: Icon(amt >= 0 ? Icons.stars_rounded : Icons.shopping_bag_rounded, color: amt >= 0 ? Colors.amber : Colors.red, size: 18),
                    ),
                    title: Text(log['description'] ?? 'نشاط غير معروف', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    trailing: Text('${amt >= 0 ? "+" : ""}$amt', style: TextStyle(fontWeight: FontWeight.w900, color: amt >= 0 ? Colors.green : Colors.red)),
                  );
                },
              ),
            ),
          ],
        ).animate().fadeIn();
      }
    );
  }

  Widget _buildTeacherFinancialActivity(WidgetRef ref, String teacherId, bool isDark) {
    final txsFuture = ref.watch(teacherTransactionsProvider(teacherId));

    return txsFuture.when(
      loading: () => const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
      error: (e, _) => Center(child: Text('فشل تحميل المعاملات المالية: $e')),
      data: (txs) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? AppTheme.surfaceDark : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04)),
          ),
          child: txs.isEmpty
            ? const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('لا توجد معاملات مالية حتى الآن 💰', style: TextStyle(color: Colors.grey, fontSize: 12))))
            : ListView.separated(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: txs.length,
                separatorBuilder: (_, __) => const Divider(height: 1, indent: 16, endIndent: 16),
                itemBuilder: (ctx, i) {
                  final tx = txs[i];
                  final amount = tx['amount'] ?? 0;
                  final type = tx['type'] ?? 'sale';
                  return ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.1), shape: BoxShape.circle),
                      child: const Icon(Icons.monetization_on_rounded, color: Colors.green, size: 20),
                    ),
                    title: Text(tx['description'] ?? (type == 'sale' ? 'بيع كورس' : 'عملية مالية'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    subtitle: Text(_formatRelativeDate(tx['created_at']), style: const TextStyle(fontSize: 10, color: Colors.grey)),
                    trailing: Text('+$amount ج.م', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: Colors.green)),
                  );
                },
              ),
        );
      }
    );
  }

  // ── MUTATION ACTIONS (SECURE & ROLE-CHECKED) ──

  Future<void> _toggleFreeze(BuildContext context, WidgetRef ref, String targetUid, bool isFrozen) async {
    final bool isAdmin = ref.read(isCurrentUserAdminProvider);
    if (!isAdmin) {
      showErrorSnackBar(context, 'خطأ: غير مصرح لك بتنفيذ هذا الإجراء 🔒');
      return;
    }

    ref.read(freezeLoadingProvider.notifier).state = true;
    try {
      final newState = !isFrozen;
      final response = await Supabase.instance.client.from('profiles').update({
        'is_frozen': newState,
      }).eq('id', targetUid).select();

      if (response.isEmpty) {
        throw 'فشلت عملية التحديث. تأكد أنك تملك صلاحيات الأدمن.';
      }

      ref.invalidate(managedUserStatsProvider(targetUid));

      if (context.mounted) {
        showSuccessSnackBar(
          context,
          newState ? 'تم تجميد الحساب بنجاح ❄️' : 'تم إلغاء التجميد وتفعيل الحساب ✅',
        );
      }
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, 'فشل التجميد: $e');
    } finally {
      ref.read(freezeLoadingProvider.notifier).state = false;
    }
  }

  Future<void> _resetDeviceId(BuildContext context, WidgetRef ref, String targetUid) async {
    final bool isAdmin = ref.read(isCurrentUserAdminProvider);
    if (!isAdmin) {
      showErrorSnackBar(context, 'خطأ: غير مصرح لك بتنفيذ هذا الإجراء 🔒');
      return;
    }

    final confirm = await PremiumDialogs.showAction(
      context,
      'إلغاء ربط الجهاز؟ 📱',
      'سيتم مسح بصمة الجهاز الحالية، مما يتيح للطالب الدخول من جهاز جديد. هل أنت متأكد؟',
    );
 
    if (confirm != true) return;
 
    ref.read(resetDeviceLoadingProvider.notifier).state = true;
    try {
      await Supabase.instance.client
          .from('profiles')
          .update({'device_id': null})
          .eq('id', targetUid);

      if (context.mounted) {
        showSuccessSnackBar(context, 'تم فك ارتباط الجهاز لهذا الطالب بنجاح! 🔓');
      }
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, 'فشل الإجراء: $e');
    } finally {
      ref.read(resetDeviceLoadingProvider.notifier).state = false;
    }
  }

  Future<void> _manualRecharge(BuildContext context, WidgetRef ref, String targetUid) async {
    final bool isAdmin = ref.read(isCurrentUserAdminProvider);
    if (!isAdmin) {
      showErrorSnackBar(context, 'خطأ: غير مصرح لك بتنفيذ هذا الإجراء 🔒');
      return;
    }

    final amountController = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) {
        bool isDialogLoading = false;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Directionality(
              textDirection: ui.TextDirection.rtl,
              child: AlertDialog(
                backgroundColor: isDark ? AppTheme.surfaceDark : Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                title: const Text('شحن رصيد يدوي 💰', style: TextStyle(fontWeight: FontWeight.bold)),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('أدخل المبلغ الذي تود إضافته لمحفظة المستخدم الآن.'),
                    const SizedBox(height: 20),
                    TextField(
                      controller: amountController,
                      autofocus: true,
                      enabled: !isDialogLoading,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'المبلغ (ج.م)',
                        prefixIcon: const Icon(Icons.monetization_on_rounded, color: Colors.green),
                        filled: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: isDialogLoading ? null : () => Navigator.pop(ctx), 
                    child: const Text('إلغاء')
                  ),
                  ElevatedButton(
                    onPressed: isDialogLoading ? null : () {
                      final amt = double.tryParse(amountController.text);
                      if (amt != null && amt > 0) {
                        setDialogState(() => isDialogLoading = true);
                        Navigator.pop(ctx, amt);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green, 
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                    ),
                    child: isDialogLoading 
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Text('شحن الآن', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            );
          }
        );
      },
    );

    if (amount == null || amount <= 0) return;

    ref.read(rechargeLoadingProvider.notifier).state = true;
    try {
      await FinancialService.updateUserBalance(
        userId: targetUid,
        amount: amount,
        type: 'recharge',
        description: 'شحن يدوي بواسطة الإدارة',
      );

      ref.invalidate(managedUserStatsProvider(targetUid));

      if (context.mounted) {
        showSuccessSnackBar(context, 'تم شحن $amount ج.م بنجاح! 🎉');
      }
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, 'فشل الشحن: $e');
    } finally {
      ref.read(rechargeLoadingProvider.notifier).state = false;
    }
  }

  Future<void> _sendNotification(BuildContext context, WidgetRef ref, String targetUid) async {
    final bool isAdmin = ref.read(isCurrentUserAdminProvider);
    if (!isAdmin) {
      showErrorSnackBar(context, 'خطأ: غير مصرح لك بتنفيذ هذا الإجراء 🔒');
      return;
    }

    final msgController = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    String selectedType = 'announcement'; // Default: Important / announcement

    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) => Directionality(
          textDirection: ui.TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: isDark ? AppTheme.surfaceDark : Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: const Text('إرسال تنبيه خاص 🔔', style: TextStyle(fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: selectedType,
                    decoration: const InputDecoration(labelText: 'نوع التنبيه / التصنيف'),
                    items: const [
                      DropdownMenuItem(value: 'announcement', child: Text('هام 🚨 (رسالة إدارية)')),
                      DropdownMenuItem(value: 'lesson', child: Text('دروس 📚 (تنبيه دراسي)')),
                      DropdownMenuItem(value: 'payment', child: Text('مكافآت ✨ (مالي / نقاط)')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setStateDialog(() => selectedType = val);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: msgController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: 'اكتب رسالتك للطالب هنا...',
                      filled: true,
                      fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.shade50,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              ElevatedButton(
                onPressed: () {
                  final msg = msgController.text.trim();
                  if (msg.isNotEmpty) {
                    Navigator.pop(ctx, {'message': msg, 'type': selectedType});
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
                child: const Text('إرسال الآن', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      ),
    );

    if (result == null) return;
    final message = result['message']!;
    final type = result['type']!;

    ref.read(notificationLoadingProvider.notifier).state = true;
    try {
      final String notificationTitle = type == 'announcement' 
          ? 'رسالة من الإدارة 🛡️' 
          : (type == 'lesson' ? 'تنبيه دراسي 📚' : 'إشعار مالي / نقاط 💰');

      await Supabase.instance.client.from('notifications').insert({
        'user_id': targetUid,
        'title': notificationTitle,
        'content': message,
        'body': message, // Insert both content and body for maximum schema fallback compatibility
        'type': type,
        'is_read': false,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });

      if (context.mounted) showSuccessSnackBar(context, 'تم إرسال التنبيه للطالب بنجاح! 🚀');
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, 'فشل الإرسال: $e');
    } finally {
      ref.read(notificationLoadingProvider.notifier).state = false;
    }
  }

  Future<void> _sendMessage(BuildContext context, Map<String, dynamic> user) async {
    final String targetUid = user['id'] ?? '';
    if (targetUid == Supabase.instance.client.auth.currentUser?.id) {
      showInfoSnackBar(context, 'لا يمكنك مراسلة نفسك! 😄');
      return;
    }

    try {
      await CommunityChatTab.openPrivateChat(
        context,
        targetUid,
        user['name'] ?? 'مستخدم',
        user['photo_url'],
      );
    } catch (e) {
      showErrorSnackBar(context, 'فشل فتح المحادثة: $e');
    }
  }

  Future<void> _safeDeleteAccount(BuildContext context, WidgetRef ref, String targetUid) async {
    final bool isAdmin = ref.read(isCurrentUserAdminProvider);
    if (!isAdmin) {
      showErrorSnackBar(context, 'خطأ: غير مصرح لك بتنفيذ هذا الإجراء 🔒');
      return;
    }

    final confirm = await PremiumDialogs.showAction(
      context,
      'حذف الحساب نهائياً! ⚠️',
      'هل أنت متأكد من حذف هذا الحساب؟ لا يمكن التراجع عن هذا الإجراء وسيتم حذف كافة البيانات المرتبطة بالطالب بشكل آمن تفادياً للبيانات اليتيمة.',
      isDestructive: true,
    );

    if (confirm != true) return;

    ref.read(deleteLoadingProvider.notifier).state = true;
    try {
      final sb = Supabase.instance.client;
      
      // Cascade delete related records across all tables asynchronously with error ignore to continue
      await Future.wait([
        sb.from('notifications').delete().eq('user_id', targetUid).then((_) => null, onError: (_) => null),
        sb.from('quiz_results').delete().eq('student_id', targetUid).then((_) => null, onError: (_) => null),
        sb.from('points_log').delete().eq('user_id', targetUid).then((_) => null, onError: (_) => null),
        sb.from('transactions').delete().eq('teacher_id', targetUid).then((_) => null, onError: (_) => null),
        sb.from('transactions').delete().eq('user_id', targetUid).then((_) => null, onError: (_) => null),
        sb.from('enrollments').delete().eq('user_id', targetUid).then((_) => null, onError: (_) => null),
        sb.from('violations').delete().eq('user_id', targetUid).then((_) => null, onError: (_) => null),
      ]);

      // Finally delete user profile
      final response = await sb.from('profiles').delete().eq('id', targetUid).select();
      
      if (response.isEmpty) throw 'لم يتم العثور على الحساب أو تم حذفه مسبقاً';

      if (context.mounted) {
        showSuccessSnackBar(context, 'تم حذف بيانات الحساب والبيانات المرتبطة بنجاح 🗑️');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, 'فشل الحذف: $e');
    } finally {
      ref.read(deleteLoadingProvider.notifier).state = false;
    }
  }
}
