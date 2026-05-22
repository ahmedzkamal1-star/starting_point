import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shimmer/shimmer.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/widgets/section_header.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

// ═══════════════════════════════════════════════════════════════
//  TeacherHomeTab - Premium Glassmorphism Edition
// ═══════════════════════════════════════════════════════════════
class TeacherHomeTab extends StatefulWidget {
  const TeacherHomeTab({super.key});

  @override
  State<TeacherHomeTab> createState() => _TeacherHomeTabState();
}

class _TeacherHomeTabState extends State<TeacherHomeTab> {
  final _scrollCtrl = ScrollController();
  bool _isScrolled = false;

  String? get _uid => Supabase.instance.client.auth.currentUser?.id;
  String get _name {
    final metadataName = Supabase.instance.client.auth.currentUser?.userMetadata?['name'] as String?;
    if (metadataName != null && metadataName.length > 2) return metadataName;
    return 'Mr Mohamed'; // قيمة افتراضية احترافية في حال فشل الجلب
  }

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(() {
      final scrolled = _scrollCtrl.offset > 50;
      if (scrolled != _isScrolled) setState(() => _isScrolled = scrolled);
    });
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_uid == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_outline_rounded, size: 56, color: isDark ? Colors.white24 : Colors.black26),
            const SizedBox(height: 14),
            const Text('يرجى تسجيل الدخول 🔐', style: TextStyle(fontSize: 15)),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      body: CustomScrollView(
        controller: _scrollCtrl,
        physics: const BouncingScrollPhysics(),
        slivers: [
          _buildSliverAppBar(isDark),
          SliverToBoxAdapter(
            child: Center(
              child: SizedBox(
                width: MediaQuery.of(context).size.width > 1100 ? 1000 : MediaQuery.of(context).size.width,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 160),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                          _EarningsCard(uid: _uid!, name: _name, isDark: isDark)
                              .animate()
                              .fadeIn(duration: 600.ms)
                              .slideY(begin: 0.1, curve: Curves.easeOutCubic),
    
                          const SizedBox(height: 32),
    
                          // Stats
                          _StatsRow(uid: _uid!, isDark: isDark)
                              .animate()
                              .fadeIn(delay: 200.ms, duration: 500.ms)
                              .scale(begin: const Offset(0.95, 0.95)),
    
                          const SizedBox(height: 40),
    
                          _buildSectionLabel('آخر المبيعات والتفاصيل المالية 💰', isDark),
                          const SizedBox(height: 16),
                          _RecentSalesList(uid: _uid!, isDark: isDark),
    
                          const SizedBox(height: 40),
    
                          _buildSectionLabel('أداء كورساتك 📈', isDark),
                          const SizedBox(height: 16),
                          _CoursePerformanceList(uid: _uid!, isDark: isDark),
    
                          const SizedBox(height: 40),
    
                          _buildSectionLabel('شكاوي الطلاب 🛡️', isDark),
                          const SizedBox(height: 16),
                          _ComplaintsList(uid: _uid!, isDark: isDark),
    
                          const SizedBox(height: 40),
    
                          _buildSectionLabel('سجل السحوبات 💳', isDark),
                          const SizedBox(height: 16),
                          _PayoutHistory(uid: _uid!, isDark: isDark),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar(bool isDark) {
    return SliverAppBar(
      expandedHeight: 120,
      collapsedHeight: 80,
      pinned: true,
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      elevation: 0,
      flexibleSpace: FlexibleSpaceBar(
        background: Container(color: Colors.transparent),
        titlePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        title: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: StreamBuilder<List<Map<String, dynamic>>>(
                    stream: Supabase.instance.client.from('profiles').stream(primaryKey: ['id']).eq('id', _uid!),
                    builder: (context, snap) {
                      final name = (snap.data?.isNotEmpty ?? false) 
                          ? snap.data!.first['name']?.toString() ?? _name 
                          : _name;
                      return Text(
                        'أهلاً، ${name.trim()} 👋',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: isDark ? Colors.white : Colors.black87,
                          letterSpacing: -0.5,
                        ),
                      );
                    }
                  ),
                ),
                _buildStatusBadge(),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              'إليك نظرة على نجاحاتك اليوم 🚀',
              style: TextStyle(
                fontSize: 9,
                color: isDark ? Colors.white60 : Colors.black54,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String title, bool isDark) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: AppTheme.primaryColor,
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: isDark ? Colors.white : Colors.black87,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.15)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified_rounded, color: AppTheme.primaryColor, size: 12),
          SizedBox(width: 4),
          Text('موثق', style: TextStyle(color: AppTheme.primaryColor, fontSize: 9, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _buildAnimatedBlob({double? top, double? right, double? left, double? bottom, required double size, required Color color, required Duration duration}) {
    return Positioned(
      top: top,
      right: right,
      left: left,
      bottom: bottom,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(color: color, blurRadius: 120, spreadRadius: 60),
          ],
        ),
      ).animate(onPlay: (controller) => controller.repeat(reverse: true))
       .move(begin: const Offset(-20, -20), end: const Offset(20, 20), duration: duration, curve: Curves.easeInOutSine),
    );
  }
}

class _EarningsCard extends StatelessWidget {
  const _EarningsCard({required this.uid, required this.name, required this.isDark});
  final String uid;
  final String name;
  final bool isDark;

  Stream<List<Map<String, dynamic>>> _getEarningsStream(String uid) {
    return Supabase.instance.client
        .from('profiles')
        .stream(primaryKey: ['id'])
        .eq('id', uid);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<dynamic>>(
      stream: _getEarningsStream(uid),
      builder: (context, snap) {
        final data = (snap.data?.isNotEmpty ?? false) ? snap.data!.first : {};
        final earnings = ((data['balance'] ?? 0.0) as num).toDouble();
        final paymentDetails = data['payment_details']?.toString() ?? '';

        return FutureBuilder<Map<String, dynamic>?>(
          future: Supabase.instance.client.from('settings').select('data').eq('id', 'general').maybeSingle().then((res) => res as Map<String, dynamic>?),
          builder: (context, settingsSnap) {
            double feePercent = 10.0;
            if (settingsSnap.hasData && settingsSnap.data != null && settingsSnap.data!['data'] != null) {
              feePercent = (settingsSnap.data!['data']['platformFeePercent'] ?? 10.0).toDouble();
            }

            return Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(vertical: 8),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    const Color(0xFF4F46E5),
                    const Color(0xFF7C3AED),
                    const Color(0xFFC026D3).withValues(alpha: 0.8),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF4F46E5).withValues(alpha: 0.3),
                    blurRadius: 30,
                    offset: const Offset(0, 15),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  // Decorative Shapes
                  Positioned(
                    top: -20, right: -20,
                    child: Container(
                      width: 100, height: 100,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.1),
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('إجمالي أرباحك القابلة للسحب 💸',
                                  style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text('عمولة المنصة: ${feePercent.toStringAsFixed(0)}%',
                                    style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white24),
                            ),
                            child: const Icon(Icons.wallet_membership_rounded, color: Colors.white, size: 24),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            earnings.toStringAsFixed(1),
                            style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.w900, letterSpacing: -2),
                          ),
                          const SizedBox(width: 8),
                          const Text('ج.م',
                              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 28),
                      Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          onTap: () => _showWithdraw(context, uid, earnings, name, paymentDetails),
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: [
                                BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 4)),
                              ],
                            ),
                            child: const Center(
                              child: Text('طلب سحب الأرباح الآن 🚀',
                                  style: TextStyle(color: Color(0xFF4F46E5), fontWeight: FontWeight.w900, fontSize: 15)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }
        );
      },
    );
  }
 
  Future<void> _showWithdraw(BuildContext context, String uid, double balance, String name, String paymentDetails) async {
    final confirmed = await PremiumDialogs.showAction(
      context,
      'تأكيد سحب أرباح 💸',
      'هل تود سحب أرباحك الحالية؟ سيتم مراجعة الطلب خلال 24 ساعة.',
      btnText: 'تأكيد السحب',
      btnColor: const Color(0xFF4F46E5),
    );
    if (confirmed != true) return;
    
    if (paymentDetails.isEmpty) {
      if (context.mounted) showErrorSnackBar(context, 'يرجى إضافة بيانات الدفع في ملفك الشخصي أولاً ⚠️');
      return;
    }
 
    if (balance < 50) {
      if (context.mounted) showErrorSnackBar(context, 'الحد الأدنى للسحب هو 50 ج.م 🛑');
      return;
    }
 
    try {
      await Supabase.instance.client.from('payout_requests').insert({
        'teacher_id': uid,
        'teacher_name': name,
        'amount': balance,
        'status': 'pending',
        'payment_details': paymentDetails,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      if (context.mounted) {
        PremiumDialogs.showSuccess(context, 'تم إرسال طلب السحب بنجاح! سيصلك تنبيه قريباً ⏳');
      }
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, 'فشل إرسال الطلب: $e');
    }
  }
}

