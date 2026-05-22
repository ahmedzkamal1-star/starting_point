import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:one_pixel/core/widgets/premium_widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'chat_room_screen.dart';
import 'private_chat_screen.dart';
import 'smart_bot_screen.dart';
import 'package:one_pixel/core/utils/route_transitions.dart';
import 'package:one_pixel/core/widgets/app_design_components.dart';
import 'package:one_pixel/features/student/screens/support_center_screen.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import 'package:one_pixel/core/services/community_service.dart';
import 'package:one_pixel/features/auth/providers/auth_provider.dart';
import 'package:intl/intl.dart' as intl;
import 'dart:async';
import 'package:one_pixel/core/utils/app_utils.dart';
import 'package:one_pixel/features/common/widgets/premium_loading.dart';
import 'package:one_pixel/core/models/user_role.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:one_pixel/features/student/screens/support_center_screen.dart';
import 'package:one_pixel/core/widgets/app_design_components.dart';

// ✅ مزود البيانات مع التخزين المؤقت (المهمة 2.6)
// ✅ مزود البيانات مع التخزين المؤقت وحساب الحالات غير المقروءة (المهمة 2.6)
final chatsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final uid = ref.watch(authStateProvider.select((state) => state.valueOrNull?.id)) ?? Supabase.instance.client.auth.currentUser?.id;
  if (uid == null) return [];

  final user = ref.watch(userModelProvider).valueOrNull;
  if (user == null) return []; 

  final isAdmin = user.role == UserRole.admin;
  final isTeacher = user.role == UserRole.teacher;
  
  // [PERFORMANCE] جلب تفضيلات المستخدم مرة واحدة لتجنب الـ I/O داخل الـ Tiles
  final prefs = await SharedPreferences.getInstance();
  
  // 1. جلب المجموعات (Groups)
  dynamic groupsQuery;
  if (isAdmin) {
    groupsQuery = Supabase.instance.client.from('chat_groups').select();
  } else if (isTeacher) {
    groupsQuery = Supabase.instance.client.from('chat_groups').select().or('created_by.eq.$uid,is_approved.eq.true');
  } else {
    final dynamic memberResRaw = await Supabase.instance.client.from('member_roles').select('community_id').eq('user_id', uid);
    final List memberRes = (memberResRaw as List?) ?? [];
    final joinedIds = memberRes.map((m) => m['community_id'].toString()).toList();
    
    if (joinedIds.isEmpty) {
      groupsQuery = Supabase.instance.client.from('chat_groups').select().eq('is_approved', true);
    } else {
      // [FIX] Supabase 'in' filter format hardening
      groupsQuery = Supabase.instance.client.from('chat_groups').select().or('id.in.(${joinedIds.join(",")}),is_approved.eq.true');
    }
  }
  
  final dynamic groupsRaw = await groupsQuery;
  final List groups = (groupsRaw as List?) ?? [];
  final merged = <Map<String, dynamic>>[];
  
  for (final dynamic gRaw in groups) {
    final g = gRaw as Map<String, dynamic>;
    bool isRequest = g['is_approved'] == false;
    final chatId = g['id'].toString();
    final lastTimeStr = g['last_message_time'] ?? g['created_at'] ?? '';
    
    // [PERFORMANCE] حساب حالة "غير مقروء" مسبقاً
    final lastRead = prefs.getString('last_read_$chatId') ?? '';
    bool isUnread = false;
    if (lastTimeStr.isNotEmpty) {
      if (lastRead.isEmpty) {
        isUnread = true;
      } else {
        try {
          isUnread = DateTime.parse(lastTimeStr).isAfter(DateTime.parse(lastRead));
        } catch (_) {}
      }
    }

    merged.add({
      ...g, 
      'is_group': true, 
      'is_request': isRequest,
      'is_unread': isUnread,
      'role': g['created_by'] == uid ? 'admin' : 'member', 
      '_sort': lastTimeStr
    });
  }
  
  // 2. جلب المحادثات الخاصة (Direct Chats)
  dynamic directsQuery;
  if (isAdmin) {
    directsQuery = Supabase.instance.client.from('direct_chats').select('*, user2:user2_id(name, photo_url, role), user1:user1_id(name, photo_url, role)');
  } else {
    directsQuery = Supabase.instance.client.from('direct_chats').select('*, user2:user2_id(name, photo_url, role), user1:user1_id(name, photo_url, role)').or('user1_id.eq.$uid,user2_id.eq.$uid');
  }
      
  final dynamic directsRaw = await directsQuery;
  final List directs = (directsRaw as List?) ?? [];
  
  for (final dynamic dRaw in directs) {
    final d = dRaw as Map<String, dynamic>;
    final u1 = d['user1_id']?.toString();
    final u2 = d['user2_id']?.toString();
    
    bool isPersonal = u1 == uid || u2 == uid;
    final partner = u1 == uid ? (d['user2'] as Map?) : (d['user1'] as Map?);
    final String partnerRole = partner?['role']?.toString() ?? 'student';
    final chatId = d['id'].toString();
    final lastTimeStr = d['updated_at'] ?? d['created_at'] ?? '';

    // [PERFORMANCE] حساب حالة "غير مقروء" مسبقاً للمحادثات الخاصة
    final lastRead = prefs.getString('last_read_$chatId') ?? '';
    bool isUnread = false;
    if (lastTimeStr.isNotEmpty) {
      if (lastRead.isEmpty) {
        isUnread = true;
      } else {
        try {
          isUnread = DateTime.parse(lastTimeStr).isAfter(DateTime.parse(lastRead));
        } catch (_) {}
      }
    }

    merged.add({
      ...d, 
      'is_group': false, 
      'is_personal': isPersonal,
      'is_unread': isUnread,
      'partner_role': partnerRole,
      'name': (isAdmin && !isPersonal) ? '${(d['user1'] as Map?)?['name']} ↔️ ${(d['user2'] as Map?)?['name']}' : (partner?['name'] ?? 'مستخدم'), 
      'photo_url': partner?['photo_url'], 
      '_sort': lastTimeStr
    });
  }
  
  merged.sort((a, b) => b['_sort'].toString().compareTo(a['_sort'].toString()));
  return merged;
});

