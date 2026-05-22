import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/route_transitions.dart';
import 'public_profile_screen.dart';

class LeaderboardScreen extends StatelessWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: const Text('لوحة الشرف 🏆', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: isDark ? Colors.white : Colors.black,
      ),
      body: Stack(
        children: [
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: Supabase.instance.client.from('profiles')
                .stream(primaryKey: ['id'])
                .eq('role', 'student'), // فلترة الطلاب فقط
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                 return Center(child: Text('خطأ في الاتصال: ${snapshot.error}'));
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              
              var students = snapshot.data ?? [];
              if (students.isEmpty) return const Center(child: Text('لا يوجد طلاب حالياً'));
    
              // الترتيب يدوياً لضمان العمل الصحيح
              students.sort((a, b) => (b['points'] ?? 0).compareTo(a['points'] ?? 0));
    
              final currentUserId = Supabase.instance.client.auth.currentUser?.id;
              final userIndex = students.indexWhere((s) => (s['id'] ?? s['uid']) == currentUserId);
              final userRank = userIndex != -1 ? userIndex + 1 : null;
              final userPoints = userIndex != -1 ? students[userIndex]['points'] : 0;
    
              return Stack(
                children: [
                  CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: _buildTopThree(context, students.take(3).toList(), isDark),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 150), // Added padding for bottom card
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              if (index + 3 >= students.length) return const SizedBox.shrink();
                              final student = students[index + 3];
                              return _buildStudentTile(context, student, index + 4, isDark);
                            },
                            childCount: students.length > 3 ? students.length - 3 : 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (userRank != null && students.length > 3)
                    Positioned(
                      bottom: 20,
                      left: 20,
                      right: 20,
                      child: _buildCurrentUserRankCard(userRank, userPoints, isDark),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentUserRankCard(int rank, int points, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primaryColor, AppTheme.primaryColor.withValues(alpha: 0.8)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withValues(alpha: 0.4),
            blurRadius: 20,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Text(
              '#$rank',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18),
            ),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('ترتيبك الحالي', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                Text('أنت تبلي بلاءً حسناً! 🚀', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('$points', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
              const Text('نقطة', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    ).animate().slideY(begin: 1, duration: 600.ms, curve: Curves.easeOutBack);
  }

  Widget _buildTopThree(BuildContext context, List<Map<String, dynamic>> top, bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 20, 10, 40),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark 
            ? [AppTheme.primaryColor.withValues(alpha: 0.2), Colors.transparent]
            : [AppTheme.primaryColor.withValues(alpha: 0.1), Colors.transparent],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(40)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (top.length > 1) Expanded(child: _buildTopIcon(context, top[1], 2, 75)),
          if (top.isNotEmpty) Expanded(child: _buildTopIcon(context, top[0], 1, 100)),
          if (top.length > 2) Expanded(child: _buildTopIcon(context, top[2], 3, 75)),
        ],
      ),
    );
  }

  Widget _buildTopIcon(BuildContext context, Map<String, dynamic> student, int rank, double size) {
    final color = rank == 1 ? Colors.amber : (rank == 2 ? const Color(0xFFC0C0C0) : const Color(0xFFCD7F32));
    final crown = rank == 1 ? '👑' : (rank == 2 ? '🥈' : '🥉');
    
    return GestureDetector(
      onTap: () => Navigator.push(context, AppTransitions.fadeScaleRoute(PublicProfileScreen(userId: student['id'] ?? student['uid']))),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(crown, style: const TextStyle(fontSize: 24)).animate(onPlay: (c) => c.repeat()).scale(duration: 1.seconds, curve: Curves.easeInOut).moveY(begin: -5, end: 0),
          const SizedBox(height: 4),
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: color, width: 4),
                  boxShadow: [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 15, spreadRadius: 2)],
                ),
                child: CircleAvatar(
                  backgroundColor: Colors.grey.shade200,
                  backgroundImage: student['photo_url'] != null ? NetworkImage(student['photo_url']) : null,
                  child: student['photo_url'] == null ? Icon(Icons.person, color: Colors.grey, size: size * 0.5) : null,
                ),
              ),
              Positioned(
                bottom: -5,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 4)],
                  ),
                  child: Text('$rank', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            student['name'] ?? 'طالب', 
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text('${student['points']} ن', style: const TextStyle(color: AppTheme.primaryColor, fontSize: 11, fontWeight: FontWeight.bold)),
          ),
        ],
      ).animate().fadeIn(duration: 600.ms).scale(begin: const Offset(0.8, 0.8)),
    );
  }

  Widget _buildStudentTile(BuildContext context, Map<String, dynamic> student, int rank, bool isDark) {
    return InkWell(
      onTap: () => Navigator.push(context, AppTransitions.fadeScaleRoute(PublicProfileScreen(userId: student['id'] ?? student['uid']))),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? AppTheme.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.02)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.03), 
              blurRadius: 15, 
              offset: const Offset(0, 5)
            )
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 35,
              height: 35,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: (rank <= 10 ? AppTheme.primaryColor : Colors.grey).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Text('$rank', style: TextStyle(color: rank <= 10 ? AppTheme.primaryColor : Colors.grey, fontWeight: FontWeight.w900, fontSize: 14)),
            ),
            const SizedBox(width: 12),
            CircleAvatar(
              radius: 22,
              backgroundColor: Colors.grey.shade100,
              backgroundImage: student['photo_url'] != null ? NetworkImage(student['photo_url']) : null,
              child: student['photo_url'] == null ? const Icon(Icons.person, size: 20, color: Colors.grey) : null,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(student['name'] ?? 'طالب', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  Text(rank <= 5 ? 'من النخبة ✨' : 'طالب مثابر', style: TextStyle(color: Colors.grey.shade500, fontSize: 11)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${student['points']}', style: const TextStyle(color: AppTheme.primaryColor, fontSize: 16, fontWeight: FontWeight.w900)),
                const Text('نقطة', style: TextStyle(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.bold)),
              ],
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: (rank * 30).ms).slideX(begin: 0.1, curve: Curves.easeOut);
  }
}
