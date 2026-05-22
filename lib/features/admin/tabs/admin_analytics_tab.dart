import 'package:flutter/material.dart';
import 'dart:ui' as ui;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'dart:math' as math;
import 'package:intl/intl.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/theme/app_theme.dart';

// ═══════════════════════════════════════════════════════════════
// 🎨 AdminAnalyticsTab - تصميم حديث احترافي
// ═══════════════════════════════════════════════════════════════

class AdminAnalyticsTab extends StatefulWidget {
  const AdminAnalyticsTab({super.key});

  @override
  State<AdminAnalyticsTab> createState() => _AdminAnalyticsTabState();
}

class _AdminAnalyticsTabState extends State<AdminAnalyticsTab> with SingleTickerProviderStateMixin {
  final _supabase = Supabase.instance.client;
  bool _isLoading = true;
  late AnimationController _chartAnimController;
  
  // ✅ Responsive layout
  late bool _isTablet;
  late bool _isPhone;

  Map<String, dynamic> _stats = {
    'total_revenue': 0.0,
    'total_users': 0,
    'total_courses': 0,
    'active_communities': 0,
    'weekly_sales': <double>[0, 0, 0, 0, 0, 0, 0],
    'top_courses': <MapEntry<String, int>>[],
    'engagement_rate': 0.0,
    'growth_rate': 0.0,
  };


  @override
  void initState() {
    super.initState();
    _chartAnimController = AnimationController(vsync: this, duration: 1500.ms);
    _fetchAnalytics();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width = MediaQuery.of(context).size.width;
    _isTablet = width > 800;
    _isPhone = width < 600;
  }