class CommunityChatTab extends ConsumerStatefulWidget {
  const CommunityChatTab({super.key});

  static Future<void> openPrivateChat(BuildContext context, String partnerId, String partnerName, String? partnerPhoto) async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      var chat = await Supabase.instance.client
          .from('direct_chats')
          .select()
          .or('and(user1_id.eq.$uid,user2_id.eq.$partnerId),and(user1_id.eq.$partnerId,user2_id.eq.$uid)')
          .maybeSingle();

      if (chat == null) {
        chat = await Supabase.instance.client.from('direct_chats').insert({'user1_id': uid, 'user2_id': partnerId}).select().single();
      }

      // ✅ استخدام navigatorKey لضمان التنقل حتى بعد إغلاق النافذة المنبثقة
      if (context.mounted) {
        Navigator.push(context, AppTransitions.fadeScaleRoute(PrivateChatScreen(
          chatId: chat['id'].toString(), 
          partnerId: partnerId,
          partnerName: partnerName, 
          partnerPhoto: partnerPhoto
        )));
      }
    } catch (e) { 
      debugPrint('openPrivateChat error: $e');
      if (context.mounted) showErrorSnackBar(context, 'فشل فتح المحادثة: $e');
    }
  }

  @override
  ConsumerState<CommunityChatTab> createState() => _CommunityChatTabState();
}

