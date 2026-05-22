import 'package:flutter/material.dart';
import 'dart:ui' as ui;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../auth/providers/auth_provider.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/widgets/shimmer_loading.dart';

class StudentReportScreen extends ConsumerWidget {
  const StudentReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = ref.watch(userModelProvider).valueOrNull;
    final uid = Supabase.instance.client.auth.currentUser?.id;

    if (uid == null) {
      return const Scaffold(body: Center(child: Text('يرجى تسجيل الدخول 🔒')));
    }

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        body: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            _buildAppBar(isDark),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSummarySection(context, isDark, uid, user),
                    const SizedBox(height: 32),
                    _buildSectionHeader('تقدمك في الكورسات 📈', isDark),
                    const SizedBox(height: 16),
                    _buildCourseProgressList(context, isDark, uid, user),
                    const SizedBox(height: 32),
                    _buildSectionHeader('نشاطك الأسبوعي 📊', isDark),
                    const SizedBox(height: 16),
                    _buildActivityChart(isDark),
                    const SizedBox(height: 32),
                    _buildSectionHeader('توصيات ذكية ✨', isDark),
                    const SizedBox(height: 16),
                    _buildSmartRecommendations(isDark),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(bool isDark) {
    return SliverAppBar(
      expandedHeight: 120,
      pinned: true,
      centerTitle: true,
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      foregroundColor: isDark ? Colors.white : Colors.black,
      elevation: 0,
      flexibleSpace: FlexibleSpaceBar(
        title: const Text('تقارير الإنجاز 📊', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        centerTitle: true,
      ),
    );
  }

  Widget _buildSectionHeader(String title, bool isDark) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: isDark ? Colors.white : Colors.black87,
      ),
    ).animate().fadeIn().slideX(begin: -0.1);
  }

  Widget _buildSummarySection(BuildContext context, bool isDark, String uid, dynamic user) {
    final coursesSubset = user?.enrolledCourses.take(10).toList() ?? [];

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client
          .from('courses')
          .stream(primaryKey: ['id'])
          .inFilter('id', coursesSubset.isEmpty ? ['dummy'] : coursesSubset),
      builder: (context, snapshot) {
        final enrolled = snapshot.hasData ? snapshot.data!.length : 0;
        final completed = user?.completedItems?.length ?? 0;
        
        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 1.3,
          children: [
            _statCard('الكورسات', '$enrolled', Colors.blue, Icons.auto_stories_rounded, isDark),
            _statCard('المهام المنجزة', '$completed', Colors.green, Icons.task_alt_rounded, isDark),
            _statCard('النقاط', '${user?.points ?? 0}', Colors.amber, Icons.stars_rounded, isDark),
            _statCard('المستوى', user?.points != null && user!.points > 1000 ? 'متقدم' : 'مبتدئ', Colors.purple, Icons.trending_up_rounded, isDark),
          ],
        );
      },
    );
  }

  Widget _statCard(String title, String val, Color color, IconData icon, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.1)),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 12),
          Text(val, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87)),
          const SizedBox(height: 2),
          Text(title, style: TextStyle(fontSize: 11, color: Colors.grey.shade500, fontWeight: FontWeight.bold)),
        ],
      ),
    ).animate().fadeIn().scale(delay: 200.ms);
  }

  Widget _buildCourseProgressList(BuildContext context, bool isDark, String uid, dynamic user) {
    final coursesSubset = user?.enrolledCourses.take(10).toList() ?? [];

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client
          .from('courses')
          .stream(primaryKey: ['id'])
          .inFilter('id', coursesSubset.isEmpty ? ['dummy'] : coursesSubset),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Column(
              children: [
                Icon(Icons.rocket_launch_rounded, size: 48, color: Colors.grey),
                SizedBox(height: 16),
                Text('ابدأ رحلتك التعليمية الآن!', style: TextStyle(color: Colors.grey)),
              ],
            ),
          );
        }

        return Column(
          children: snapshot.data!.map((data) {
            final completedItems = user?.completedItems ?? [];
            final weeks = (data['weeks'] as List? ?? []);
            final allItems = weeks.expand((w) => (w['items'] as List? ?? [])).toList();
            final completedCount = allItems.where((item) => 
              completedItems.contains('${data['id']}_${item['id']}')
            ).length;
            final progress = allItems.isEmpty ? 0.0 : completedCount / allItems.length;

            return Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10)],
              ),
              child: Row(
                children: [
                  Container(
                    width: 50, height: 50,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: AppTheme.primaryColor.withValues(alpha: 0.1),
                    ),
                    child: data['cover_image_url'] != null || data['coverImageUrl'] != null
                      ? ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.network(data['cover_image_url'] ?? data['coverImageUrl'], fit: BoxFit.cover))
                      : const Icon(Icons.class_rounded, color: AppTheme.primaryColor),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(data['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LinearProgressIndicator(
                            value: progress,
                            backgroundColor: isDark ? Colors.white10 : Colors.grey.shade100,
                            valueColor: const AlwaysStoppedAnimation(AppTheme.primaryColor),
                            minHeight: 6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Text('${(progress * 100).toInt()}%', style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryColor, fontSize: 13)),
                ],
              ),
            ).animate().fadeIn().slideY(begin: 0.1);
          }).toList(),
        );
      },
    );
  }

  Widget _buildActivityChart(bool isDark) {
    final days = ['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'];
    final heights = [0.4, 0.8, 0.6, 0.9, 0.5, 0.3, 0.7];

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('ساعات التركيز ⏱️', style: TextStyle(fontWeight: FontWeight.bold)),
              Text('آخر 7 أيام', style: TextStyle(color: Colors.grey.shade500, fontSize: 11)),
            ],
          ),
          const SizedBox(height: 32),
          SizedBox(
            height: 120,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(7, (i) => Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    width: 20,
                    height: heights[i] * 80,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppTheme.primaryColor, AppTheme.primaryColor.withValues(alpha: 0.5)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: BorderRadius.circular(6),
                      boxShadow: [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.2), blurRadius: 4)],
                    ),
                  ).animate().scaleY(delay: (i * 100).ms, duration: 600.ms, begin: 0, curve: Curves.easeOutBack),
                  const SizedBox(height: 12),
                  Text(days[i], style: TextStyle(fontSize: 10, color: Colors.grey.shade500, fontWeight: FontWeight.bold)),
                ],
              )),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSmartRecommendations(bool isDark) {
    final recommendations = [
      {'text': 'لقد أكملت 3 دروس اليوم، رائع! خذ قسطاً من الراحة ☕', 'icon': Icons.coffee_rounded},
      {'text': 'تحتاج لمراجعة درس "التفاضل"، مستواك فيه 40% 📖', 'icon': Icons.menu_book_rounded},
      {'text': 'أنت ضمن أفضل 10% من الطلاب هذا الأسبوع 🏆', 'icon': Icons.emoji_events_rounded},
    ];

    return Column(
      children: recommendations.asMap().entries.map((entry) {
        final rec = entry.value;
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: (entry.key == 0 ? Colors.blue : (entry.key == 1 ? Colors.orange : Colors.green)).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: (entry.key == 0 ? Colors.blue : (entry.key == 1 ? Colors.orange : Colors.green)).withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              Icon(rec['icon'] as IconData, color: (entry.key == 0 ? Colors.blue : (entry.key == 1 ? Colors.orange : Colors.green)), size: 20),
              const SizedBox(width: 16),
              Expanded(child: Text(rec['text'] as String, style: const TextStyle(fontSize: 13, height: 1.4))),
            ],
          ),
        ).animate().fadeIn(delay: (entry.key * 200).ms).slideX(begin: 0.1);
      }).toList(),
    );
  }
}
