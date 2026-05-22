import 'package:flutter/material.dart';
import 'dart:ui' as ui;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shimmer/shimmer.dart';
import '../services/performance_service.dart';
import 'package:one_pixel/core/theme/app_theme.dart';

class PerformanceReportsScreen extends ConsumerWidget {
  const PerformanceReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(performanceStatsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        body: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            _buildSliverAppBar(isDark),
            statsAsync.when(
              loading: () => SliverToBoxAdapter(child: _buildLoading()),
              error: (e, _) => SliverFillRemaining(child: Center(child: Text('$e'))),
              data: (stats) => SliverToBoxAdapter(child: _buildContent(context, stats, isDark)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSliverAppBar(bool isDark) {
    return SliverAppBar(
      expandedHeight: 120,
      floating: false,
      pinned: true,
      backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
      elevation: 0,
      flexibleSpace: FlexibleSpaceBar(
        title: const Text('تقارير الأداء الذكي 📊', 
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: AppTheme.primaryColor)),
        centerTitle: true,
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppTheme.primaryColor.withValues(alpha: 0.05),
                isDark ? const Color(0xFF0F172A) : Colors.white,
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoading() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        children: List.generate(4, (index) => Container(
          height: 120,
          margin: const EdgeInsets.only(bottom: 20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(24),
          ),
        ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1500.ms)),
      ),
    );
  }

  Widget _buildContent(BuildContext context, Map<String, dynamic> stats, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildOverallProgress(context, stats, isDark),
          const SizedBox(height: 32),
          _buildSectionHeader('نظرة عامة على الإنجازات', Icons.analytics_outlined),
          const SizedBox(height: 16),
          _buildStatsGrid(stats, isDark),
          const SizedBox(height: 32),
          _buildSectionHeader('أحدث النشاطات الأكاديمية 🔔', Icons.history_toggle_off_rounded),
          const SizedBox(height: 16),
          _buildRecentActivity(stats, isDark),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AppTheme.primaryColor, size: 20),
        const SizedBox(width: 8),
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
      ],
    );
  }

  Widget _buildOverallProgress(BuildContext context, Map<String, dynamic> stats, bool isDark) {
    final int pct = stats['percentage'] ?? 0;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primaryColor, AppTheme.primaryColor.withBlue(200)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(35),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withValues(alpha: 0.4),
            blurRadius: 30,
            offset: const Offset(0, 15),
          )
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('مستوى التحصيل الدراسي', 
                  style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(pct > 80 ? 'أداء استثنائي! 🏆' : (pct > 50 ? 'تقدم مستمر 🚀' : 'بداية الطريق 💪'), 
                  style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                const SizedBox(height: 20),
                LayoutBuilder(
                  builder: (context, constraints) {
                    return Stack(
                      children: [
                        Container(
                          height: 10,
                          width: double.infinity,
                          decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10)),
                        ),
                        AnimatedContainer(
                          duration: 1.seconds,
                          height: 10,
                          width: constraints.maxWidth * (pct / 100),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [BoxShadow(color: Colors.white.withValues(alpha: 0.5), blurRadius: 10)],
                          ),
                        ),
                      ],
                    );
                  }
                ),
                const SizedBox(height: 12),
                Text('لقد حققت معدل نجاح $pct% في الاختبارات', 
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const SizedBox(width: 20),
          _buildCircularProgress(pct),
        ],
      ),
    ).animate().fadeIn(duration: 800.ms).slideY(begin: 0.1);
  }

  Widget _buildCircularProgress(int percentage) {
    return SizedBox(
      width: 85,
      height: 85,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: percentage / 100,
            strokeWidth: 8,
            backgroundColor: Colors.white24,
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
          ),
          Center(
            child: Text('$percentage%', 
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid(Map<String, dynamic> stats, bool isDark) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      childAspectRatio: 1.1,
      children: [
        _buildStatCard('الدورات النشطة', '${stats['courses']}', Icons.auto_stories_rounded, Colors.blue, isDark),
        _buildStatCard('الاختبارات المكتملة', '${stats['exams']}', Icons.quiz_rounded, Colors.purpleAccent, isDark),
        _buildStatCard('رصيد المحفظة', '${stats['balance']} ج.م', Icons.account_balance_wallet_rounded, Colors.teal, isDark),
        _buildStatCard('المهام اليومية', '9/12', Icons.task_alt_rounded, Colors.orangeAccent, isDark),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: color.withValues(alpha: 0.15), width: 1.5),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.05), blurRadius: 15, offset: const Offset(0, 8))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 22),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(fontSize: 11, color: isDark ? Colors.white38 : Colors.black45, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(delay: 200.ms).scale(begin: const Offset(0.95, 0.95));
  }

  Widget _buildRecentActivity(Map<String, dynamic> stats, bool isDark) {
    final acts = stats['activities'] as List;
    if (acts.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
        ),
        child: const Center(child: Text('لا توجد سجلات نشاط حالياً ✨', style: TextStyle(color: Colors.grey, fontSize: 13))),
      );
    }
    
    return Column(
      children: acts.map((a) => _buildActivityTile(
        a['title'] ?? 'تنبيه جديد', 
        a['created_at']?.toString() ?? '', 
        Icons.notifications_active_rounded, 
        AppTheme.primaryColor, 
        isDark
      )).toList(),
    ).animate().fadeIn(delay: 400.ms);
  }

  Widget _buildActivityTile(String title, String time, IconData icon, Color color, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(time.split('T')[0], style: TextStyle(fontSize: 10, color: isDark ? Colors.white38 : Colors.grey)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: isDark ? Colors.white10 : Colors.black12),
        ],
      ),
    );
  }
}