class _RecentSalesList extends StatelessWidget {
  const _RecentSalesList({required this.uid, required this.isDark});
  final String uid;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client
          .from('earning_reports')
          .stream(primaryKey: ['id'])
          .eq('teacher_id', uid)
          .order('created_at', ascending: false)
          .limit(5),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return _shimmer(isDark);
        if (!snap.hasData || snap.data!.isEmpty) return _emptyBox(isDark, 'لا توجد مبيعات مسجلة حتى الآن 💰');

        return Column(
          children: snap.data!.map((sale) {
            final double total = (double.tryParse(sale['total_amount']?.toString() ?? '0') ?? 0.0);
            final double teacherNet = (double.tryParse(sale['teacher_earnings']?.toString() ?? '0') ?? 0.0);
            final double fee = (double.tryParse(sale['platform_profit']?.toString() ?? '0') ?? 0.0);
            
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark 
                    ? [const Color(0xFF1E293B).withValues(alpha: 0.8), const Color(0xFF0F172A).withValues(alpha: 0.8)]
                    : [Colors.white, const Color(0xFFF1F5F9)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                        child: const Icon(Icons.shopping_cart_checkout_rounded, color: Colors.green, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(sale['course_name'] ?? 'كورس', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            Text('بواسطة: ${sale['student_name'] ?? 'طالب'}', style: const TextStyle(color: Colors.grey, fontSize: 10)),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('${teacherNet.toStringAsFixed(1)} ج.م', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.w900, fontSize: 15)),
                          const Text('صافي ربحك', style: TextStyle(color: Colors.grey, fontSize: 9)),
                        ],
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(height: 1, thickness: 0.5),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _saleDetail('سعر البيع', '${total.toStringAsFixed(0)} ج.م', isDark),
                      _saleDetail('عمولة المنصة', '-${fee.toStringAsFixed(1)} ج.م', isDark, color: Colors.redAccent.withValues(alpha: 0.7)),
                      _saleDetail('التاريخ', _fmt(DateTime.tryParse(sale['created_at']?.toString() ?? '')), isDark),
                    ],
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _saleDetail(String label, String val, bool isDark, {Color? color}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 8, fontWeight: FontWeight.bold)),
        Text(val, style: TextStyle(color: color ?? (isDark ? Colors.white70 : Colors.black87), fontSize: 11, fontWeight: FontWeight.w900)),
      ],
    );
  }
}
 
 
class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.uid, required this.isDark});
  final String uid;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client
          .from('courses')
          .stream(primaryKey: ['id'])
          .eq('teacher_id', uid),
      builder: (_, snap) {
        final courses = snap.data ?? [];
        final totalStudents = courses.fold<int>(0, (s, d) => s + ((d['enrolled_count'] ?? 0) as int));
        final avgRating = courses.isEmpty ? 5.0 : courses.fold<double>(0, (s, d) => s + ((d['average_rating'] ?? 5.0) as num).toDouble()) / courses.length;

        return Row(
          children: [
            _StatCard(label: 'الكورسات', value: '${courses.length}', icon: Icons.video_library_rounded, color: Colors.blueAccent, isDark: isDark),
            const SizedBox(width: 12),
            _StatCard(label: 'الطلاب', value: '$totalStudents', icon: Icons.people_alt_rounded, color: Colors.orange, isDark: isDark),
            const SizedBox(width: 12),
            _StatCard(label: 'التقييم', value: avgRating.toStringAsFixed(1), icon: Icons.star_rounded, color: Colors.amber, isDark: isDark),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, required this.icon, required this.color, required this.isDark});
  final String label, value;
  final IconData icon;
  final Color color;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark 
              ? [color.withValues(alpha: 0.2), color.withValues(alpha: 0.05)]
              : [color.withValues(alpha: 0.15), color.withValues(alpha: 0.05)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: color.withValues(alpha: 0.2), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: isDark ? 0.15 : 0.04),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(height: 12),
            FittedBox(
              child: Text(value,
                  style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 20,
                      color: isDark ? Colors.white : Colors.black87,
                      letterSpacing: -0.5)),
            ),
            const SizedBox(height: 2),
            Text(label,
                style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    color: isDark ? Colors.white38 : Colors.black38,
                    letterSpacing: 0.2)),
          ],
        ),
      ),
    );
  }
}