class _CommunityChatTabState extends ConsumerState<CommunityChatTab> with TickerProviderStateMixin {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  late final TabController _tabCtrl;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    final user = ref.read(userModelProvider).valueOrNull;
    final int tabLength = (user?.role == UserRole.admin) ? 4 : 3;
    _tabCtrl = TabController(length: tabLength, vsync: this);
    // [PERFORMANCE] لا تستخدم setState لكل Scroll، فقط عند تغيير التاب
    _tabCtrl.addListener(() {
      if (!_tabCtrl.indexIsChanging && mounted) setState(() {});
    });
    _searchCtrl.addListener(_onSearchChanged);
  }

  @override
  void dispose() { 
    _tabCtrl.dispose(); 
    _searchCtrl.dispose(); 
    _debounce?.cancel();
    super.dispose(); 
  }

  void _onSearchChanged() {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _searchQuery = _searchCtrl.text.trim().toLowerCase());
    });
  }

  Future<void> _refresh() async {
    ref.invalidate(chatsProvider);
  }

  List<Map<String, dynamic>> _getFiltered(List<Map<String, dynamic>> chats) {
    var list = List<Map<String, dynamic>>.from(chats);
    final user = ref.watch(userModelProvider).valueOrNull;
    final isAdmin = user?.role == UserRole.admin;

    if (isAdmin) {
      // تقسيم الأدمن: (المجتمعات - الخاص - رقابة الطلاب - طلبات الإنشاء)
      if (_tabCtrl.index == 0) list = list.where((c) => c['is_group'] == true && c['is_approved'] == true).toList();
      if (_tabCtrl.index == 1) list = list.where((c) => c['is_group'] == false && c['is_personal'] == true).toList();
      if (_tabCtrl.index == 2) list = list.where((c) => c['is_group'] == false && c['is_personal'] == false).toList();
      if (_tabCtrl.index == 3) list = list.where((c) => c['is_group'] == true && c['is_approved'] == false).toList();
    } else {
      // تقسيم الطالب/المعلم: (المجتمعات - الدعم والمعلمين - الزملاء)
      if (_tabCtrl.index == 0) list = list.where((c) => c['is_group'] == true).toList();
      if (_tabCtrl.index == 1) {
        list = list.where((c) => c['is_group'] == false && (c['partner_role'] == 'teacher' || c['partner_role'] == 'admin')).toList();
        // ✅ إخفاء المحادثات الفارغة للطالب لتقليل "الاقتراحات" العشوائية
        if (user?.role == UserRole.student) {
          list = list.where((c) => c['last_message'] != null || c['is_unread'] == true).toList();
        }
      }
      if (_tabCtrl.index == 2) list = list.where((c) => c['is_group'] == false && c['partner_role'] == 'student').toList();
    }

    if (_searchQuery.isNotEmpty) list = list.where((c) => (c['name'] ?? '').toString().toLowerCase().contains(_searchQuery)).toList();
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = ref.watch(userModelProvider).valueOrNull;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: Text('المجتمع التعليمي 💬', style: TextStyle(fontWeight: FontWeight.w900, color: isDark ? Colors.white : const Color(0xFF1E293B))),
          centerTitle: false,
          backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
          elevation: 0,
          actions: [
            IconButton(
              onPressed: _showFabMenu,
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), shape: BoxShape.circle),
                child: const Icon(Icons.add_rounded, color: AppTheme.primaryColor),
              ),
              tooltip: 'تفاعل جديد',
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Stack(
          children: [
            // Clean Minimalist Background
            Container(color: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC)),
            Positioned.fill(child: SubtleStardust()),
            
            SafeArea(
              child: Column(
                children: [
                  _buildModernSearchBar(isDark),
                  if (user != null) _buildGlassTabs(isDark),
                  Expanded(child: _buildChatList(isDark)),
                ],
              ),
            ),
            Positioned(
              bottom: 105,
              left: 20,
              child: _buildPremiumFab(isDark),
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildModernSearchBar(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white, 
          borderRadius: BorderRadius.circular(24), 
          border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.03)),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.03), blurRadius: 20, offset: const Offset(0, 8))
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: TextField(
              controller: _searchCtrl,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                hintText: 'ابحث عن مجتمع أو زميل بذكاء...', 
                hintStyle: TextStyle(color: isDark ? Colors.white24 : Colors.grey.shade400, fontSize: 13), 
                prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.primaryColor), 
                border: InputBorder.none, 
                contentPadding: const EdgeInsets.symmetric(vertical: 16)
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGlassTabs(bool isDark) {
    final user = ref.watch(userModelProvider).valueOrNull;
    final isAdmin = user?.role == UserRole.admin;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Container(
        height: 45,
        decoration: BoxDecoration(color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16)),
        child: TabBar(
          controller: _tabCtrl,
          indicator: BoxDecoration(gradient: const LinearGradient(colors: [AppTheme.primaryColor, Color(0xFFF59E0B)]), borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.3), blurRadius: 10)]),
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          labelColor: Colors.white,
          unselectedLabelColor: isDark ? Colors.white38 : Colors.black38,
          labelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
          tabs: isAdmin 
            ? const [
                Tab(text: 'المجتمعات'), 
                Tab(text: 'الخاص بي'), 
                Tab(text: 'رقابة الطلاب'), 
                Tab(text: 'طلبات الإنشاء')
              ]
            : const [
                Tab(text: 'المجتمعات'), 
                Tab(text: 'الدعم والمعلمين'),
                Tab(text: 'الزملاء')
              ],
        ),
      ),
    );
  }

  Widget _buildChatList(bool isDark) {
    final chatsAsync = ref.watch(chatsProvider);
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;

    return chatsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
            const SizedBox(height: 16),
            const Text('فشل تحميل المحادثات'),
            TextButton(onPressed: _refresh, child: const Text('إعادة المحاولة')),
          ],
        ),
      ),
      data: (chats) {
        final list = _getFiltered(chats);
        final user = ref.read(userModelProvider).valueOrNull;
        final bool isSupportTab = _tabCtrl.index == 1 && user?.role == UserRole.student;

        if (list.isEmpty && !isSupportTab) return _buildEmptyState(isDark);
        
        return RefreshIndicator(
          onRefresh: _refresh,
          color: AppTheme.primaryColor,
          child: ListView.builder(
            padding: EdgeInsets.fromLTRB(20, 8, 20, keyboardHeight > 0 ? 20 : 140),
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            itemCount: list.length + (isSupportTab ? 1 : 0),
            itemBuilder: (_, i) {
              if (isSupportTab && i == 0) {
                return _buildSupportHeader(context, isDark);
              }
              final chat = list[isSupportTab ? i - 1 : i];
              return _PremiumChatTile(
                chat: chat, 
                isDark: isDark, 
                index: i, 
                onTap: () => _openChat(chat),
                onLongPress: () => _showDeleteChatConfirmation(chat),
              );
            },
          ),
        );
      },
    );
  }

  void _showDeleteChatConfirmation(Map<String, dynamic> chat) {
    final bool isGroup = chat['is_group'] == true;
    final String chatName = chat['name'] ?? 'هذه المحادثة';
    
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(isGroup ? 'مغادرة المجتمع؟ 🛑' : 'حذف المحادثة؟ 🗑️', style: const TextStyle(fontWeight: FontWeight.w900)),
          content: Text(
            isGroup 
              ? 'هل أنت متأكد من مغادرة "$chatName"؟ لن تتمكن من رؤية الرسائل إلا بعد الانضمام مجدداً.'
              : 'سيتم حذف المحادثة مع "$chatName" نهائياً وإزالتها من قائمة المجتمع لديك.',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                await _deleteChat(chat);
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: Text(isGroup ? 'مغادرة' : 'حذف نهائي', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSupportHeader(BuildContext context, bool isDark) {
    return Column(
      children: [
        _buildSupportActionCard(
          context: context,
          isDark: isDark,
          title: 'PIXEL 🤖 المساعد الذكي',
          subtitle: 'ابحث عن كورسات، وتواصل مع الدعم الفني بذكاء',
          icon: Icons.smart_toy_rounded,
          color: Colors.purpleAccent,
          onTap: () => Navigator.push(context, AppTransitions.fadeScaleRoute(const SmartBotScreen())),
        ),
        const SizedBox(height: 12),
        _buildSupportActionCard(
          context: context,
          isDark: isDark,
          title: 'مركز الدعم والمساعدة 🎧',
          subtitle: 'تواصل مع الإدارة مباشرة لحل مشاكلك',
          icon: Icons.support_agent_rounded,
          color: AppTheme.primaryColor,
          onTap: () => Navigator.push(context, AppTransitions.fadeScaleRoute(SupportCenterScreen())),
        ),
        const SizedBox(height: 12),
        _buildSupportActionCard(
          context: context,
          isDark: isDark,
          title: 'مراسلة معلم محدد 👨‍🏫',
          subtitle: 'ابحث عن معلمك وابدأ المحادثة معه',
          icon: Icons.person_search_rounded,
          color: Colors.blueAccent,
          onTap: _showUserSearchDialog,
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Row(
            children: [
              Text('المحادثات النشطة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
              SizedBox(width: 8),
              Expanded(child: Divider(thickness: 0.5)),
            ],
          ),
        ),
      ],
    ).animate().fadeIn().slideY(begin: 0.1);
  }

  Widget _buildSupportActionCard({
    required BuildContext context,
    required bool isDark,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return AppSurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      color: color.withValues(alpha: 0.05),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(15)),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                Text(subtitle, style: TextStyle(color: Colors.grey.withValues(alpha: 0.7), fontSize: 11, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color.withValues(alpha: 0.5)),
        ],
      ),
    );
  }

  Future<void> _deleteChat(Map<String, dynamic> chat) async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    
    context.showPremiumLoading(message: 'جاري الحذف... ✨');
    
    try {
      if (chat['is_group'] == true) {
        // مغادرة المجموعة
        await Supabase.instance.client.from('member_roles').delete().eq('user_id', uid).eq('community_id', chat['id']);
      } else {
        // حذف المحادثة الخاصة
        await Supabase.instance.client.from('direct_chats').delete().eq('id', chat['id']);
      }
      
      ref.invalidate(chatsProvider);
      if (mounted) {
        context.hidePremiumLoading();
        showSuccessSnackBar(context, 'تم حذف المحادثة بنجاح ✅');
      }
    } catch (e) {
      if (mounted) {
        context.hidePremiumLoading();
        showErrorSnackBar(context, 'فشل الحذف: $e');
      }
    }
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.forum_outlined, size: 64, color: Colors.grey.withValues(alpha: 0.2)),
          const SizedBox(height: 16),
          Text('لا توجد محادثات نشطة حالياً', style: TextStyle(color: Colors.grey.withValues(alpha: 0.5), fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildPremiumFab(bool isDark) {
    return const SizedBox.shrink(); // Moved to AppBar
  }

  void _showFabMenu() {
    final user = ref.read(userModelProvider).valueOrNull;
    final isAdminOrTeacher = user?.role == UserRole.admin || user?.role == UserRole.teacher;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 20, spreadRadius: 5)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 25),
            const Text('ابدأ محادثة جديدة 💬', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            const SizedBox(height: 25),
            _buildFabMenuItem(
              icon: Icons.person_search_rounded,
              title: 'بحث عن زملاء 👤',
              subtitle: 'بدء دردشة خاصة مع أحد الزملاء',
              onTap: () {
                Navigator.pop(context);
                _showUserSearchDialog();
              },
            ),
            const SizedBox(height: 15),
            _buildFabMenuItem(
              icon: Icons.groups_rounded,
              title: 'إنشاء مجتمع جديد 🏘️',
              subtitle: isAdminOrTeacher ? 'مجاني للأدمن والمعلمين' : 'تكلفة الإنشاء: 500 نقطة ✨',
              color: AppTheme.primaryColor,
              onTap: () {
                Navigator.pop(context);
                _showCreateCommunityDialog();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFabMenuItem({required IconData icon, required String title, required String subtitle, required VoidCallback onTap, Color? color}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.02),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: (color ?? Colors.blue).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(15)),
              child: Icon(icon, color: color ?? Colors.blue),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  Text(subtitle, style: TextStyle(color: Colors.grey.withValues(alpha: 0.7), fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey.withValues(alpha: 0.5)),
          ],
        ),
      ),
    );
  }

  void _showCreateCommunityDialog() {
    final nameCtrl = TextEditingController();
    final user = ref.read(userModelProvider).valueOrNull;
    final isStudent = user?.role == UserRole.student;
    
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          scrollable: true,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          title: const Text('إنشاء مجتمع جديد 🏘️', style: TextStyle(fontWeight: FontWeight.w900)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isStudent)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(color: Colors.amber.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.amber.withValues(alpha: 0.3))),
                  child: Row(
                    children: [
                      const Icon(Icons.stars_rounded, color: Colors.amber, size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Text('سيتم خصم 500 نقطة من رصيدك الحالي (${user?.points ?? 0} نقطة)', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
                    ],
                  ),
                ),
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  hintText: 'اسم المجتمع (مثلاً: دفعة 2024)',
                  prefixIcon: const Icon(Icons.badge_outlined),
                  filled: true,
                  fillColor: Colors.black.withValues(alpha: 0.05),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء', style: TextStyle(color: Colors.grey))),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                
                if (isStudent && ((user?.points ?? 0) < 500)) {
                  showErrorSnackBar(context, 'عذراً، رصيدك من النقاط غير كافٍ 🛑');
                  return;
                }

                Navigator.pop(context);
                context.showPremiumLoading(message: 'جاري إنشاء المجتمع... ✨');
                
                try {
                  await CommunityService().createCommunity(name, 'مجتمع جديد', null);
                  ref.invalidate(chatsProvider);
                  if (isStudent) ref.invalidate(userModelProvider); // Refresh points
                  if (context.mounted) {
                    context.hidePremiumLoading();
                    showSuccessSnackBar(context, 'تم إرسال طلب إنشاء المجتمع للأدمن للموافقة عليه! ✨');
                  }
                } catch (e) {
                  if (context.mounted) {
                    context.hidePremiumLoading();
                    showErrorSnackBar(context, 'حدث خطأ أثناء الإنشاء: $e');
                  }
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: const Text('إنشاء الآن', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  // ... [Keep helper dialogs logic from previous version but refined] ...
  void _showUserSearchDialog() {
    final searchCtrl = TextEditingController();
    Timer? dialogDebounce;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (statefulCtx, setDialogState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return AlertDialog(
            title: const Text('بحث عن زملاء 👤', style: TextStyle(fontWeight: FontWeight.w900)),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: searchCtrl,
                      decoration: InputDecoration(
                        hintText: 'اكتب اسم الزميل...', 
                        prefixIcon: const Icon(Icons.search_rounded), 
                        filled: true, 
                        fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05), 
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none)
                      ),
                      onChanged: (val) {
                        if (dialogDebounce?.isActive ?? false) dialogDebounce!.cancel();
                        dialogDebounce = Timer(const Duration(milliseconds: 300), () {
                          setDialogState(() {});
                        });
                      },
                    ),
                    const SizedBox(height: 20),
                    if (searchCtrl.text.length > 2)
                      FutureBuilder<List<Map<String, dynamic>>>(
                        future: Supabase.instance.client.from('profiles').select().ilike('name', '%${searchCtrl.text}%').neq('id', Supabase.instance.client.auth.currentUser?.id ?? '').limit(10),
                        builder: (ctx, snapshot) {
                          if (snapshot.hasError) return const Center(child: Text('خطأ في البحث 🛑'));
                          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                          
                          final users = snapshot.data ?? [];
                          if (users.isEmpty) return const Center(child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Text('لم يتم العثور على زملاء بهذا الاسم 🔍', style: TextStyle(color: Colors.grey)),
                          ));
  
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: users.map((u) {
                              final isTeacher = u['role'] == 'teacher';
                              final isAdmin = u['role'] == 'admin';
                              
                              return ListTile(
                                leading: Stack(
                                  children: [
                                    CircleAvatar(
                                      backgroundImage: u['photo_url'] != null ? CachedNetworkImageProvider(u['photo_url']) : null, 
                                      child: u['photo_url'] == null ? const Icon(Icons.person) : null
                                    ),
                                    if (isTeacher || isAdmin)
                                      Positioned(
                                        bottom: 0,
                                        right: 0,
                                        child: Container(
                                          padding: const EdgeInsets.all(2),
                                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                                          child: Icon(
                                            isAdmin ? Icons.shield_rounded : Icons.verified_rounded, 
                                            size: 12, 
                                            color: isAdmin ? Colors.redAccent : Colors.blue
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        u['name'] ?? 'مستخدم', 
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    if (isTeacher || isAdmin)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: isAdmin ? Colors.redAccent.withValues(alpha: 0.1) : Colors.blue.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          isAdmin ? 'إدارة' : 'معلم',
                                          style: TextStyle(
                                            fontSize: 9, 
                                            fontWeight: FontWeight.bold, 
                                            color: isAdmin ? Colors.redAccent : Colors.blue
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                trailing: IconButton(
                                  icon: const Icon(Icons.chat_bubble_outline_rounded, color: AppTheme.primaryColor), 
                                  onPressed: () { 
                                    Navigator.pop(statefulCtx); // Close dialog using the dialog's context
                                    // Use the outer `context` from the State which is guaranteed to be mounted
                                    CommunityChatTab.openPrivateChat(context, u['id'].toString(), u['name'] ?? 'مستخدم', u['photo_url']); 
                                  }
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
        );
      },
    ),
  ).then((_) => dialogDebounce?.cancel());
}
  void _openChat(Map<String, dynamic> chat) {
    if (chat['is_group'] == true) {
      Navigator.push(context, AppTransitions.fadeScaleRoute(ChatRoomScreen(groupId: chat['id'].toString(), groupName: chat['name'] ?? 'مجتمع', isPrivate: chat['is_private'] ?? false, onlyAdminsCanChat: chat['only_admins_can_chat'] ?? false, createdBy: chat['created_by'] ?? ''))).then((_) => _refresh());
    } else {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      final user = ref.read(userModelProvider).valueOrNull;
      final isAdmin = user?.role == UserRole.admin;
      final isViewOnlyAdmin = isAdmin && chat['is_personal'] == false;
      
      // إذا كان أدمن يراقب، نختار الطرف الثاني كشريك للعرض، وإلا نستخدم المنطق العادي
      final partnerId = isViewOnlyAdmin 
          ? chat['user2_id'] 
          : (chat['user1_id'] == uid ? chat['user2_id'] : chat['user1_id']);

      // تحضير البيانات بشكل صريح لتجنب أخطاء التصريف
      String pName = 'مستخدم';
      String? pPhoto;

      if (isViewOnlyAdmin) {
        final u2 = chat['user2'] as Map?;
        pName = u2?['name']?.toString() ?? 'مستخدم';
        pPhoto = u2?['photo_url']?.toString();
      } else {
        pName = chat['name']?.toString() ?? 'مستخدم';
        pPhoto = chat['photo_url']?.toString();
      }

      Navigator.push(
        context, 
        AppTransitions.fadeScaleRoute(
          PrivateChatScreen(
            chatId: chat['id'].toString(), 
            partnerId: partnerId.toString(),
            partnerName: pName, 
            partnerPhoto: pPhoto,
          ),
        ),
      ).then((_) => _refresh());
    }
  }
}

class _PremiumChatTile extends StatelessWidget {
  const _PremiumChatTile({required this.chat, required this.isDark, required this.index, required this.onTap, this.onLongPress});
  final Map<String, dynamic> chat; final bool isDark; final int index; final VoidCallback onTap;
  final VoidCallback? onLongPress;

  String getFormattedTime(DateTime? time) {
    if (time == null) return '';
    final now = DateTime.now();
    final difference = now.difference(time);
    if (difference.inDays == 0 && time.day == now.day) {
      return intl.DateFormat('hh:mm a', 'en').format(time); // e.g. 10:30 PM
    } else if (difference.inDays == 1 || (difference.inDays == 0 && time.day != now.day)) {
      return 'أمس';
    } else if (difference.inDays < 7) {
      final days = ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
      return days[time.weekday % 7];
    } else {
      return intl.DateFormat('yyyy/MM/dd').format(time);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isGroup = chat['is_group'] == true;
    final name = chat['name'] ?? 'بدون اسم';
    final lastMsg = chat['last_message'] ?? (isGroup ? 'تفاعل الآن مع المجتمع ✨' : 'ابدأ المحادثة...');
    final time = chat['_sort'] != null && chat['_sort'] != '' ? DateTime.tryParse(chat['_sort'].toString()) : null;
    final isUnread = chat['is_unread'] == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.03)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05), 
            blurRadius: 20, 
            offset: const Offset(0, 8)
          )
        ],
      ),
      child: Stack(
        children: [
          // Slack/Discord-style unread shimmering vertical accent bar on the right (RTL format)
          if (isUnread)
            Positioned(
              top: 22, bottom: 22, right: 0,
              child: Container(
                width: 4,
                decoration: const BoxDecoration(
                  color: AppTheme.primaryColor,
                  borderRadius: BorderRadius.only(
                    topRight: Radius.circular(4),
                    bottomRight: Radius.circular(4),
                  ),
                ),
              ).animate(onPlay: (c) => c.repeat(reverse: true)).shimmer(duration: 1500.ms),
            ),
          ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: ListTile(
                onTap: onTap,
                onLongPress: onLongPress,
                contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                leading: Hero(
                  tag: isGroup ? 'group_avatar_${chat['id']}' : 'chat_avatar_${chat['id']}',
                  child: Container(
                    width: 56, height: 56,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isGroup 
                          ? [AppTheme.primaryColor, const Color(0xFFF59E0B)] 
                          : [Colors.blueAccent, Colors.cyan.shade600],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      image: chat['photo_url'] != null && chat['photo_url'].toString().isNotEmpty
                          ? DecorationImage(
                              image: CachedNetworkImageProvider(chat['photo_url'].toString()),
                              fit: BoxFit.cover,
                            )
                          : null,
                      boxShadow: [
                        BoxShadow(
                          color: (isGroup ? AppTheme.primaryColor : Colors.blueAccent).withValues(alpha: 0.25), 
                          blurRadius: 10,
                          offset: const Offset(0, 4)
                        )
                      ],
                    ),
                    child: (chat['photo_url'] == null || chat['photo_url'].toString().isEmpty)
                      ? Center(
                          child: Text(
                            name.isNotEmpty ? name.substring(0, 1).toUpperCase() : '👤',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        )
                      : null,
                  ),
                ),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        name, 
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: -0.3)
                      )
                    ),
                    if (time != null) 
                      Text(
                        getFormattedTime(time), 
                        style: TextStyle(
                          fontSize: 10, 
                          color: isUnread 
                              ? AppTheme.primaryColor 
                              : (isDark ? Colors.white30 : Colors.grey.shade400), 
                          fontWeight: FontWeight.bold,
                        )
                      ),
                  ],
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          lastMsg, 
                          maxLines: 1, 
                          overflow: TextOverflow.ellipsis, 
                          style: TextStyle(
                            fontSize: 12, 
                            color: isUnread
                                ? (isDark ? Colors.white : Colors.black87)
                                : (isDark ? Colors.white38 : Colors.grey.shade600), 
                            fontWeight: isUnread ? FontWeight.bold : FontWeight.w500,
                          )
                        )
                      ),
                      if (isUnread) _buildUnreadDot(),
                    ],
                  ),
                ),
                trailing: Icon(Icons.arrow_back_ios_new_rounded, size: 14, color: isDark ? Colors.white10 : Colors.grey.shade300),
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: (index * 50).ms).slideX(begin: 0.1, curve: Curves.easeOutCubic);
  }

  Widget _buildUnreadDot() {
    return Container(
      width: 8,
      height: 8,
      margin: const EdgeInsets.only(right: 8),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.5), blurRadius: 10, spreadRadius: 2)],
      ),
    ).animate(onPlay: (c) => c.repeat()).scale(begin: const Offset(0.8, 0.8), end: const Offset(1.2, 1.2), duration: 1000.ms, curve: Curves.easeInOut);
  }
}


