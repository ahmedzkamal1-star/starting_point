import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';

import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/features/auth/providers/auth_provider.dart';
import 'package:one_pixel/features/auth/models/user_model.dart';
import '../courses/models/course_model.dart';
import '../courses/widgets/secure_video_player.dart';
import 'package:one_pixel/core/utils/route_transitions.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import '../courses/services/course_service.dart';
import 'package:one_pixel/core/widgets/error_boundary.dart';
import '../common/pdf_view_screen.dart';
import 'package:one_pixel/core/services/notification_service.dart';
import './widgets/ai_assistant_widget.dart';
import 'screens/complaint_screen.dart';
import 'package:one_pixel/core/widgets/app_design_components.dart';
import 'package:one_pixel/core/services/security_service.dart';

// ═══════════════════════════════════════════════════════════════
//  CourseDetailsScreen - Elite Premium Edition 👑
// ═══════════════════════════════════════════════════════════════
// ── State Providers for V2 Architecture ──────────────────────
final coursePlayerProvider = StateProvider.autoDispose<CourseItem?>((ref) => null);
final courseFilterProvider = StateProvider.autoDispose<String>((ref) => 'all');
final isPlayerActiveProvider = StateProvider.autoDispose<bool>((ref) => false);

class CourseDetailsScreen extends ConsumerStatefulWidget {
  final CourseModel course;
  final String? heroTag;
  const CourseDetailsScreen({super.key, required this.course, this.heroTag});

  @override
  ConsumerState<CourseDetailsScreen> createState() => _CourseDetailsScreenState();
}

class _CourseDetailsScreenState extends ConsumerState<CourseDetailsScreen> with TickerProviderStateMixin {
  final CourseService _courseService = CourseService();
  final ScrollController _scrollController = ScrollController();
  
  bool _isSubscribed = false;

  final TextEditingController _couponController = TextEditingController();
  double _discountedPrice = 0;
  String? _appliedCouponCode;
  bool _isValidatingCoupon = false;
  bool _forceEnrolled = false; // ✅ [UX] لفتح الكورس فوراً بعد الشراء


  @override
  void initState() {
    super.initState();
    _discountedPrice = widget.course.currentPrice;
    _checkSubscription();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _couponController.dispose();
    super.dispose();
  }

  Future<void> _checkSubscription() async {
    final user = ref.read(userModelProvider).valueOrNull;
    if (user != null) {
      final isSub = await NotificationService.isSubscribedToCourse(user.uid, widget.course.id);
      if (mounted) setState(() => _isSubscribed = isSub);
    }
  }