class _CoursePerformanceList extends StatelessWidget {
  const _CoursePerformanceList({required this.uid, required this.isDark});
  final String uid;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client
          .from('courses')
          .stream(primaryKey: ['id'])
          .eq('teacher_id', uid)
          .limit(5),
      builder: (_, snap) {
        if (snap.connectionState == ConnectionState.waiting) return _shimmer(isDark);
        if (!snap.hasData || snap.data!.isEmpty) return _emptyBox(isDark, 'ابدأ بإنشاء أول كورس تعليمي ✨');

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: snap.data!.length,
          itemBuilder: (_, i) {
            final d = snap.data![i];
            final enrolled = (d['enrolled_count'] ?? 0) as int;
            final capacity = (d['max_students'] ?? 200) as int;
            final pct = (enrolled / capacity).clamp(0.05, 1.0);
            final color = pct > 0.8 ? Colors.greenAccent : pct > 0.4 ? Colors.orangeAccent : AppTheme.primaryColor;

            return Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark 
                    ? [const Color(0xFF1E293B).withValues(alpha: 0.9), const Color(0xFF0F172A).withValues(alpha: 0.9)]
                    : [Colors.white, const Color(0xFFF1F5F9)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.05)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05), blurRadius: 30, offset: const Offset(0, 10))
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [color.withValues(alpha: 0.2), color.withValues(alpha: 0.05)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Icon(Icons.auto_graph_rounded, color: color, size: 28),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(d['title'] ?? 'كورس غير مسمى',
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(Icons.people_alt_rounded, color: Colors.grey.withValues(alpha: 0.5), size: 14),
                                const SizedBox(width: 6),
                                Text('$enrolled طالب ملتحق', 
                                  style: const TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('${(pct * 100).toInt()}%', 
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: color, letterSpacing: -1)),
                          const Text('الإنجاز', style: TextStyle(color: Colors.grey, fontSize: 9, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Stack(
                    children: [
                      Container(
                        height: 8,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      AnimatedContainer(
                        duration: const Duration(seconds: 1),
                        height: 8,
                        width: (MediaQuery.of(context).size.width - 80) * pct,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [color, color.withValues(alpha: 0.6)],
                          ),
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 2)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                             // Navigator.push(context, AppTransitions.premiumSmoothRoute(CourseManagementScreen(courseId: d['id'])));
                             showInfoSnackBar(context, 'جاري فتح لوحة التحكم لـ ${d['title']}... ⚙️');
                          },
                          icon: const Icon(Icons.settings_suggest_rounded, size: 18),
                          label: const Text('إدارة المحتوى', style: TextStyle(fontWeight: FontWeight.bold)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: color,
                            side: BorderSide(color: color.withValues(alpha: 0.3)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ).animate().fadeIn(delay: (100 * i).ms).slideY(begin: 0.1);
          },
        );
      },
    );
  }
}

class _ComplaintsList extends StatelessWidget {
  const _ComplaintsList({required this.uid, required this.isDark});
  final String uid;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client
          .from('course_complaints')
          .stream(primaryKey: ['id'])
          .eq('teacher_id', uid)
          .order('created_at', ascending: false)
          .limit(3),
      builder: (_, snap) {
        if (snap.connectionState == ConnectionState.waiting) return _shimmer(isDark);
        if (!snap.hasData || snap.data!.isEmpty) return _emptyBox(isDark, 'لا توجد شكاوي حالياً 🎉');

        return Column(
          children: snap.data!.asMap().entries.map((e) {
            final complaint = e.value;
            final isPending = (complaint['status'] ?? 'pending') == 'pending';

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: isDark ? AppTheme.surfaceDark.withValues(alpha: 0.5) : Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: isPending ? Colors.red.withValues(alpha: 0.2) : Colors.green.withValues(alpha: 0.1)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    backgroundColor: (isPending ? Colors.red : Colors.green).withValues(alpha: 0.1),
                    child: Icon(isPending ? Icons.warning_amber_rounded : Icons.check_circle_outline, color: isPending ? Colors.red : Colors.green, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(complaint['student_name'] ?? 'طالب', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                        const SizedBox(height: 6),
                        Text(complaint['message'] ?? '', style: const TextStyle(color: Colors.grey, fontSize: 12, height: 1.5), maxLines: 2),
                      ],
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(delay: (80 * e.key).ms).slideY(begin: 0.1);
          }).toList(),
        );
      },
    );
  }
}

