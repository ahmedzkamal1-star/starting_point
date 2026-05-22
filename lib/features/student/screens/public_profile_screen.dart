import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:share_plus/share_plus.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/utils/route_transitions.dart';
import '../../chat/community_chat_tab.dart';
import '../widgets/profile_frame_widget.dart';

class PublicProfileScreen extends StatelessWidget {
  final String userId;
  const PublicProfileScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        body: FutureBuilder<Map<String, dynamic>?>(
          future: _fetchUserProfile(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return _buildLoadingShimmer(isDark);
            }
            
            if (snapshot.hasError) {
              return _buildErrorState(context, snapshot.error.toString(), isDark);
            }
            
            if (!snapshot.hasData || snapshot.data == null) {
              return _buildNotFoundState(context, isDark);
            }

            final userData = snapshot.data!;
            return _PublicProfileContent(userData: userData, isDark: isDark);
          },
        ),
      ),
    );
  }

  Future<Map<String, dynamic>?> _fetchUserProfile() async {
    try {
      final response = await Supabase.instance.client
          .from('profiles')
          .select() 
          .eq('id', userId)
          .single(); // Using single() to ensure we get a profile or throw error
      return response;
    } catch (e) {
      debugPrint('Profile fetch error for $userId: $e');
      throw Exception('عذراً، تعذر الوصول لملف هذا المستخدم. قد يكون الحساب غير موجود أو هناك مشكلة في الاتصال.');
    }
  }

  Widget _buildLoadingShimmer(bool isDark) {
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          expandedHeight: 280,
          pinned: true,
          backgroundColor: isDark ? const Color(0xFF1E293B) : AppTheme.primaryColor,
          flexibleSpace: FlexibleSpaceBar(
            background: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.primaryColor, AppTheme.primaryColor.withValues(alpha: 0.5)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const SizedBox(height: 20),
                _shimmerContainer(height: 30, width: 150),
                const SizedBox(height: 12),
                _shimmerContainer(height: 20, width: 120),
                const SizedBox(height: 32),
                Row(
                  children: [
                    Expanded(child: _shimmerContainer(height: 120)),
                    const SizedBox(width: 16),
                    Expanded(child: _shimmerContainer(height: 120)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _shimmerContainer({required double height, double? width}) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: Colors.grey.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(16),
      ),
    ).animate(onPlay: (controller) => controller.repeat())
      .shimmer(duration: 1200.ms, color: Colors.grey.withValues(alpha: 0.3));
  }

  Widget _buildErrorState(BuildContext context, String error, bool isDark) {
    return Scaffold(
      appBar: AppBar(elevation: 0, backgroundColor: Colors.transparent),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded, size: 64, color: Colors.red),
              const SizedBox(height: 24),
              const Text('عذراً، حدث خطأ', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Text(error, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600)),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
                child: const Text('العودة', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotFoundState(BuildContext context, bool isDark) {
    return Scaffold(
      appBar: AppBar(elevation: 0, backgroundColor: Colors.transparent),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.person_off_rounded, size: 64, color: Colors.grey),
            const SizedBox(height: 24),
            const Text('المستخدم غير موجود', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
              child: const Text('العودة', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}

class _PublicProfileContent extends StatefulWidget {
  final Map<String, dynamic> userData;
  final bool isDark;
  
  const _PublicProfileContent({required this.userData, required this.isDark});

  @override
  State<_PublicProfileContent> createState() => _PublicProfileContentState();
}

class _PublicProfileContentState extends State<_PublicProfileContent> {
  late Map<String, dynamic> _userData;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _userData = widget.userData;
  }

  Future<void> _onRefresh() async {
    setState(() => _isRefreshing = true);
    try {
      final refreshed = await Supabase.instance.client
          .from('profiles')
          .select()
          .eq('id', _userData['id'])
          .maybeSingle();
      
      if (refreshed != null) {
        setState(() => _userData = refreshed);
      }
    } finally {
      setState(() => _isRefreshing = false);
    }
  }

  void _shareProfile() {
    final String name = _userData['name'] ?? 'طالب';
    final String shareText = 'شاهد ملف $name التعليمي على منصة ون بيكسل! 🚀\nhttps://onepixel.app/profile/${_userData['id']}';
    Share.share(shareText);
  }

  Future<void> _startPrivateChat() async {
    final currentUid = Supabase.instance.client.auth.currentUser?.id;
    if (currentUid == null) return;
    if (currentUid == _userData['id']) {
      if (mounted) showErrorSnackBar(context, 'لا يمكنك مراسلة نفسك! 😂');
      return;
    }

    // This calls the helper in CommunityChatTab to handle chat creation/retrieval
    await CommunityChatTab.openPrivateChat(
      context, 
      _userData['id'], 
      _userData['name'] ?? 'مستخدم', 
      _userData['photo_url']
    );
  }

  @override
  Widget build(BuildContext context) {
    final String name = _userData['name'] ?? 'طالب';
    final String? photoUrl = _userData['photo_url'];
    final String? frame = _userData['selected_frame'];
    final int points = _userData['points'] ?? 0;
    final String role = _userData['role'] ?? 'student';
    final String? bio = _userData['bio'];
    final DateTime? joinedAt = _userData['joined_at'] != null ? DateTime.parse(_userData['joined_at']) : null;

    return RefreshIndicator(
      onRefresh: _onRefresh,
      color: AppTheme.primaryColor,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        slivers: [
          _buildSliverAppBar(context, photoUrl, frame),
          SliverToBoxAdapter(
            child: Center(
              child: SizedBox(
                width: MediaQuery.of(context).size.width > 900 ? 800 : MediaQuery.of(context).size.width,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      _buildProfileIdentity(name, role),
                      if (bio != null && bio.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _buildBioSection(bio),
                      ],
                      const SizedBox(height: 32),
                      _buildActionButtons(widget.isDark),
                      const SizedBox(height: 32),
                      _buildStatsRow(points),
                      const SizedBox(height: 32),
                      const SizedBox(height: 40),
                      _buildFooter(joinedAt),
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

  Widget _buildActionButtons(bool isDark) {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _startPrivateChat,
            icon: const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white, size: 20),
            label: const Text('مراسلة الزميل', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              elevation: 0,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(18),
          ),
          child: IconButton(
            onPressed: _shareProfile,
            icon: Icon(Icons.share_rounded, color: isDark ? Colors.white70 : Colors.black87),
            padding: const EdgeInsets.all(16),
          ),
        ),
      ],
    ).animate().fadeIn(delay: 700.ms).slideY(begin: 0.1);
  }

  Widget _buildSliverAppBar(BuildContext context, String? photoUrl, String? frame) {
    return SliverAppBar(
      expandedHeight: 280,
      pinned: true,
      backgroundColor: widget.isDark ? const Color(0xFF1E293B) : Colors.white,
      elevation: 0,
      leading: Padding(
        padding: const EdgeInsets.all(8.0),
        child: CircleAvatar(
          backgroundColor: Colors.black.withValues(alpha: 0.3),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.share_rounded, color: Colors.white),
          onPressed: _shareProfile,
        ),
        const SizedBox(width: 8),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.primaryColor, AppTheme.primaryColor.withValues(alpha: 0.5)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
            Positioned(
              bottom: 40,
              child: ProfileFrameWidget(
                frameType: frame,
                radius: 70,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: CircleAvatar(
                    radius: 64,
                    backgroundColor: Colors.grey.shade200,
                    backgroundImage: (photoUrl != null && photoUrl.isNotEmpty) ? NetworkImage(photoUrl) : null,
                    child: (photoUrl == null || photoUrl.isEmpty) ? const Icon(Icons.person, size: 60, color: Colors.grey) : null,
                  ),
                ),
              ).animate().scale(duration: 600.ms, curve: Curves.easeOutBack),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileIdentity(String name, String role) {
    return Column(
      children: [
        Text(name, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 0.5, color: widget.isDark ? Colors.white : const Color(0xFF1E293B))),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          decoration: BoxDecoration(
            color: (role == 'admin' ? Colors.amber : AppTheme.primaryColor).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: (role == 'admin' ? Colors.amber : AppTheme.primaryColor).withValues(alpha: 0.2)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(role == 'admin' ? Icons.verified_user_rounded : Icons.school_rounded, color: role == 'admin' ? Colors.amber.shade700 : AppTheme.primaryColor, size: 18),
              const SizedBox(width: 8),
              Text(
                role == 'admin' ? 'إدارة المنصة 👑' : 'نخبة المصنفين 🎓',
                style: TextStyle(color: role == 'admin' ? Colors.amber.shade700 : AppTheme.primaryColor, fontWeight: FontWeight.w900, fontSize: 13),
              ),
            ],
          ),
        ).animate().fadeIn(delay: 400.ms).slideY(begin: 0.1),
      ],
    );
  }

  Widget _buildBioSection(String bio) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: widget.isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.format_quote_rounded, color: AppTheme.primaryColor, size: 20),
              const SizedBox(width: 8),
              const Text('نبذة تعريفية', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ],
          ),
          const SizedBox(height: 12),
          Text(bio, style: TextStyle(fontSize: 14, color: Colors.grey.shade600, height: 1.5)),
        ],
      ),
    ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.1);
  }

  Widget _buildStatsRow(int points) {
    final intelligenceLevel = _calculateIntelligenceLevel(points);
    return Column(
      children: [
        Row(
          children: [
            _buildStatCard('إجمالي النقاط', points.toString(), Icons.auto_awesome_rounded, Colors.amber),
            const SizedBox(width: 16),
            _buildStatCard('مستوى الذكاء', intelligenceLevel, Icons.psychology_rounded, _getIntelligenceColor(intelligenceLevel)),
          ],
        ),
      ],
    ).animate().fadeIn(delay: 600.ms).slideY(begin: 0.2);
  }

  Widget _buildLevelProgressBar(int points) {
    // Logic: Level 1 (0-200), Level 2 (200-500), Level 3 (500-1000), Level 4 (1000-2000), Level 5 (2000+)
    int level = 1;
    int nextLevelPoints = 200;
    int currentLevelBase = 0;
    
    if (points >= 2000) {
      level = 5;
      nextLevelPoints = points; // Max level for now
      currentLevelBase = 2000;
    } else if (points >= 1000) {
      level = 4;
      nextLevelPoints = 2000;
      currentLevelBase = 1000;
    } else if (points >= 500) {
      level = 3;
      nextLevelPoints = 1000;
      currentLevelBase = 500;
    } else if (points >= 200) {
      level = 2;
      nextLevelPoints = 500;
      currentLevelBase = 200;
    }

    double progress = (points - currentLevelBase) / (nextLevelPoints - currentLevelBase);
    if (progress > 1.0) progress = 1.0;
    if (progress < 0.0) progress = 0.0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: widget.isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('المستوى $level', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              Text('${points % nextLevelPoints} / ${nextLevelPoints - currentLevelBase} XP', 
                   style: const TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),
          Stack(
            children: [
              Container(
                height: 12,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              AnimatedContainer(
                duration: 1.seconds,
                height: 12,
                width: (MediaQuery.of(context).size.width - 88) * progress,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [AppTheme.primaryColor, AppTheme.primaryColor.withValues(alpha: 0.6)]),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.3), blurRadius: 4)],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text('استمر في التعلم لرفع مستواك! ⚡', style: TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(
          color: widget.isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.05), blurRadius: 15, offset: const Offset(0, 8))],
          border: Border.all(color: color.withValues(alpha: 0.1)),
        ),
        child: Column(
          children: [
            Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle), child: Icon(icon, color: color, size: 28)),
            const SizedBox(height: 16),
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900), textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(color: Colors.grey.shade500, fontSize: 11, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildActualBadgesSection() {
    final List<dynamic> badges = _userData['unlocked_badges'] ?? [];
    if (badges.isEmpty) return const SizedBox.shrink();

    // Deduplicate and get info
    final uniqueBadges = badges.toSet().toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Text('الأوسمة والجوائز المحققة 🏅', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 100,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: uniqueBadges.length,
            itemBuilder: (context, index) {
              final badgeId = uniqueBadges[index].toString();
              final info = _getBadgeInfo(badgeId);
              return _badgeItem(info.name, info.icon, info.color);
            },
          ),
        ),
      ],
    ).animate().fadeIn(delay: 800.ms);
  }

  _BadgeInfo _getBadgeInfo(String id) {
    switch (id) {
      case 'badge_gold': return _BadgeInfo('متفوق 🥇', Icons.emoji_events, Colors.amber);
      case 'badge_fitness': return _BadgeInfo('مثابر 💪', Icons.fitness_center, Colors.teal);
      case 'badge_genius': return _BadgeInfo('عبقري 🧠', Icons.psychology, Colors.purple);
      case 'badge_star': return _BadgeInfo('نجم ⭐', Icons.star, Colors.orange);
      case 'badge_leader': return _BadgeInfo('قائد 👑', Icons.group, Colors.blue);
      case 'badge_legend': return _BadgeInfo('أسطورة 🔥', Icons.auto_awesome, Colors.red);
      default: return _BadgeInfo('وسام', Icons.stars, Colors.grey);
    }
  }

  Widget _badgeItem(String label, IconData icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(left: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.1)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildFooter(DateTime? joinedAt) {
    return Column(
      children: [
        const Text('ون بيكسل - حيث يبدأ التميز 🏔️', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
        const SizedBox(height: 4),
        Text(joinedAt != null ? 'انضم في ${_formatDate(joinedAt)}' : 'منذ عام 2024', style: TextStyle(fontSize: 10, color: Colors.grey.shade400)),
      ],
    ).animate().fadeIn(delay: 1.seconds);
  }

  String _formatDate(DateTime date) => '${date.year}/${date.month}/${date.day}';

  String _calculateIntelligenceLevel(int points) {
    if (points >= 1000) return 'عبقري 🤯';
    if (points >= 500) return 'متفوق 🌟';
    if (points >= 200) return 'عالی جداً 📈';
    if (points >= 50) return 'متوسط 📚';
    return 'مبتدئ 🌱';
  }

  Color _getIntelligenceColor(String level) {
    switch (level) {
      case 'عبقري 🤯': return Colors.deepPurple;
      case 'متفوق 🌟': return Colors.blue;
      case 'عالی جداً 📈': return Colors.purpleAccent;
      case 'متوسط 📚': return Colors.green;
      default: return Colors.grey;
    }
  }
}

class _BadgeInfo {
  final String name;
  final IconData icon;
  final Color color;
  _BadgeInfo(this.name, this.icon, this.color);
}
