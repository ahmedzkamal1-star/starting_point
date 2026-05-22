import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import '../screens/coupon_management_screen.dart';
import '../screens/admin_points_log_screen.dart';

class AdminRewardsTab extends StatefulWidget {
  const AdminRewardsTab({super.key});

  @override
  State<AdminRewardsTab> createState() => _AdminRewardsTabState();
}

class _AdminRewardsTabState extends State<AdminRewardsTab> {
  final _supabase = Supabase.instance.client;
  bool _isLoadingStats = true;
  int _activeCoupons = 0;
  int _redeemedCount = 0;
  double _totalPoints = 0;

  @override
  void initState() {
    super.initState();
    _fetchRealStats();
  }

  Future<void> _fetchRealStats() async {
    try {
      // 1. جلب الكوبونات النشطة
      final couponsRes = await _supabase
          .from('coupons')
          .select('id')
          .eq('is_active', true);
      
      // 2. جلب إجمالي عمليات الاستبدال
      final redeemedRes = await _supabase
          .from('my_coupons')
          .select('id');
      
      // 3. جلب إجمالي النقاط الموزعة
      final pointsRes = await _supabase
          .from('points_log')
          .select('amount');
      
      double total = 0;
      for (var p in pointsRes) {
        total += (p['amount'] ?? 0).toDouble();
      }

      if (mounted) {
        setState(() {
          _activeCoupons = couponsRes.length;
          // تحسين جلب الكاونت
          _redeemedCount = redeemedRes is List ? redeemedRes.length : (redeemedRes as dynamic).count ?? 0;
          _totalPoints = total;
          _isLoadingStats = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching rewards stats: $e');
      if (mounted) setState(() => _isLoadingStats = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'المتجر والمكافآت 🎁',
                    style: TextStyle(
                      fontSize: 28, 
                      fontWeight: FontWeight.w900, 
                      letterSpacing: -1,
                      color: isDark ? Colors.white : AppTheme.surfaceDark
                    ),
                  ).animate().fadeIn().slideX(begin: -0.2),
                  const SizedBox(height: 8),
                  Text(
                    'إدارة نظام النقاط، الهدايا، والمكافآت للطلاب المتميزين.',
                    style: TextStyle(color: isDark ? Colors.white70 : Colors.black54, fontSize: 14),
                  ).animate().fadeIn(delay: 100.ms),
                  const SizedBox(height: 32),
                  
                  _buildMainActions(context, isDark),
                  const SizedBox(height: 40),
                  
                  const Text(
                    'نظرة عامة على المكافآت 📊',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  _buildQuickStats(isDark),
                ],
              ),
            ),
          ),
          
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            sliver: SliverToBoxAdapter(
              child: _buildRecentActivitySection(isDark),
            ),
          ),
          
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }

  Widget _buildMainActions(BuildContext context, bool isDark) {
    final width = MediaQuery.of(context).size.width;
    final crossAxisCount = width > 1200 ? 3 : (width > 800 ? 2 : 1);
    
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: crossAxisCount,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      // ✅ زيادة الطول المخصص للبطاقات في الموبايل لمنع الـ Overflow
      childAspectRatio: width > 800 ? 2.8 : 3.0, 
      children: [
        _actionCard(
          context,
          title: 'المتجر العام',
          subtitle: 'إدارة السلع والهدايا المتاحة',
          icon: Icons.storefront_rounded,
          color: Colors.blue,
          onTap: () {},
          isDark: isDark,
        ),
        _actionCard(
          context,
          title: 'سجل النقاط',
          subtitle: 'متابعة نقاط الطلاب والهدايا',
          icon: Icons.stars_rounded,
          color: Colors.purple,
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminPointsLogScreen())),
          isDark: isDark,
        ),
      ],
    ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1);
  }

  Widget _actionCard(BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
        boxShadow: [
          if (!isDark) BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 15, offset: const Offset(0, 8)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12), // ✅ إضافة Padding رأسي لضمان التمركز
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          title, 
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: -0.3)
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle, 
                        style: TextStyle(fontSize: 10, color: isDark ? Colors.white38 : Colors.grey.shade600, fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.arrow_forward_ios_rounded, size: 12, color: isDark ? Colors.white24 : Colors.grey.shade300),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickStats(bool isDark) {
    if (_isLoadingStats) {
      return const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()));
    }
    
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _statItem('كوبونات نشطة', '$_activeCoupons', Icons.check_circle_rounded, Colors.green, isDark),
          const SizedBox(width: 12),
          _statItem('تم استبداله', '$_redeemedCount', Icons.shopping_cart_rounded, Colors.blue, isDark),
          const SizedBox(width: 12),
          _statItem('نقاط موزعة', _formatPoints(_totalPoints), Icons.generating_tokens_rounded, Colors.orange, isDark),
        ],
      ),
    ).animate().fadeIn(delay: 300.ms);
  }

  String _formatPoints(double pts) {
    if (pts >= 1000) {
      return '${(pts / 1000).toStringAsFixed(1)}K';
    }
    return pts.toInt().toString();
  }

  Widget _statItem(String label, String val, IconData icon, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
        boxShadow: [
          if (!isDark) BoxShadow(color: color.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(val, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: -0.5)),
              Text(label, style: TextStyle(fontSize: 9, color: isDark ? Colors.white38 : Colors.grey.shade600, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRecentActivitySection(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('أحدث عمليات الاستبدال ⏱️', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: Supabase.instance.client
              .from('my_coupons')
              .stream(primaryKey: ['id'])
              .order('purchased_at', ascending: false)
              .limit(5),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            if (snapshot.data!.isEmpty) return const Center(child: Text('لا توجد عمليات استبدال بعد'));
            
            return Column(
              children: snapshot.data!.map((item) => _activityItem(item, isDark)).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _activityItem(Map<String, dynamic> item, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: Colors.blue.withValues(alpha: 0.1),
            child: const Icon(Icons.person_rounded, color: Colors.blue, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('طالب استبدل نقاطاً', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                Text('كود: ${item['code']}', style: TextStyle(fontSize: 11, color: Colors.grey[500])),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
            child: const Text('ناجح ✅', style: TextStyle(color: Colors.green, fontSize: 10, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