  Future<void> _fetchAnalytics() async {
    try {
      final usersRes = await _supabase.from('profiles').select('id');
      final coursesRes = await _supabase.from('courses').select('id');
      final groupsRes = await _supabase.from('chat_groups').select('id');

      final usersCount = usersRes.length;
      final coursesCount = coursesRes.length;
      final groupsCount = groupsRes.length;

      final now = DateTime.now();
      final weekAgo = now.subtract(const Duration(days: 7));

      final transactions = await _supabase
          .from('transactions')
          .select()
          .gte('timestamp', weekAgo.toIso8601String());

      double totalRev = 0;
      List<double> weeklyData = List.filled(7, 0.0);

      for (var tx in transactions) {
        final amt = (tx['amount'] as num).toDouble();
        totalRev += amt;

        final txDate = DateTime.parse(tx['timestamp']);
        final dayIndex = 6 - now.difference(txDate).inDays;
        if (dayIndex >= 0 && dayIndex < 7) {
          weeklyData[dayIndex] += amt;
        }
      }

      Map<String, int> courseSales = {};
      for (var tx in transactions) {
        final name = tx['item_name'] ?? 'كورس';
        courseSales[name] = (courseSales[name] ?? 0) + 1;
      }

      var sortedCourses = courseSales.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      // ✅ حساب معدلات النمو
      final growthRate = _calculateGrowth(weeklyData);
      final engagementRate = _calculateEngagement(transactions);

      if (mounted) {
        setState(() {
          _stats = {
            'total_revenue': totalRev,
            'total_users': usersCount,
            'total_courses': coursesCount,
            'active_communities': groupsCount,
            'weekly_sales': weeklyData,
            'top_courses': sortedCourses.take(5).toList(),
            'engagement_rate': engagementRate.toDouble(),
            'growth_rate': growthRate.toDouble(),
          };
          _isLoading = false;
        });
        _chartAnimController.forward();
      }
    } catch (e) {
      debugPrint('Analytics Error: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  double _calculateGrowth(List<double> data) {
    if (data.length < 2) return 0;
    final firstHalf = data.sublist(0, 3).reduce((a, b) => a + b);
    final secondHalf = data.sublist(3).reduce((a, b) => a + b);
    if (firstHalf == 0) return 0;
    return ((secondHalf - firstHalf) / firstHalf) * 100;
  }

  double _calculateEngagement(List<dynamic> transactions) {
    final avgTransaction = transactions.isEmpty
        ? 0.0
        : transactions
                .map((t) => (t['amount'] as num).toDouble())
                .reduce((a, b) => a + b) /
            transactions.length;
    return math.min<double>((avgTransaction / 100) * 100, 100.0);
  }

  @override
  void dispose() {
    _chartAnimController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_isLoading) {
      return _buildLoadingState(isDark);
    }

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        body: _buildAnalyticsView(isDark),
      ),
    );
  }

  Widget _buildAnalyticsView(bool isDark) {
    return RefreshIndicator(
      onRefresh: _fetchAnalytics,
      color: AppTheme.primaryColor,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bool isWide = constraints.maxWidth > 900;
          final bool isUltraWide = constraints.maxWidth > 1400;

          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: isWide ? 32 : 16),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _buildHeader(isDark),
                    const SizedBox(height: 32),
                    _buildQuickStats(isDark),
                    const SizedBox(height: 32),
                    
                    if (isWide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 3, child: _buildSalesChart(isDark)),
                          const SizedBox(width: 24),
                          Expanded(flex: 2, child: _buildTopCourses(isDark)),
                        ],
                      )
                    else ...[
                      _buildSalesChart(isDark),
                      const SizedBox(height: 32),
                      _buildTopCourses(isDark),
                    ],

                    const SizedBox(height: 32),
                    
                    if (_isPhone) ...[
                      _buildGrowthCard(isDark),
                      const SizedBox(height: 24),
                      _buildEngagementCard(isDark),
                    ] else
                      Row(
                        children: [
                          Expanded(child: _buildGrowthCard(isDark)),
                          const SizedBox(width: 24),
                          Expanded(child: _buildEngagementCard(isDark)),
                          if (isUltraWide) ...[
                            const SizedBox(width: 24),
                            Expanded(child: _buildInsightsCard(isDark)),
                          ],
                        ],
                      ),

                    if (!isUltraWide) ...[
                      const SizedBox(height: 32),
                      _buildInsightsCard(isDark),
                    ],
                    
                    const SizedBox(height: 120),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'أدوات التحليل 📊',
              style: TextStyle(
                fontSize: _isPhone ? 20 : 28,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
            SizedBox(height: _isPhone ? 4 : 8),
            Text(
              'نظرة شاملة على أداء منصتك',
              style: TextStyle(
                color: isDark ? Colors.white54 : Colors.black45,
                fontSize: _isPhone ? 11 : 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppTheme.primaryColor.withValues(alpha: 0.2),
                AppTheme.primaryColor.withValues(alpha: 0.05),
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppTheme.primaryColor.withValues(alpha: 0.3),
            ),
          ),
          child: Icon(
            Icons.analytics_rounded,
            color: AppTheme.primaryColor,
            size: _isPhone ? 20 : 24,
          ),
        ),
      ],
    )
        .animate()
        .fadeIn(duration: 500.ms)
        .slideX(begin: -0.2, curve: Curves.easeOutCubic);
  }

  Widget _buildQuickStats(bool isDark) {
    final stats = [
      (
        title: 'إجمالي المبيعات 💸',
        value: '${_stats['total_revenue'].toStringAsFixed(0)} ج.م',
        icon: Icons.account_balance_wallet_rounded,
        color: const Color(0xFF10B981), // Emerald
        delay: 100
      ),
      (
        title: 'الطلاب الجدد 👥',
        value: '${_stats['total_users']}',
        icon: Icons.person_add_alt_1_rounded,
        color: const Color(0xFF0EA5E9), // Sky Blue
        delay: 200
      ),
      (
        title: 'الكورسات المتاحة 📚',
        value: '${_stats['total_courses']}',
        icon: Icons.auto_stories_rounded,
        color: const Color(0xFFF59E0B), // Amber
        delay: 300
      ),
      (
        title: 'مجتمعات نشطة 💬',
        value: '${_stats['active_communities']}',
        icon: Icons.groups_2_rounded,
        color: const Color(0xFF8B5CF6), // Violet
        delay: 400
      ),
    ];

    return GridView.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: _isPhone ? 2 : (_isTablet ? 4 : 2),
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: _isPhone ? 1.4 : 2.0, // ✅ Optimized for mobile/tablet
      ),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: stats.length,
      itemBuilder: (context, index) {
        final stat = stats[index];
        return _StatCard(
          title: stat.title,
          value: stat.value,
          icon: stat.icon,
          color: stat.color,
          isDark: isDark,
          delay: stat.delay,
        );
      },
    );
  }

  Widget _buildSalesChart(bool isDark) {
    final data = (_stats['weekly_sales'] as List?)?.cast<double>() ?? [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0];
    final maxVal = data.isEmpty || data.reduce(math.max) == 0
        ? 1.0
        : data.reduce(math.max);

    final growthRate = (_stats['growth_rate'] as num?)?.toDouble() ?? 0.0;
    final isPositive = growthRate >= 0;

    return Container(
      padding: EdgeInsets.all(_isPhone ? 16 : 24),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.02) : Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          if (!isDark) BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 20, offset: const Offset(0, 10)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'أداء المبيعات 📈',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: _isPhone ? 14 : 16,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  SizedBox(height: _isPhone ? 4 : 6),
                  Text(
                    'آخر 7 أيام',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? Colors.white54 : Colors.black45,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isPositive
                      ? const Color(0xFF10B981).withValues(alpha: 0.1)
                      : Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isPositive
                        ? const Color(0xFF10B981).withValues(alpha: 0.3)
                        : Colors.red.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isPositive ? Icons.arrow_upward : Icons.arrow_downward,
                      size: 14,
                      color:
                          isPositive ? const Color(0xFF10B981) : Colors.red,
                    ),
                    SizedBox(width: _isPhone ? 4 : 6),
                    Text(
                      '${growthRate.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color:
                            isPositive ? const Color(0xFF10B981) : Colors.red,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: _isPhone ? 20 : 28),

          // Chart
          SizedBox(
            height: _isPhone ? 180 : 200,
            child: _AnimatedBarChart(
              data: data,
              maxValue: maxVal,
              animationController: _chartAnimController,
              isDark: isDark,
            ),
          ),
        ],
      ),
    )
        .animate()
        .fadeIn(duration: 700.ms, delay: 200.ms)
        .slideY(begin: 0.1);
  }

  Widget _buildGrowthCard(bool isDark) {
    final growth = (_stats['growth_rate'] as num?)?.toDouble() ?? 0.0;

    return Container(
      padding: EdgeInsets.all(_isPhone ? 16 : 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF06B6D4).withValues(alpha: 0.15),
            const Color(0xFF0891B2).withValues(alpha: 0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.trending_up_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          SizedBox(height: _isPhone ? 12 : 16),
          Text(
            'معدل النمو',
            style: TextStyle(
              color: Colors.white70,
              fontSize: _isPhone ? 11 : 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: _isPhone ? 6 : 8),
          Text(
            '${growth.toStringAsFixed(1)}%',
            style: TextStyle(
              color: Colors.white,
              fontSize: _isPhone ? 24 : 28,
              fontWeight: FontWeight.w900,
            ),
          ),
          SizedBox(height: _isPhone ? 12 : 16),
          Text(
            growth >= 0
                ? 'نمو إيجابي هذا الأسبوع 🚀'
                : 'انخفاض طفيف في المبيعات',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: _isPhone ? 10 : 11,
              height: 1.4,
            ),
          ),
        ],
      ),
    )
        .animate()
        .fadeIn(duration: 700.ms, delay: 300.ms)
        .slideY(begin: 0.15);
  }

  Widget _buildEngagementCard(bool isDark) {
    final engagement = (_stats['engagement_rate'] as num?)?.toDouble() ?? 0.0;

    return Container(
      padding: EdgeInsets.all(_isPhone ? 16 : 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF8B5CF6).withValues(alpha: 0.15),
            const Color(0xFF7C3AED).withValues(alpha: 0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.bolt_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          SizedBox(height: _isPhone ? 12 : 16),
          Text(
            'معدل التفاعل',
            style: TextStyle(
              color: Colors.white70,
              fontSize: _isPhone ? 11 : 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: _isPhone ? 6 : 8),
          Text(
            '${engagement.toStringAsFixed(1)}%',
            style: TextStyle(
              color: Colors.white,
              fontSize: _isPhone ? 24 : 28,
              fontWeight: FontWeight.w900,
            ),
          ),
          SizedBox(height: _isPhone ? 12 : 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: engagement / 100,
              minHeight: 4,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          SizedBox(height: _isPhone ? 10 : 12),
          Text(
            'تفاعل ممتاز من الطلاب 🔥',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: _isPhone ? 10 : 11,
            ),
          ),
        ],
      ),
    )
        .animate()
        .fadeIn(duration: 700.ms, delay: 400.ms)
        .slideY(begin: 0.15);
  }

  Widget _buildTopCourses(bool isDark) {
    final courses = (_stats['top_courses'] as List?)?.cast<MapEntry<String, int>>() ?? [];

    return Container(
      padding: EdgeInsets.all(_isPhone ? 16 : 20),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.05)
              : Colors.black.withValues(alpha: 0.04),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'الكورسات الأكثر مبيعاً 🏆',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: _isPhone ? 14 : 16,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          SizedBox(height: _isPhone ? 16 : 20),
          if (courses.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'لا توجد بيانات متاحة',
                  style: TextStyle(
                    color: isDark ? Colors.white38 : Colors.black26,
                    fontSize: 12,
                  ),
                ),
              ),
            )
          else
            ...List.generate(
              courses.length,
              (index) => _CourseRow(
                name: courses[index].key,
                sales: courses[index].value,
                rank: index + 1,
                isDark: isDark,
                delay: 500 + (index * 100),
              ),
            ),
        ],
      ),
    )
        .animate()
        .fadeIn(duration: 700.ms, delay: 500.ms)
        .slideY(begin: 0.15);
  }

  Widget _buildInsightsCard(bool isDark) {
    return Container(
      padding: EdgeInsets.all(_isPhone ? 16 : 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFFF59E0B).withValues(alpha: 0.95),
            const Color(0xFFD97706),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.lightbulb_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          SizedBox(height: _isPhone ? 12 : 16),
          Text(
            'رؤى مهمة',
            style: TextStyle(
              color: Colors.white70,
              fontSize: _isPhone ? 11 : 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: _isPhone ? 8 : 12),
          Text(
            'تحسّن ملحوظ',
            style: TextStyle(
              color: Colors.white,
              fontSize: _isPhone ? 18 : 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          SizedBox(height: _isPhone ? 12 : 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            child: Text(
              'طلابك أصبحوا أكثر نشاطاً في آخر 7 أيام. استمر في هذا الأداء الرائع! 🌟',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: _isPhone ? 10 : 11,
                height: 1.5,
              ),
            ),
          ),
          SizedBox(height: _isPhone ? 12 : 16),
          GestureDetector(
            onTap: () {},
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Text(
                    'عرض التفاصيل',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(width: 6),
                  Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 14),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
  Widget _buildLoadingState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: AppTheme.primaryColor),
          const SizedBox(height: 16),
          Text('جاري تحليل البيانات... 📊', 
            style: TextStyle(
              color: isDark ? Colors.white : Colors.black87, 
              fontWeight: FontWeight.w900,
              fontSize: 16
            )
          ),
        ],
      ),
    );
  }

  Widget _buildSupportCenterView(bool isDark) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isWide = constraints.maxWidth > 800;
        
        return Column(
          children: [
            _buildSupportStatsHeader(isDark),
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: _supabase.from('course_complaints').stream(primaryKey: ['id']).order('created_at', ascending: false),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.mark_chat_read_rounded, size: 80, color: AppTheme.primaryColor.withValues(alpha: 0.2)),
                          const SizedBox(height: 16),
                          const Text('لا توجد شكاوى أو ملاحظات حالياً ✨', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                        ],
                      ),
                    );
                  }

                  final complaints = snapshot.data!;
                  
                  if (isWide) {
                    return GridView.builder(
                      padding: const EdgeInsets.all(32),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: constraints.maxWidth > 1200 ? 3 : 2,
                        crossAxisSpacing: 24,
                        mainAxisSpacing: 24,
                        childAspectRatio: 1.2,
                      ),
                      itemCount: complaints.length,
                      itemBuilder: (context, index) {
                        return _buildComplaintCard(complaints[index], isDark);
                      },
                    );
                  }
                  
                  return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: complaints.length,
                    itemBuilder: (context, index) {
                      final complaint = complaints[index];
                      return _buildComplaintCard(complaint, isDark);
                    },
                  );
                },
              ),
            ),
          ],
        );
      }
    );
  }

  Widget _buildSupportStatsHeader(bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      margin: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.2), shape: BoxShape.circle),
            child: const Icon(Icons.support_agent_rounded, color: AppTheme.primaryColor),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('مركز دعم الطلاب 🛡️', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                Text('راقب شكاوى ومقترحات الطلاب لتحسين جودة المحتوى', style: TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComplaintCard(Map<String, dynamic> complaint, bool isDark) {
    final date = DateTime.tryParse(complaint['created_at'] ?? '')?.toLocal() ?? DateTime.now();
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark 
            ? [Colors.white.withValues(alpha: 0.05), Colors.transparent]
            : [Colors.black.withValues(alpha: 0.02), Colors.transparent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05), width: 1.5),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                child: Text(complaint['student_name']?[0] ?? '؟', style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(complaint['student_name'] ?? 'طالب مجهول', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                    Text(DateFormat('yyyy/MM/dd - HH:mm').format(date), style: const TextStyle(fontSize: 10, color: Colors.grey)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                child: const Text('شكوى ✉️', style: TextStyle(color: Colors.red, fontSize: 10, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            width: double.infinity,
            decoration: BoxDecoration(
              color: isDark ? Colors.black26 : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              complaint['message'] ?? '',
              style: TextStyle(height: 1.5, color: isDark ? Colors.white70 : Colors.black87),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () => _deleteComplaint(complaint['id']),
                icon: const Icon(Icons.check_circle_outline, size: 18, color: Colors.green),
                label: const Text('تم الحل', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () => _replyToComplaint(complaint),
                icon: const Icon(Icons.reply_rounded, size: 18),
                label: const Text('رد'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn().slideY(begin: 0.1);
  }
  void _replyToComplaint(Map<String, dynamic> complaint) {
    showSuccessSnackBar(context, 'قريباً: الرد المباشر عبر الإشعارات 📩');
  }

  Future<void> _deleteComplaint(String id) async {
    try {
      await _supabase.from('course_complaints').delete().eq('id', id);
      if (mounted) showSuccessSnackBar(context, 'تم حذف الشكوى بنجاح ✨');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل حذف الشكوى: $e');
    }
  }
}

// ═══════════════════════════════════════════════════════════════
// 🎨 Custom Widgets
// ═══════════════════════════════════════════════════════════════

class _StatCard extends StatefulWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final bool isDark;
  final int delay;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.isDark,
    required this.delay,
  });

  @override
  State<_StatCard> createState() => _StatCardState();
}

class _StatCardState extends State<_StatCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: () {},
        child: AnimatedContainer(
          duration: 300.ms,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: widget.isDark 
                ? [widget.color.withValues(alpha: 0.25), widget.color.withValues(alpha: 0.05)]
                : [widget.color.withValues(alpha: 0.15), widget.color.withValues(alpha: 0.02)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: widget.color.withValues(alpha: 0.3),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: widget.isDark ? 0.15 : 0.05),
                blurRadius: _isHovered ? 25 : 12,
                offset: Offset(0, _isHovered ? 10 : 5),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -10, top: -10,
                child: Icon(widget.icon, size: 60, color: widget.color.withValues(alpha: 0.03)),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: widget.color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: widget.color.withValues(alpha: 0.1)),
                    ),
                    child: Icon(widget.icon, color: widget.color, size: 22),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          widget.title,
                          style: TextStyle(
                            fontSize: 10,
                            color: widget.isDark ? Colors.white38 : Colors.grey.shade600,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            widget.value,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: widget.isDark ? Colors.white : Colors.black87,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    )
        .animate()
        .fadeIn(duration: 500.ms, delay: Duration(milliseconds: widget.delay))
        .scale(begin: const Offset(0.95, 0.95), curve: Curves.easeOutBack);
  }
}

class _AnimatedBarChart extends StatelessWidget {
  final List<double> data;
  final double maxValue;
  final AnimationController animationController;
  final bool isDark;

  const _AnimatedBarChart({
    required this.data,
    required this.maxValue,
    required this.animationController,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final isPhone = MediaQuery.of(context).size.width < 600;
    final days = ['السبت', 'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة'];

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(7, (i) {
        final height = maxValue == 0 ? 0.0 : (data[i] / maxValue) * 140;

        return Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (data[i] > 0)
              AnimatedBuilder(
                animation: animationController,
                builder: (context, child) {
                  return Text(
                    '${(data[i] * animationController.value).toInt()}',
                    style: TextStyle(
                      fontSize: isPhone ? 8 : 10,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF6366F1),
                    ),
                  );
                },
              ),
            SizedBox(height: data[i] > 0 ? 4 : 0),
            AnimatedBuilder(
              animation: animationController,
              builder: (context, child) {
                return Container(
                  width: isPhone ? 18 : 24,
                  height: (height * animationController.value).clamp(0, 140),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF6366F1), // Indigo
                        const Color(0xFF4F46E5), // Indigo Darker
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF6366F1).withValues(alpha: 0.2),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                );
              },
            ),
            SizedBox(height: isPhone ? 6 : 8),
            Text(
              days[i],
              style: TextStyle(
                fontSize: isPhone ? 9 : 10,
                color: isDark ? Colors.white54 : Colors.black45,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _CourseRow extends StatefulWidget {
  final String name;
  final int sales;
  final int rank;
  final bool isDark;
  final int delay;

  const _CourseRow({
    required this.name,
    required this.sales,
    required this.rank,
    required this.isDark,
    required this.delay,
  });

  @override
  State<_CourseRow> createState() => _CourseRowState();
}

class _CourseRowState extends State<_CourseRow> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final rankEmojis = ['🥇', '🥈', '🥉', '⭐', '✨'];

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: 300.ms,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _isHovered
              ? (widget.isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.black.withValues(alpha: 0.02))
              : null,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _isHovered
                ? (widget.isDark
                    ? Colors.white.withValues(alpha: 0.1)
                    : Colors.black.withValues(alpha: 0.05))
                : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Text(
              rankEmojis[widget.rank - 1],
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.name,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color:
                          widget.isDark ? Colors.white : Colors.black87,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: MediaQuery.of(context).size.width < 600 ? 2 : 4),
                  Text(
                    '${widget.sales} عملية بيع',
                    style: TextStyle(
                      fontSize: 10,
                      color: widget.isDark ? Colors.white54 : Colors.black45,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFF6366F1).withValues(alpha: 0.2),
                ),
              ),
              child: Text(
                '${widget.sales}',
                style: const TextStyle(
                  color: Color(0xFF6366F1),
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    )
        .animate()
        .fadeIn(duration: 500.ms, delay: Duration(milliseconds: widget.delay))
        .slideX(begin: -0.1, curve: Curves.easeOutCubic);
  }
}
