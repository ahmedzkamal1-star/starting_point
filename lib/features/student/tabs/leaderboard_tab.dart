import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:one_pixel/core/widgets/app_design_components.dart';
import 'package:one_pixel/core/theme/app_design_system.dart';
import 'package:one_pixel/features/auth/providers/auth_provider.dart';
import 'package:one_pixel/features/auth/models/user_model.dart';
import 'package:one_pixel/core/services/ai_service.dart';

// ── V2 Leaderboard Providers ───────────────────────────────

/// [V2 Architecture] جلب تيار من المتصدرين مع معالجة البيانات بعيداً عن الـ UI
final leaderboardProvider = StreamProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return Supabase.instance.client
      .from('profiles')
      .stream(primaryKey: ['id'])
      .eq('role', 'student')
      .map((docs) {
        // [PERFORMANCE] Sorting and mapping in background provider
        final sortedDocs = List<Map<String, dynamic>>.from(docs);
        sortedDocs.sort((a, b) {
          final bPoints = (b['total_points'] ?? b['points'] ?? 0) as num;
          final aPoints = (a['total_points'] ?? a['points'] ?? 0) as num;
          if (bPoints != aPoints) return bPoints.compareTo(aPoints);
          // Deterministic sort for duplicate points using ID
          return (a['id'] ?? '').toString().compareTo((b['id'] ?? '').toString());
        });

        return sortedDocs.asMap().entries.map((entry) {
          final data = entry.value;
          return {
            'uid': data['id']?.toString() ?? '',
            'rank': entry.key + 1,
            'name': data['name']?.toString() ?? 'طالب',
            'points': (data['total_points'] ?? data['points'] ?? 0) as num,
            'photoUrl': data['photo_url']?.toString(),
          };
        }).toList();
      });
});

class LeaderboardTab extends ConsumerStatefulWidget {
  const LeaderboardTab({super.key});

  @override
  ConsumerState<LeaderboardTab> createState() => _LeaderboardTabState();
}