  Future<void> _toggleSubscription() async {
    final user = ref.read(userModelProvider).valueOrNull;
    if (user == null) return;
    setState(() => _isSubscribed = !_isSubscribed);
    try {
      if (_isSubscribed) {
        await NotificationService.subscribeToCourse(user.uid, widget.course.id);
        if (mounted) SuccessSnackBar.show(context, 'تم تفعيل إشعارات الكورس 🔔');
      } else {
        await NotificationService.unsubscribeFromCourse(user.uid, widget.course.id);
        if (mounted) InfoSnackBar.show(context, 'تم إلغاء إشعارات الكورس');
      }
    } catch (e) {
      if (mounted) setState(() => _isSubscribed = !_isSubscribed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userModelProvider).valueOrNull;
    print('🚀 [DEBUG] CourseDetails Build - User: ${user?.name}, ID: ${user?.uid}');
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isEnrolled = _forceEnrolled || (user?.enrolledCourses.any((id) => id.toString() == widget.course.id.toString()) ?? false);


    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F0F0F) : const Color(0xFFF1F5F9),
        body: Stack(
          children: [
            // Optimized Static Background (V2 Performance Budget)
            if (isDark)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment.topLeft,
                      radius: 1.5,
                      colors: [AppTheme.primaryColor.withValues(alpha: 0.05), Colors.transparent],
                    ),
                  ),
                ),
              ),

            CustomScrollView(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(),
              slivers: [
                _buildPremiumAppBar(context, user, isEnrolled, isDark),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                    child: _buildPageContent(context, user, isEnrolled, isDark),
                  ),
                ),
              ],
            ),

            if (!isEnrolled) _buildBottomPurchaseBar(user, isDark),
          ],
        ),
        floatingActionButton: isEnrolled ? _buildAIAssistantFab() : null,
      ),
    );
  }

  Widget _buildPageContent(BuildContext context, UserModel? user, bool isEnrolled, bool isDark) {
    final currentItem = ref.watch(coursePlayerProvider);
    final isPlayerActive = ref.watch(isPlayerActiveProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 30),
        
        // Player Section
        if (isPlayerActive && currentItem != null)
          _buildVideoPlayerSection(user, isDark, currentItem).animate().fadeIn().scale(begin: const Offset(0.95, 0.95)),

        _buildCourseHeader(isDark),
        if (isEnrolled) _buildCourseProgressBar(user, isDark),
        
        const SizedBox(height: 32),
        _buildSectionTitle('وصف الدورة 📖', isDark),
        const SizedBox(height: 12),
        Text(widget.course.description, style: TextStyle(fontSize: 15, color: isDark ? Colors.white70 : Colors.black87, height: 1.6)),
        const SizedBox(height: 24),
        
        // --- [قسم الكوبونات] ---
        if (!isEnrolled) ...[
          _buildCouponSection(isDark),
          const SizedBox(height: 24),
        ],
        
        _buildSectionTitle('محتوى الدورة 📹', isDark),
        const SizedBox(height: 16),
        if (isEnrolled) _buildFilterBar(isDark),
        _buildCurriculumList(user, isEnrolled, isDark),

        const SizedBox(height: 40),
        _buildReviewsSection(isDark),

        if (isEnrolled) ...[
          const SizedBox(height: 32),
          _buildComplaintSection(isDark),
        ],
      ],
    );
  }

  Widget _buildSectionTitle(String title, bool isDark) {
    return Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -0.5));
  }

  Widget _buildPremiumAppBar(BuildContext context, UserModel? user, bool isEnrolled, bool isDark) {
    return SliverAppBar(
      expandedHeight: 280,
      pinned: true,
      stretch: true,
      backgroundColor: isDark ? const Color(0xFF0F0F0F) : Colors.white,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        onPressed: () => Navigator.pop(context),
      ),
      actions: [
        if (isEnrolled)
          IconButton(
            icon: Icon(_isSubscribed ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, color: _isSubscribed ? AppTheme.primaryColor : null),
            onPressed: _toggleSubscription,
          ),
        IconButton(icon: const Icon(Icons.share_rounded), onPressed: () => Share.share('تحقق من كورس ${widget.course.title} على منصة One Pixel!')),
      ],
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [
          StretchMode.zoomBackground,
          StretchMode.blurBackground,
          StretchMode.fadeTitle,
        ],
        background: Hero(
          tag: widget.heroTag ?? 'course_cover_${widget.course.id}',
          child: Stack(
            fit: StackFit.expand,
            children: [
              (widget.course.imageUrl != null && widget.course.imageUrl!.isNotEmpty)
                      ? CachedNetworkImage(
                          imageUrl: widget.course.imageUrl!,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(color: Colors.grey[200]),
                          errorWidget: (context, url, error) => _buildImagePlaceholder(),
                        )
                      : _buildImagePlaceholder(),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      isDark ? const Color(0xFF0F0F0F) : Colors.white,
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.2),
                    ],
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVideoPlayerSection(UserModel? user, bool isDark, CourseItem item) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 32),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withValues(alpha: 0.25),
            blurRadius: 30,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SecureVideoPlayer(
          key: ValueKey(item.id),
          videoId: item.id,
          playbackId: item.url ?? '',
          studentName: user?.name ?? 'طالب مميز',
          studentPhone: user?.phone,
        ),
      ),
    );
  }

  Widget _buildCourseHeader(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
              child: Text(widget.course.subject, style: const TextStyle(color: AppTheme.primaryColor, fontSize: 12, fontWeight: FontWeight.w900)),
            ),
            const SizedBox(width: 12),
            Icon(Icons.star_rounded, size: 16, color: Colors.amber.shade600),
            const SizedBox(width: 4),
            Text(widget.course.averageRating.toStringAsFixed(1), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
          ],
        ),
        const SizedBox(height: 12),
        Text(widget.course.title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, height: 1.2)),
        const SizedBox(height: 16),
        Row(
          children: [
            _headerInfoTile(Icons.play_lesson_rounded, '${widget.course.totalLessons} درس'),
            const SizedBox(width: 20),
            _headerInfoTile(Icons.access_time_filled_rounded, '${widget.course.totalDuration} دقيقة'),
            const SizedBox(width: 20),
            _headerInfoTile(Icons.people_alt_rounded, '${widget.course.enrolledCount} طالب'),
          ],
        ),
      ],
    );
  }

  Widget _headerInfoTile(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey),
        const SizedBox(width: 6),
        Text(text, style: const TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildCurriculumList(UserModel? user, bool isEnrolled, bool isDark) {
    final currentFilter = ref.watch(courseFilterProvider);
    
    return Column(
      children: widget.course.weeks.map((week) {
        final filteredItems = week.items.where((item) {
          if (currentFilter == 'all') return true;
          if (currentFilter == 'completed') return user?.completedItems.contains(item.id) ?? false;
          if (currentFilter == 'homework') return item.type == CourseItemType.homework || item.type == CourseItemType.quiz;
          return true;
        }).toList();

        if (filteredItems.isEmpty && currentFilter != 'all') return const SizedBox.shrink();

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
          ),
          child: ExpansionTile(
            title: Text(week.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            subtitle: Text('${filteredItems.length} محتوى تعليمي', style: const TextStyle(fontSize: 12, color: Colors.grey)),
            childrenPadding: const EdgeInsets.all(12),
            children: filteredItems.map((item) => _buildLessonTile(item, isEnrolled, isDark, user)).toList(),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildLessonTile(CourseItem item, bool isEnrolled, bool isDark, UserModel? user) {
    final bool isEnrolledStatus = _forceEnrolled || (user?.enrolledCourses.contains(widget.course.id.toString()) ?? false);

    final isLocked = !isEnrolledStatus && (item.isLocked || !widget.course.isFree);
    final isCompleted = user?.completedItems.contains(item.id) ?? false;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.02) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        onTap: () => isLocked ? InfoSnackBar.show(context, 'يرجى الاشتراك لفتح هذا المحتوى 🔐') : _handleItemTap(item, user),
        leading: Container(
          width: 40, height: 40,
          decoration: BoxDecoration(
            color: isLocked ? Colors.grey.withValues(alpha: 0.1) : AppTheme.primaryColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            isLocked ? Icons.lock_rounded : (item.type == CourseItemType.video ? Icons.play_arrow_rounded : Icons.description_rounded),
            color: isLocked ? Colors.grey : AppTheme.primaryColor,
            size: 20,
          ),
        ),
        title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: item.duration != null ? Text('${item.duration} دقيقة', style: const TextStyle(fontSize: 11)) : null,
        trailing: isCompleted ? const Icon(Icons.check_circle_rounded, color: Colors.green, size: 18) : const Icon(Icons.chevron_left_rounded),
      ),
    );
  }

  void _handleItemTap(CourseItem item, UserModel? user) {
    if (item.type == CourseItemType.video) {
      ref.read(coursePlayerProvider.notifier).state = item;
      ref.read(isPlayerActiveProvider.notifier).state = true;
      _scrollController.animateTo(0, duration: 600.ms, curve: Curves.easeOutCubic);
    } else if (item.type == CourseItemType.pdf) {
      Navigator.push(
          context,
          AppTransitions.slideZoomRoute(PdfViewScreen(
            pdfUrl: item.url ?? '',
            title: item.title,
            canDownload: item.canDownload,
          )));
    }
  }

  Widget _buildFilterBar(bool isDark) {
    return Container(
      height: 45,
      margin: const EdgeInsets.only(bottom: 20),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _filterChip('all', 'الكل', isDark),
          _filterChip('completed', 'المكتملة ✓', isDark),
          _filterChip('homework', 'الواجبات 📝', isDark),
        ],
      ),
    );
  }

  Widget _filterChip(String id, String label, bool isDark) {
    final currentFilter = ref.watch(courseFilterProvider);
    final isSelected = currentFilter == id;
    return GestureDetector(
      onTap: () => ref.read(courseFilterProvider.notifier).state = id,
      child: Semantics(
        label: 'تصفية حسب: $label',
        selected: isSelected,
        child: Container(
          margin: const EdgeInsets.only(left: 10),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.primaryColor : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: isSelected ? AppTheme.primaryColor : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05))),
          ),
          child: Text(label, style: TextStyle(color: isSelected ? Colors.white : (isDark ? Colors.white60 : Colors.black87), fontWeight: FontWeight.bold, fontSize: 13)),
        ),
      ),
    );
  }

  Widget _buildBottomPurchaseBar(UserModel? user, bool isDark) {
    final isFree = widget.course.isFree || widget.course.currentPrice <= 0;

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: ClipRRect(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
            decoration: BoxDecoration(
              color: isDark ? Colors.black.withValues(alpha: 0.8) : Colors.white.withValues(alpha: 0.9),
              border: Border(top: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05))),
            ),
            child: Container(
              height: 60,
              decoration: BoxDecoration(
                gradient: isFree 
                  ? const LinearGradient(colors: [Colors.green, Colors.lightGreen])
                  : const LinearGradient(colors: [Color(0xFFB8860B), Color(0xFFFFD700), Color(0xFFDAA520)]),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: (isFree ? Colors.green : const Color(0xFFDAA520)).withValues(alpha: 0.4),
                    blurRadius: 15, offset: const Offset(0, 8)
                  )
                ],
              ),
              child: ElevatedButton(
                onPressed: () {
                  if (isFree) {
                    _handleFreeEnrollment();
                  } else {
                    if (user == null) return;
                    if ((user.balance ?? 0) >= _discountedPrice) {
                      _handleWalletPurchase(user, showLoading: true);
                    } else {
                      ErrorSnackBar.show(context, 'رصيدك غير كافٍ (المتوفر: ${user.balance ?? 0} ج.م). يرجى شحن المحفظة أولاً 💳');
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                child: Text(
                  isFree 
                    ? 'انضم مجاناً الآن 🎁' 
                    : 'اشترك الآن - ${_discountedPrice.toInt()} ج.م 🚀', 
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Colors.black87),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleFreeEnrollment() async {
    final user = ref.read(userModelProvider).valueOrNull;
    if (user == null) return;

    PremiumDialogs.showLoadingDialog(context, 'جاري التفعيل بأمان...');
    
    try {
      // ✅ [SECURITY] Using V2 Secure RPC for robust enrollment
      final response = await Supabase.instance.client.rpc('secure_free_enrollment_v2', params: {
        'p_user_id': user.uid,
        'p_course_id': widget.course.id,
      });

      if (mounted) Navigator.pop(context); // Close loading

      final result = response as Map<String, dynamic>;

      if (result['success'] == true) {
        ref.invalidate(userModelProvider); 
        if (mounted) {
          setState(() => _forceEnrolled = true); 
          SuccessSnackBar.show(context, result['message'] ?? 'تم تفعيل الكورس بنجاح! 🎉');
        }
      } else {
        if (mounted) ErrorSnackBar.show(context, result['message'] ?? 'فشل الاشتراك ❌');
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ErrorSnackBar.show(context, 'خطأ في العملية: $e');
      }
    }
  }

  Future<void> _handleWalletPurchase(UserModel? user, {bool showLoading = false}) async {
    print('🚀 [DEBUG] _handleWalletPurchase clicked! User is Null: ${user == null}');
    if (user == null) {
      ErrorSnackBar.show(context, 'يجب تسجيل الدخول أولاً');
      return;
    }

    PremiumDialogs.showLoadingDialog(context, 'جاري معالجة طلبك بأمان... 🔐');

    try {
      // ✅ [SECURITY] Using V2 Secure Purchase RPC
      print('🚀 [DEBUG] Starting Purchase RPC for course: ${widget.course.id}');
      print('🚀 [DEBUG] User ID: ${user.uid}');
      
      final response = await Supabase.instance.client.rpc('secure_course_purchase_v2', params: {
        'p_user_id': user.uid,
        'p_course_id': widget.course.id,
        'p_coupon_code': _appliedCouponCode,
      });
      
      print('🚀 [DEBUG] RPC Response: $response');

      if (mounted) Navigator.pop(context); // Close loading

      final result = response as Map<String, dynamic>;

      if (result['success'] == true) {
        ref.invalidate(userModelProvider);
        if (mounted) {
          setState(() => _forceEnrolled = true);
          SuccessSnackBar.show(context, result['message'] ?? 'تم الاشتراك بنجاح! 🎉');
        }
      } else {
        if (mounted) {
          ErrorSnackBar.show(context, result['message'] ?? 'فشلت عملية الاشتراك');
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ErrorSnackBar.show(context, 'حدث خطأ: $e');
      }
    }
  }

  Widget _paymentOptionTile(IconData icon, String title, String sub, VoidCallback tap) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListTile(
      onTap: tap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      tileColor: isDark ? Colors.white.withValues(alpha: 0.03) : const Color(0xFFF1F5F9),
      leading: Icon(icon, color: AppTheme.primaryColor),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(sub, style: const TextStyle(fontSize: 12)),
      trailing: const Icon(Icons.chevron_left_rounded),
    );
  }

  Widget _buildCourseProgressBar(UserModel? user, bool isDark) {
    // V2: Memoized local calculation logic
    final total = widget.course.totalLessons;
    final completedCount = widget.course.weeks.fold<int>(0, (sum, week) {
      return sum + week.items.where((item) => user?.completedItems.contains(item.id) ?? false).length;
    });
    
    final double progress = total > 0 ? (completedCount / total) : 0;

    return Semantics(
      label: 'شريط تقدم الدورة: ${(progress * 100).toInt()} بالمائة',
      child: Container(
        margin: const EdgeInsets.only(top: 24),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.primaryColor.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('تقدمك في هذه الدورة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                Text('${(progress * 100).toInt()}%', style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.w900)),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: Colors.grey.withValues(alpha: 0.1),
                valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primaryColor),
                minHeight: 10,
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: 400.ms).moveY(begin: 10, end: 0);
  }

  Widget _buildReviewsSection(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('تقييمات الطلاب ⭐', isDark),
        const SizedBox(height: 16),
        const Text('لا توجد تقييمات حالياً لمشاهدتها.', style: TextStyle(color: Colors.grey, fontSize: 13)),
      ],
    );
  }

  Widget _buildComplaintSection(bool isDark) {
    return AppButton(
      label: 'الإبلاغ عن مشكلة ⚠️',
      variant: AppButtonVariant.outline,
      onTap: () => Navigator.push(context, AppTransitions.slideZoomRoute(SupportComplaintsScreen(courseId: widget.course.id))),
    );
  }

  Widget _buildAIAssistantFab() {
    return FloatingActionButton(
      onPressed: () => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => AiAssistantWidget(lessonDescription: widget.course.description, courseContext: widget.course.title),
      ),
      backgroundColor: AppTheme.primaryColor,
      child: const Icon(Icons.auto_awesome, color: Colors.white),
    );
  }

  Widget _buildAnimatedBlob({double? top, double? right, double? left, double? bottom, required double size, required Color color, required Duration duration}) {
    return Positioned(
      top: top, right: right, left: left, bottom: bottom, 
      child: Container(
        width: size, height: size, 
        decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: color, blurRadius: 100, spreadRadius: 50)])
      ).animate(onPlay: (c) => c.repeat(reverse: true)).move(begin: const Offset(-30, -30), end: const Offset(30, 30), duration: duration, curve: Curves.easeInOutSine)
    );
  }

  Widget _buildImagePlaceholder() {
    return Container(
      color: Colors.grey[200],
      child: const Center(child: Icon(Icons.image_not_supported_outlined, color: Colors.grey)),
    );
  }

  Widget _buildCouponSection(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _appliedCouponCode != null ? Colors.green.withValues(alpha: 0.3) : Colors.transparent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.confirmation_number_outlined, color: AppTheme.primaryColor, size: 20),
              const SizedBox(width: 8),
              Text('هل لديك كوبون خصم؟ 🏷️', style: TextStyle(fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _couponController,
                  enabled: _appliedCouponCode == null,
                  decoration: InputDecoration(
                    hintText: 'ادخل الكود هنا...',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    filled: true,
                    fillColor: isDark ? Colors.black26 : Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              if (_appliedCouponCode == null)
                ElevatedButton(
                  onPressed: _isValidatingCoupon ? null : _validateCoupon,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: _isValidatingCoupon 
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('تطبيق', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                )
              else
                IconButton(
                  onPressed: () => setState(() {
                    _appliedCouponCode = null;
                    _discountedPrice = widget.course.currentPrice;
                    _couponController.clear();
                  }),
                  icon: const Icon(Icons.cancel, color: Colors.redAccent),
                ),
            ],
          ),
          if (_appliedCouponCode != null)
            Padding(
              padding: const EdgeInsets.only(top: 8, right: 4),
              child: Text(
                'تم تطبيق الخصم بنجاح! السعر الجديد: ${_discountedPrice.toInt()} ج.م ✅',
                style: const TextStyle(color: Colors.green, fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _validateCoupon() async {
    final code = _couponController.text.trim().toUpperCase();
    if (code.isEmpty) return;

    setState(() => _isValidatingCoupon = true);

    try {
      final couponDoc = await Supabase.instance.client
          .from('coupons')
          .select()
          .eq('code', code)
          .eq('is_active', true)
          .maybeSingle();

      if (couponDoc == null) {
        if (mounted) ErrorSnackBar.show(context, 'عذراً، هذا الكود غير صالح ❌');
        setState(() {
          _appliedCouponCode = null;
          _discountedPrice = widget.course.currentPrice;
        });
      } else {
        // Check expiry
        final expiryStr = couponDoc['expiry_date'];
        if (expiryStr != null) {
          final expiryDate = DateTime.parse(expiryStr);
          if (expiryDate.isBefore(DateTime.now())) {
            if (mounted) ErrorSnackBar.show(context, 'عذراً، انتهت صلاحية هذا الكود ⛔');
            return;
          }
        }

        final double value = (couponDoc['value'] ?? 0).toDouble();
        final String type = couponDoc['type'] ?? 'percentage';

        double newPrice = widget.course.currentPrice;
        if (type == 'percentage') {
          newPrice = widget.course.currentPrice * (1 - (value / 100));
        } else {
          newPrice = widget.course.currentPrice - value;
        }

        if (newPrice < 0) newPrice = 0;

        setState(() {
          _appliedCouponCode = code;
          _discountedPrice = newPrice;
        });

        if (mounted) SuccessSnackBar.show(context, 'تم تطبيق الخصم بنجاح! 🎉');
      }
    } catch (e) {
      if (mounted) ErrorSnackBar.show(context, 'خطأ في التحقق من الكود: $e');
    } finally {
      if (mounted) setState(() => _isValidatingCoupon = false);
    }
  }
}
