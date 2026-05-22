import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../auth/providers/auth_provider.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import '../widgets/profile_frame_widget.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import 'package:one_pixel/core/services/notification_service.dart';
import 'package:one_pixel/core/services/financial_service.dart';

// ── V2 Rewards Providers ───────────────────────────────

final availableCouponsProvider = StreamProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return FinancialService.watchAvailableCoupons();
});

final pointsLogProvider = StreamProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, userId) {
  return FinancialService.watchPointsLog(userId);
});

class RewardsShopScreen extends ConsumerStatefulWidget {
  const RewardsShopScreen({super.key});

  @override
  ConsumerState<RewardsShopScreen> createState() => _RewardsShopScreenState();
}

class _RewardsShopScreenState extends ConsumerState<RewardsShopScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  
  static const List<String> availableFrames = [
    'fire', 'neon', 'gold', 'diamond', 'emerald', 'galaxy', 'rainbow', 'ice',
    'royal', 'nature', 'sun', 'shadow'
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(userModelProvider);
    final user = userAsync.valueOrNull;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
        body: Stack(
          children: [
            // Background Blobs
            Positioned(top: -100, right: -100, child: _buildBlob(300, AppTheme.primaryColor.withValues(alpha: 0.1))),
            Positioned(bottom: -50, left: -50, child: _buildBlob(200, Colors.pink.withValues(alpha: 0.05))),
            Center(
              child: SizedBox(
                width: size.width > 1200 ? 1100 : size.width,
                child: NestedScrollView(
                  headerSliverBuilder: (context, innerBoxIsScrolled) => [
                    _buildPremiumAppBar(user, isDark),
                    _buildStickyTabs(isDark),
                  ],
                  body: TabBarView(
                    controller: _tabController,
                    physics: const BouncingScrollPhysics(),
                    children: [
                      _buildCouponsTab(context, ref, user?.points ?? 0, isDark),
                      _buildFramesTab(context, ref, user, isDark),
                      _buildBadgesTab(context, ref, user, isDark),
                      _buildHistoryTab(isDark),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  SliverAppBar _buildPremiumAppBar(dynamic user, bool isDark) {
    return SliverAppBar(
      expandedHeight: 220,
      pinned: true,
      stretch: true,
      backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
      elevation: 0,
      leading: IconButton(
        icon: Icon(Icons.arrow_back_ios_new_rounded, color: isDark ? Colors.white : Colors.black87, size: 20),
        onPressed: () => Navigator.pop(context),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            // Glassmorphic Header
            ClipRRect(
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isDark 
                        ? [const Color(0xFF1E293B).withValues(alpha: 0.8), const Color(0xFF0F172A).withValues(alpha: 0.8)]
                        : [AppTheme.primaryColor.withValues(alpha: 0.1), Colors.white.withValues(alpha: 0.8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                ),
              ),
            ),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 40),
                  Text('رصيد مكافآتك', style: TextStyle(color: isDark ? Colors.white70 : Colors.grey.shade600, fontSize: 14)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(color: Colors.amber.withValues(alpha: 0.2), blurRadius: 20, spreadRadius: 2)
                      ],
                      border: Border.all(color: Colors.amber.withValues(alpha: 0.3), width: 1.5),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.stars_rounded, color: Colors.amber, size: 32).animate(onPlay: (c) => c.repeat()).shimmer(duration: 2.seconds),
                        const SizedBox(width: 12),
                        Text(
                          '${user?.points ?? 0}',
                          style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: isDark ? Colors.white : AppTheme.primaryColor, letterSpacing: -1),
                        ),
                        const SizedBox(width: 8),
                        const Text('نقطة', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey)),
                      ],
                    ),
                  ).animate().scale(duration: 600.ms, curve: Curves.easeOutBack),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  SliverPersistentHeader _buildStickyTabs(bool isDark) {
    return SliverPersistentHeader(
      pinned: true,
      delegate: _SliverAppBarDelegate(
        TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.center,
          indicatorColor: AppTheme.primaryColor,
          indicatorWeight: 3,
          labelColor: AppTheme.primaryColor,
          unselectedLabelColor: Colors.grey,
          labelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          indicator: UnderlineTabIndicator(
            borderSide: const BorderSide(width: 4, color: AppTheme.primaryColor),
            insets: const EdgeInsets.symmetric(horizontal: 30),
            borderRadius: BorderRadius.circular(2),
          ),
          tabs: const [
            Tab(text: 'الكوبونات 🏷️'),
            Tab(text: 'الإطارات 🖼️'),
            Tab(text: 'الأوسمة 🏅'),
            Tab(text: 'السجل 📋'),
          ],
        ),
        isDark,
      ),
    );
  }

  Widget _buildBadgesTab(BuildContext context, WidgetRef ref, dynamic user, bool isDark) {
    if (user == null) return const SizedBox();
    final points = (user.points ?? 0) as num;
    final unlockedBadges = List<String>.from(user.unlockedBadges ?? []);
    final selectedBadge = user.selectedBadge as String?;

    final size = MediaQuery.sizeOf(context);
    final int crossAxisCount = size.width > 1200 ? 5 : (size.width > 900 ? 4 : (size.width > 600 ? 3 : 2));
    final double aspectRatio = size.width > 900 ? 1.0 : 0.8;

    final badges = [
      {'id': 'badge_gold', 'name': 'المتفوق الأول 🥇', 'desc': 'احصل على المركز الأول في لوحة المتصدرين', 'icon': Icons.emoji_events_rounded, 'color': Colors.amber, 'cost': 500},
      {'id': 'badge_fitness', 'name': 'المثابر 💪', 'desc': 'أكمل 5 كورسات بنجاح', 'icon': Icons.fitness_center_rounded, 'color': Colors.teal, 'cost': 800},
      {'id': 'badge_genius', 'name': 'العبقري 🧠', 'desc': 'احصل على 100% في 3 امتحانات', 'icon': Icons.psychology_rounded, 'color': Colors.purple, 'cost': 1000},
      {'id': 'badge_star', 'name': 'النجم الساطع ⭐', 'desc': 'اجمع 1000 نقطة في أسبوع', 'icon': Icons.star_rounded, 'color': Colors.orange, 'cost': 1200},
      {'id': 'badge_leader', 'name': 'القائد 👑', 'desc': 'ساعد 10 طلاب في المجتمع', 'icon': Icons.group_rounded, 'color': Colors.blue, 'cost': 1500},
      {'id': 'badge_legend', 'name': 'الأسطورة 🔥', 'desc': 'اجمع جميع الأوسمة الأخرى', 'icon': Icons.auto_awesome_rounded, 'color': Colors.red, 'cost': 5000},
    ];

    return GridView.builder(
      padding: const EdgeInsets.all(20),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: aspectRatio,
      ),
      itemCount: badges.length,
      itemBuilder: (context, i) {
        final badge = badges[i];
        final badgeId = badge['id'] as String;
        final isUnlocked = unlockedBadges.contains(badgeId);
        final isSelected = selectedBadge == badgeId;
        final cost = (badge['cost'] as num).toInt();
        final canAfford = points >= cost;
        final color = badge['color'] as Color;

        return _buildGlassCard(
          isDark: isDark,
          isUnlocked: isUnlocked,
          isSelected: isSelected,
          color: color,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                  border: Border.all(color: color.withValues(alpha: 0.2)),
                ),
                child: Icon(badge['icon'] as IconData, color: color, size: 32),
              ),
              const SizedBox(height: 12),
              Text(badge['name'] as String, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13), textAlign: TextAlign.center),
              const SizedBox(height: 4),
              Text(badge['desc'] as String, style: TextStyle(fontSize: 10, color: Colors.grey.shade500), textAlign: TextAlign.center, maxLines: 2),
              const Spacer(),
              _buildBuyButton(
                isUnlocked: isUnlocked,
                canAfford: canAfford,
                cost: cost,
                color: color,
                isSelected: isSelected,
                onPressed: isUnlocked 
                  ? () => _selectBadge(context, ref, badgeId)
                  : () => _buyReward(context, ref, badgeId, 'badge', cost, badge['name'] as String),
              ),
            ],
          ),
        ).animate().fadeIn(delay: (20 * i).ms).moveY(begin: 10, end: 0);
      },
    );
  }

  Widget _buildCouponsTab(BuildContext context, WidgetRef ref, num currentPoints, bool isDark) {
    final couponsAsync = ref.watch(availableCouponsProvider);

    return couponsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('حدث خطأ: $e')),
      data: (coupons) {
        if (coupons.isEmpty) return const Center(child: Text('لا توجد كوبونات متاحة حالياً 🏷️'));

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: coupons.length,
          itemBuilder: (context, index) {
            final data = coupons[index];
            final cost = (data['point_cost'] ?? 100) as num;
            final canAfford = currentPoints >= cost;

            final allowedCourses = data['allowed_courses'] as List?;
            final restrictionText = (allowedCourses == null || allowedCourses.isEmpty) 
              ? 'صالح لكل الكورسات' 
              : 'صالح لـ ${allowedCourses.length} كورسات محددة';

            return _buildGlassListTile(
              isDark: isDark,
              title: 'خصم ${data['value']}${data['type'] == 'percentage' ? '%' : ' ج.م'}',
              subtitle: 'كلفة الاستبدال: $cost نقطة | $restrictionText',
              icon: Icons.local_offer_rounded,
              color: Colors.indigo,
              trailing: _buildBuyButton(
                isUnlocked: false,
                canAfford: canAfford,
                cost: cost.toInt(),
                color: Colors.indigo,
                onPressed: () => _buyReward(context, ref, data['id'].toString(), 'coupon', cost.toInt(), 'كوبون خصم (${data['code']})'),
                width: 90,
              ),
            ).animate().slideX(begin: 0.05, delay: (50 * index).ms);
          },
        );
      },
    );
  }

  Widget _buildFramesTab(BuildContext context, WidgetRef ref, dynamic user, bool isDark) {
    if (user == null) return const SizedBox();
    final points = (user.points ?? 0) as num;
    final unlockedFrames = List<String>.from(user.unlockedFrames);
    final selectedFrame = user.selectedFrame as String?;

    final size = MediaQuery.sizeOf(context);
    final int crossAxisCount = size.width > 1200 ? 5 : (size.width > 900 ? 4 : (size.width > 600 ? 3 : 2));
    final double aspectRatio = size.width > 900 ? 1.0 : 0.8;

    return GridView.builder(
      padding: const EdgeInsets.all(20),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: aspectRatio,
      ),
      itemCount: availableFrames.length,
      itemBuilder: (context, index) {
        final frame = availableFrames[index];
        final cost = ProfileFrameWidget.getFrameCost(frame);
        final isUnlocked = unlockedFrames.contains(frame);
        final isSelected = selectedFrame == frame;
        final canAfford = points >= cost;

        return _buildGlassCard(
          isDark: isDark,
          isUnlocked: isUnlocked,
          isSelected: isSelected,
          color: AppTheme.primaryColor,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 80,
                height: 80,
                child: ProfileFrameWidget(
                  frameType: frame,
                  child: const CircleAvatar(radius: 35, child: Icon(Icons.person, size: 35, color: Colors.white), backgroundColor: Colors.grey),
                ),
              ),
              const SizedBox(height: 12),
              Text(frame.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
              const Spacer(),
              _buildBuyButton(
                isUnlocked: isUnlocked,
                canAfford: canAfford,
                cost: cost,
                color: AppTheme.primaryColor,
                isSelected: isSelected,
                onPressed: isUnlocked 
                  ? () => _selectFrame(context, ref, frame)
                  : () => _buyReward(context, ref, frame, 'frame', cost, 'إطار للملف الشخصي'),
              ),
            ],
          ),
        ).animate().fadeIn(delay: (20 * index).ms).scale(duration: 300.ms);
      },
    );
  }

  Widget _buildHistoryTab(bool isDark) {
    final user = ref.watch(userModelProvider).valueOrNull;
    if (user == null) return const Center(child: Text('يرجى تسجيل الدخول أولاً'));

    final size = MediaQuery.sizeOf(context);
    final double contentWidth = size.width > 800 ? 700 : size.width;

    final logsAsync = ref.watch(pointsLogProvider(user.uid));

    return Center(
      child: SizedBox(
        width: contentWidth,
        child: logsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('فشل تحميل السجل: $e')),
          data: (logs) {
            if (logs.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.history_rounded, size: 64, color: Colors.grey.withValues(alpha: 0.3)),
                    const SizedBox(height: 16),
                    const Text('لا يوجد سجل نقاط حتى الآن 🕒', style: TextStyle(color: Colors.grey)),
                  ],
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              itemCount: logs.length,
              itemBuilder: (context, index) {
                final log = logs[index];
                final int amount = (log['amount'] ?? 0) as int;
                final isEarned = amount > 0;
                final date = DateTime.parse(log['created_at']).toLocal();

                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                        blurRadius: 15,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: (isEarned ? Colors.green : Colors.red).withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isEarned ? Icons.add_rounded : Icons.remove_rounded,
                          color: isEarned ? Colors.green : Colors.red,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              log['description'] ?? 'عملية غير معروفة',
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${date.year}/${date.month}/${date.day} - ${date.hour}:${date.minute}',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade500, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${isEarned ? "+" : ""}$amount',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                              color: isEarned ? Colors.green : Colors.red,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const Text(
                            'نقطة',
                            style: TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ],
                  ),
                ).animate().fadeIn(delay: (20 * index).ms).slideX(begin: 0.05); // Optimized animation
              },
            );
          },
        ),
      ),
    );
  }

  // --- Helpers ---

  Widget _buildGlassCard({required bool isDark, required bool isUnlocked, bool isSelected = false, required Color color, required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isSelected ? AppTheme.primaryColor : (isUnlocked ? color.withValues(alpha: 0.3) : Colors.grey.withValues(alpha: 0.1)),
          width: isSelected ? 2 : 1,
        ),
        boxShadow: [
          if (isSelected) BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.2), blurRadius: 15, spreadRadius: 2),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: child,
    );
  }

  Widget _buildGlassListTile({required bool isDark, required String title, required String subtitle, required IconData icon, required Color color, required Widget trailing}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                Text(subtitle, style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
  }

  Widget _buildBuyButton({
    required bool isUnlocked, 
    required bool canAfford, 
    required int cost, 
    required Color color, 
    bool isSelected = false, 
    double width = double.infinity,
    required VoidCallback onPressed
  }) {
    return SizedBox(
      width: width,
      height: 36,
      child: ElevatedButton(
        onPressed: isUnlocked && !isSelected ? onPressed : (canAfford && !isUnlocked ? onPressed : null),
        style: ElevatedButton.styleFrom(
          backgroundColor: isSelected ? Colors.green : (isUnlocked ? color : (canAfford ? color.withValues(alpha: 0.8) : Colors.grey)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: isUnlocked ? 4 : 0,
          padding: EdgeInsets.zero,
        ),
        child: Text(
          isSelected ? 'نشط ✅' : (isUnlocked ? 'اختيار' : '$cost ن'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
        ),
      ),
    );
  }

  Widget _buildBlob(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [BoxShadow(color: color, blurRadius: 100, spreadRadius: 50)],
      ),
    );
  }

  // --- Logic ---

  // --- Unified Secure Logic ---

  Future<void> _buyReward(BuildContext context, WidgetRef ref, String rewardId, String type, int cost, String name) async {
    final emoji = type == 'badge' ? '🏅' : (type == 'frame' ? '🖼️' : '🏷️');
    final ok = await PremiumDialogs.showAction(context, 'تأكيد الشراء $emoji', 'هل تريد استبدال $cost نقطة بـ "$name"؟');
    if (ok != true) return;

    try {
      final user = ref.read(userModelProvider).valueOrNull;
      if (user == null) return;
      
      final result = await FinancialService.purchaseReward(
        userId: user.uid,
        rewardId: rewardId,
        rewardType: type,
        cost: cost,
        description: 'شراء $name $emoji',
      );

      if (!mounted) return;

      if (result['success'] == true) {
        ref.invalidate(userModelProvider);
        if (type == 'coupon') ref.invalidate(availableCouponsProvider);
        ref.invalidate(pointsLogProvider(user.uid));

        NotificationService.sendNotification(
          userId: user.uid,
          title: 'مبروك! مكافأة جديدة $emoji',
          body: 'لقد حصلت على "$name" بنجاح.',
          type: 'badge',
        );

        PremiumDialogs.showSuccess(context, 'تمت العملية بنجاح! 🎉');
      } else {
        PremiumDialogs.showError(context, result['message'] ?? 'فشلت العملية');
      }
    } catch (e) {
      if (mounted) PremiumDialogs.showError(context, 'حدث خطأ غير متوقع: $e');
    }
  }

  Future<void> _selectFrame(BuildContext context, WidgetRef ref, String frameId) async {
    try {
      final user = ref.read(userModelProvider).valueOrNull;
      if (user == null) return;
      
      await Supabase.instance.client.from('profiles').update({
        'selected_frame': frameId,
      }).eq('id', user.uid);
      
      ref.invalidate(userModelProvider);
    } catch (e) {
       if (mounted) PremiumDialogs.showError(context, 'فشل التغيير: $e');
    }
  }

  Future<void> _selectBadge(BuildContext context, WidgetRef ref, String badgeId) async {
    try {
      final user = ref.read(userModelProvider).valueOrNull;
      if (user == null) return;
      
      await Supabase.instance.client.from('profiles').update({
        'selected_badge': badgeId,
      }).eq('id', user.uid);
      
      ref.invalidate(userModelProvider);
    } catch (e) {
       if (mounted) PremiumDialogs.showError(context, 'فشل التغيير: $e');
    }
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._tabBar, this.isDark);
  final TabBar _tabBar;
  final bool isDark;

  @override
  double get minExtent => _tabBar.preferredSize.height;
  @override
  double get maxExtent => _tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
      child: _tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) {
    return false;
  }
}