class _LeaderboardTabState extends ConsumerState<LeaderboardTab> {
  String? _aiMotivation;
  bool _isLoadingAI = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchAIMotivation();
    });
  }

  Future<void> _fetchAIMotivation() async {
    final user = ref.read(userModelProvider).valueOrNull;
    final leaderboard = ref.read(leaderboardProvider).valueOrNull;
    if (user == null || leaderboard == null) return;

    final myData = leaderboard.firstWhere((e) => e['uid'] == user.uid, orElse: () => {});
    final rank = myData['rank'] ?? '??';
    final total = leaderboard.length;

    setState(() => _isLoadingAI = true);
    
    final prompt = "أنت مساعد تحفيزي ذكي لمنصة تعليمية اسمها (ون بيكسل). "
        "الطالب الذي يرى هذه الرسالة الآن لديه إحصائيات كالتالي: "
        "المركز الحالي: $rank من أصل $total طلاب، والنقاط الحالية: ${user.totalPoints}. "
        "اكتب له رسالة تحفيزية مصرية قصيرة ومشجعة جداً بلهجة شبابية، تشجعه على المذاكرة والتقدم في لوحة الشرف. "
        "اجعلها مرحة وذكية. لا تزيد عن سطرين.";

    final response = await AiService.askGemini(prompt);
    if (mounted) {
      setState(() {
        _aiMotivation = response;
        _isLoadingAI = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userModelProvider).valueOrNull;
    final leaderboardAsync = ref.watch(leaderboardProvider);

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: context.bgColor,
        body: leaderboardAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('حدث خطأ أثناء تحميل لوحة الشرف: $e')),
          data: (students) {
            if (students.isEmpty) {
              return const Center(child: Text('لا يوجد متنافسون حالياً 🏔️'));
            }

            final topThree = students.take(3).toList();
            final topTenRest = students.skip(3).take(17).toList();

            return CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                _buildAppBar(context),
                
                // [V2 AI Core] AI Motivation Section
                if (_aiMotivation != null || _isLoadingAI)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, 0),
                      child: _buildAIMotivationCard(context),
                    ),
                  ),

                SliverToBoxAdapter(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [const Color(0xFFFFD700).withValues(alpha: 0.08), Colors.transparent],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                    padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.md),
                    child: _buildPodium(context, topThree),
                  ),
                ),
                
                if (user != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                      child: _buildMyRankBar(context, user, students),
                    ),
                  ),

                _buildChampionsList(context, topTenRest),
                const SliverToBoxAdapter(child: SizedBox(height: 180)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildAIMotivationCard(BuildContext context) {
    return AppSurfaceCard(
      color: AppColors.primary.withValues(alpha: 0.05),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.auto_awesome, color: AppColors.primary, size: 20),
          ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 2.seconds),
          const SizedBox(width: 12),
          Expanded(
            child: _isLoadingAI 
              ? const Text('Gemini يجهز لك رسالة خاصة...', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: Colors.grey))
              : Text(
                  _aiMotivation ?? '',
                  style: context.bodyMedium.copyWith(fontWeight: FontWeight.bold, color: context.textPrimary),
                ),
          ),
        ],
      ),
    ).animate().fadeIn().slideY(begin: 0.2, end: 0);
  }

  Widget _buildAppBar(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      expandedHeight: 140,
      stretch: true,
      backgroundColor: context.bgColor,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [StretchMode.zoomBackground, StretchMode.blurBackground],
        centerTitle: true,
        title: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset('assets/images/logo.png', width: 28, height: 28),
                const SizedBox(width: 8),
                Text('لوحة الشرف 🏆', style: context.h2.copyWith(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20)),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.greenAccent, shape: BoxShape.circle)).animate(onPlay: (c) => c.repeat()).scale(duration: 1.seconds, begin: const Offset(1, 1), end: const Offset(1.5, 1.5)).fadeOut(),
                const SizedBox(width: 6),
                Text('تحديث مباشر', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 10, fontWeight: FontWeight.bold)),
              ],
            ),
          ],
        ),
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Opacity(
            opacity: 0.15,
            child: Center(
              child: Image.asset('assets/images/logo.png', width: 220, height: 220),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPodium(BuildContext context, List<Map<String, dynamic>> topThree) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (topThree.length >= 2) _buildPodiumMember(context, topThree[1], '2', AppColors.secondary),
        const SizedBox(width: AppSpacing.md),
        if (topThree.isNotEmpty) _buildPodiumMember(context, topThree[0], '1', AppColors.warning, isFirst: true),
        const SizedBox(width: AppSpacing.md),
        if (topThree.length >= 3) _buildPodiumMember(context, topThree[2], '3', AppColors.primary),
      ],
    );
  }
  Widget _buildPodiumMember(BuildContext context, Map<String, dynamic> student, String rank, Color medalColor, {bool isFirst = false}) {
    final double height = isFirst ? 100 : (rank == '2' ? 70 : 50);

    return Semantics(
      label: 'المركز $rank: ${student['name']}. بإجمالي نقاط ${student['points']}',
      child: Column(
        children: [
          Stack(
            alignment: Alignment.topCenter,
            clipBehavior: Clip.none,
            children: [
              // 3D Podium Base
              Container(
                margin: const EdgeInsets.only(top: 60),
                width: 85,
                height: height,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [medalColor.withValues(alpha: 0.3), medalColor.withValues(alpha: 0.05)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  border: Border.all(color: medalColor.withValues(alpha: 0.2)),
                ),
              ),
              // Avatar on top
              Positioned(
                top: 0,
                child: Column(
                  children: [
                    Container(
                      padding: EdgeInsets.all(isFirst ? 4 : 3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: medalColor, width: 2),
                        boxShadow: [
                          BoxShadow(color: medalColor.withValues(alpha: 0.3), blurRadius: 20, spreadRadius: 2)
                        ],
                      ),
                      child: Hero(
                        tag: 'leaderboard_avatar_${student['uid']}',
                        child: CircleAvatar(
                          radius: isFirst ? 40 : 30,
                          backgroundColor: context.bgColor,
                          backgroundImage: (student['photoUrl'] != null && student['photoUrl'].toString().isNotEmpty)
                              ? CachedNetworkImageProvider(student['photoUrl'])
                              : null,
                          child: (student['photoUrl'] == null || student['photoUrl'].toString().isEmpty)
                              ? Icon(Icons.person, size: isFirst ? 35 : 25, color: Colors.grey)
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: 75,
                      child: Text(student['name'], textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.labelSmall.copyWith(fontWeight: FontWeight.bold)),
                    ),
                    Text('${student['points']} ن', style: TextStyle(color: medalColor, fontWeight: FontWeight.w900, fontSize: 12)),
                  ],
                ),
              ),
              if (isFirst)
                Positioned(
                  top: -35,
                  child: const Text('👑', style: TextStyle(fontSize: 35))
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .moveY(begin: 0, end: -10)
                      .shimmer(duration: 2.seconds, color: Colors.white),
                ),
            ],
          ),
        ],
        )
      ).animate().fadeIn().moveY(begin: 30, end: 0, duration: 600.ms, curve: Curves.easeOutBack);
  }

  Widget _buildChampionsList(BuildContext context, List<Map<String, dynamic>> rest) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final student = rest[index];
            return Semantics(
              label: 'المركز ${student['rank']}: ${student['name']}. نقاط: ${student['points']}',
              child: AppSurfaceCard(
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    Container(
                      width: 32, height: 32,
                      decoration: BoxDecoration(color: context.bgColor, shape: BoxShape.circle),
                      child: Center(child: Text('${student['rank']}', style: context.labelSmall.copyWith(fontWeight: FontWeight.w900))),
                    ),
                    const SizedBox(width: 12),
                    Hero(
                      tag: 'leaderboard_avatar_${student['uid']}',
                      child: CircleAvatar(
                        radius: 20,
                        backgroundColor: context.bgColor,
                        backgroundImage: (student['photoUrl'] != null && student['photoUrl'].toString().isNotEmpty)
                            ? CachedNetworkImageProvider(student['photoUrl'])
                            : null,
                        child: (student['photoUrl'] == null || student['photoUrl'].toString().isEmpty)
                            ? const Icon(Icons.person, size: 20, color: Colors.grey)
                            : null,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: Text(student['name'], style: context.bodyMedium.copyWith(fontWeight: FontWeight.bold))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                      child: Text('${student['points']} ن', style: context.labelSmall.copyWith(color: AppColors.primary, fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
              ),
            ).animate().fadeIn(delay: (index * 40).ms).slideX(begin: 0.05, end: 0);
          },
          childCount: rest.length,
        ),
      ),
    );
  }

  Widget _buildMyRankBar(BuildContext context, UserModel user, List<Map<String, dynamic>> students) {
    final myData = students.firstWhere((e) => e['uid'] == user.uid, orElse: () => {});
    final rank = myData['rank'] ?? '??';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.5), width: 1.5),
        boxShadow: [
          BoxShadow(color: const Color(0xFFFFD700).withValues(alpha: 0.15), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: const Color(0xFFFFD700),
            child: Text('$rank', style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w900, fontSize: 16)),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('مركزك الحالي', style: TextStyle(color: Colors.white70, fontSize: 12)),
                Text(user.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: const Color(0xFFFFD700).withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)),
            child: Text('${user.totalPoints} ن', style: const TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    ).animate().fadeIn().slideX();
  }
}