class _PayoutHistory extends StatelessWidget {
  const _PayoutHistory({required this.uid, required this.isDark});
  final String uid;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client
          .from('payout_requests')
          .stream(primaryKey: ['id'])
          .eq('teacher_id', uid)
          .order('created_at', ascending: false)
          .limit(3),
      builder: (_, snap) {
        if (!snap.hasData || snap.data!.isEmpty) return _emptyBox(isDark, 'لا توجد سحوبات سابقة 💳');

        return Column(
          children: snap.data!.map((d) {
            final status = d['status'] ?? 'pending';
            final color = status == 'completed' ? Colors.greenAccent : status == 'rejected' ? Colors.redAccent : Colors.orangeAccent;

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? AppTheme.surfaceDark.withValues(alpha: 0.4) : Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: color.withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
                    child: Icon(status == 'completed' ? Icons.check_rounded : Icons.history_rounded, color: color, size: 20),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${(d['amount'] ?? 0.0).toStringAsFixed(1)} ج.م', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                        Text(status == 'completed' ? 'تم التحويل' : 'قيد المراجعة', style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  Text(_fmt(DateTime.tryParse(d['created_at']?.toString() ?? '')), style: const TextStyle(color: Colors.grey, fontSize: 11)),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

String _fmt(DateTime? d) {
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inDays > 0) return '${diff.inDays} يوم';
  if (diff.inHours > 0) return '${diff.inHours} ساعة';
  return 'الآن';
}

Widget _emptyBox(bool isDark, String msg) {
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
    decoration: BoxDecoration(
      color: isDark ? AppTheme.surfaceDark.withValues(alpha: 0.4) : Colors.white.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(25),
      border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
    ),
    child: Center(child: Text(msg, style: const TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.bold))),
  );
}

Widget _shimmer(bool isDark) {
  return Shimmer.fromColors(
    baseColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.shade200,
    highlightColor: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.grey.shade100,
    child: Container(height: 120, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(25))),
  );
}
