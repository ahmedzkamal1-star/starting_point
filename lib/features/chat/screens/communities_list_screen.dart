import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'community_chat_screen.dart';
import 'create_community_screen.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/services/community_service.dart';

// ═══════════════════════════════════════════════════════════════
//  CommunitiesListScreen  —  Future-based, no Realtime timeout
// ═══════════════════════════════════════════════════════════════
class CommunitiesListScreen extends StatefulWidget {
  const CommunitiesListScreen({super.key});

  @override
  State<CommunitiesListScreen> createState() => _CommunitiesListScreenState();
}

class _CommunitiesListScreenState extends State<CommunitiesListScreen> {
  final _sb = Supabase.instance.client;
  final _codeCtrl = TextEditingController();

  String? _uid;
  bool _isJoining = false;
  bool _isLoading = true;
  bool _hasError = false;
  String _errorMsg = '';
  List<Map<String, dynamic>> _communities = [];

  @override
  void initState() {
    super.initState();
    _uid = _sb.auth.currentUser?.id;
    _load();
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  // ── load ──────────────────────────────────────────────────────
  Future<void> _load() async {
    if (_uid == null || !mounted || _isLoading) return;
    setState(() { _isLoading = true; _hasError = false; });
    try {
      // [SECURITY] جلب المجموعات التي ينتمي لها المستخدم عبر جدول الأدوار
      final dynamic myRolesRaw = await _sb
          .from('member_roles')
          .select('community_id')
          .eq('user_id', _uid!);
      
      final List myRoles = myRolesRaw as List? ?? [];
      final myIds = myRoles
          .map((r) => (r as Map<String, dynamic>)['community_id'].toString())
          .toList();

      if (myIds.isEmpty) {
        if (mounted) setState(() { _communities = []; _isLoading = false; });
        return;
      }

      final dynamic dataRaw = await _sb
          .from('chat_groups')
          .select()
          .inFilter('id', myIds)
          .order('last_message_time', ascending: false);

      if (mounted) {
        setState(() { 
          _communities = (dataRaw as List?)?.cast<Map<String, dynamic>>() ?? []; 
          _isLoading = false; 
        });
      }
    } catch (e) {
      if (mounted) setState(() { _isLoading = false; _hasError = true; _errorMsg = e.toString(); });
    }
  }

  // ── join by code ──────────────────────────────────────────────
  Future<void> _joinByCode() async {
    if (_isJoining || _uid == null) return;
    setState(() => _isJoining = true);
    try {
      final code = _codeCtrl.text.trim().toLowerCase();
      if (code.length < 4) { showErrorSnackBar(context, 'الكود قصير جداً'); return; }

      // 1. البحث عن المجتمع بالكود
      final group = await _sb.from('chat_groups').select().eq('join_code', code).maybeSingle();
      if (group == null) { if (mounted) showErrorSnackBar(context, 'كود غير صحيح ❌'); return; }

      final groupId = group['id'];
      if (groupId == null) {
        if (mounted) showErrorSnackBar(context, 'بيانات المجتمع غير صالحة');
        return;
      }

      // 2. فحص إذا كان عضواً بالفعل
      final existing = await _sb
          .from('member_roles')
          .select()
          .match({'community_id': groupId, 'user_id': _uid!})
          .maybeSingle();

      if (existing != null) { 
        if (mounted) showErrorSnackBar(context, 'أنت عضو بالفعل في هذا المجتمع'); 
        return; 
      }

      // 3. الانضمام الفعلي
      final communityService = CommunityService();
      await communityService.addMember(groupId.toString(), _uid!, 'member');

      _codeCtrl.clear();
      if (mounted) { 
        showSuccessSnackBar(context, 'تم الانضمام لـ "${group['name']}" ✅'); 
        // [PERFORMANCE] بدل تحميل الكل، نقوم بتحديث الحالة محلياً إذا أمكن أو عمل تحديث سريع
        _load(); 
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'خطأ: $e');
    } finally {
      if (mounted) setState(() => _isJoining = false);
    }
  }

  // ── open ──────────────────────────────────────────────────────
  void _open(Map<String, dynamic> data) {
    if (!(data['is_approved'] ?? true)) {
      showErrorSnackBar(context, 'المجتمع قيد المراجعة ⏳');
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CommunityChatScreen(
          communityId: data['id'].toString(),
          communityName: data['name'] ?? '',
        ),
      ),
    ).then((_) => _load());
  }

  // ═══════════════════════════════════════════════════════════════
  //  BUILD
  // ═══════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppTheme.backgroundDark : const Color(0xFFF2F5FF);

    if (_uid == null) {
      return Scaffold(
        backgroundColor: bg,
        body: Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.lock_outline_rounded, size: 56, color: isDark ? Colors.white24 : Colors.black26),
            const SizedBox(height: 14),
            const Text('يرجى تسجيل الدخول 🔒', style: TextStyle(fontSize: 15)),
          ]),
        ),
      );
    }

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bg,
        body: RefreshIndicator(
          onRefresh: _load,
          color: AppTheme.primaryColor,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              _AppBar(isDark: isDark, bg: bg),
              SliverToBoxAdapter(child: _JoinCard(ctrl: _codeCtrl, isDark: isDark, isJoining: _isJoining, onJoin: _joinByCode)),
              SliverToBoxAdapter(child: _SectionTitle(isDark: isDark, onRefresh: _load)),
              _buildBody(isDark),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            if (_isJoining || _isLoading) return; // Basic guard
            Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateCommunityScreen())).then((_) => _load());
          },
          backgroundColor: AppTheme.primaryColor,
          elevation: 8,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          icon: const Icon(Icons.add_rounded, color: Colors.white),
          label: const Text('إنشاء مجتمع', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
        ).animate().scale(delay: 300.ms, curve: Curves.elasticOut),
      ),
    );
  }

  // ── body sliver ───────────────────────────────────────────────
  Widget _buildBody(bool isDark) {
    if (_isLoading) {
      return const SliverFillRemaining(child: Center(child: CircularProgressIndicator()));
    }

    if (_hasError) {
      return SliverFillRemaining(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.wifi_off_rounded, size: 48, color: Colors.redAccent),
              const SizedBox(height: 12),
              const Text('تعذّر التحميل', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 6),
              Text(_errorMsg, style: const TextStyle(fontSize: 11, color: Colors.grey), textAlign: TextAlign.center),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('إعادة المحاولة'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.primaryColor,
                  side: BorderSide(color: AppTheme.primaryColor.withValues(alpha: 0.5)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ]),
          ),
        ),
      );
    }

    if (_communities.isEmpty) {
      return SliverFillRemaining(
        child: Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.06), shape: BoxShape.circle),
              child: Icon(Icons.group_off_rounded, size: 50, color: isDark ? Colors.white24 : Colors.black26),
            ).animate().scale(curve: Curves.elasticOut),
            const SizedBox(height: 18),
            Text('لا توجد مجتمعات بعد',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: isDark ? Colors.white54 : Colors.black45)),
            const SizedBox(height: 8),
            Text('انضم إلى مجتمعات أو أنشئ مجتمعاً خاصاً بك',
                style: TextStyle(fontSize: 12, color: isDark ? Colors.white24 : Colors.black26)),
          ]),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (_, i) => _CommunityTile(data: _communities[i], isDark: isDark, index: i, onTap: () => _open(_communities[i])),
          childCount: _communities.length,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
//  Extracted sub-widgets
// ═══════════════════════════════════════════════════════════════

class _AppBar extends StatelessWidget {
  const _AppBar({required this.isDark, required this.bg});
  final bool isDark;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 120, pinned: true, centerTitle: true,
      backgroundColor: bg, surfaceTintColor: Colors.transparent, elevation: 0,
      flexibleSpace: FlexibleSpaceBar(
        centerTitle: true,
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [AppTheme.primaryColor, AppTheme.primaryColor.withValues(alpha: 0.7)]),
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(Icons.groups_rounded, size: 16, color: Colors.white),
          ),
          const SizedBox(width: 8),
          const Text('مجتمعات التعلم', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        ]),
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark ? [AppTheme.backgroundDark, bg] : [AppTheme.primaryColor.withValues(alpha: 0.05), bg],
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
            ),
          ),
        ),
      ),
    );
  }
}

class _JoinCard extends StatelessWidget {
  const _JoinCard({required this.ctrl, required this.isDark, required this.isJoining, required this.onJoin});
  final TextEditingController ctrl;
  final bool isDark, isJoining;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 12)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: Colors.amber.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(9)),
            child: const Icon(Icons.vpn_key_rounded, size: 16, color: Colors.amber),
          ),
          const SizedBox(width: 10),
          Text('انضم عبر كود الدعوة',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: isDark ? Colors.white : Colors.black87)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
              controller: ctrl,
              textAlign: TextAlign.center,
              textDirection: ui.TextDirection.ltr,
              style: TextStyle(letterSpacing: 2.5, fontWeight: FontWeight.w800, fontSize: 15, color: isDark ? Colors.white : Colors.black87),
              decoration: InputDecoration(
                hintText: 'أدخل الكود',
                hintStyle: TextStyle(letterSpacing: 0, fontSize: 12, fontWeight: FontWeight.normal, color: isDark ? Colors.white30 : Colors.black.withValues(alpha: 0.3)),
                filled: true,
                fillColor: isDark ? AppTheme.backgroundDark : Colors.grey.shade100,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              ),
              onSubmitted: (_) => onJoin(),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: isJoining ? null : onJoin,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                disabledBackgroundColor: AppTheme.primaryColor.withValues(alpha: 0.5),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                elevation: 0,
              ),
              child: isJoining
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text('انضمام', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ),
        ]),
      ]),
    ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.06);
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.isDark, required this.onRefresh});
  final bool isDark;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Row(children: [
        Container(
          width: 4, height: 18,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppTheme.primaryColor, AppTheme.primaryColor.withValues(alpha: 0.3)],
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Text('مجتمعاتي',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: isDark ? Colors.white70 : Colors.black87)),
        const Spacer(),
        GestureDetector(
          onTap: onRefresh,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.refresh_rounded, size: 16, color: isDark ? Colors.white38 : Colors.black38),
          ),
        ),
      ]),
    );
  }
}

class _CommunityTile extends StatelessWidget {
  const _CommunityTile({required this.data, required this.isDark, required this.index, required this.onTap});
  final Map<String, dynamic> data;
  final bool isDark;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = data['name'] ?? 'بدون عنوان';
    final subtitle = data['last_message'] ?? data['description'] ?? 'محيط تعليمي متميز';
    final photo = data['image_url']?.toString() ?? '';
    final isApproved = data['is_approved'] ?? true;
    final membersCount = data['member_count'] ?? 0;
    final lastTime = data['last_message_time'];

    Widget _icon() => Icon(Icons.groups_rounded, color: Colors.white, size: 28);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isApproved
              ? (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.04))
              : Colors.orange.withValues(alpha: 0.25),
        ),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.15 : 0.04), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              // Avatar
              Container(
                width: 54, height: 54,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  color: _categoryColor(data['category'] ?? ''),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: photo.isNotEmpty
                      ? CachedNetworkImage(imageUrl: photo, fit: BoxFit.cover, errorWidget: (_, __, ___) => _icon())
                      : _icon(),
                ),
              ),
              const SizedBox(width: 12),

              // Info
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(name,
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: isDark ? Colors.white : Colors.black87),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    if (!isApproved)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: Colors.orange.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
                        child: const Text('قيد المراجعة', style: TextStyle(fontSize: 9, color: Colors.orange, fontWeight: FontWeight.w700)),
                      ),
                    if (lastTime != null)
                      Text(_fmt(lastTime), style: TextStyle(fontSize: 10, color: isDark ? Colors.white30 : Colors.black.withValues(alpha: 0.3))),
                  ]),
                  const SizedBox(height: 4),
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: isDark ? Colors.white38 : Colors.black38)),
                  const SizedBox(height: 5),
                  Row(children: [
                    Icon(Icons.people_outline_rounded, size: 11, color: isDark ? Colors.white24 : Colors.black26),
                    const SizedBox(width: 3),
                    Text('$membersCount عضو', style: TextStyle(fontSize: 10, color: isDark ? Colors.white24 : Colors.black26)),
                  ]),
                ]),
              ),

              const SizedBox(width: 6),
              Icon(Icons.chevron_left_rounded, size: 18, color: isDark ? Colors.white24 : Colors.black26),
            ]),
          ),
          Positioned.fill(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(20),
                splashColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                highlightColor: AppTheme.primaryColor.withValues(alpha: 0.05),
              ),
            ),
          ),
        ],
      ),
    ).animate()
      .fadeIn(delay: Duration(milliseconds: index * 55), duration: 200.ms)
      .scale(begin: const Offset(0.97, 0.97), duration: 150.ms, curve: Curves.easeOut)
      .slideX(begin: 0.03, curve: Curves.easeOut);
  }

  // Helper to get dynamic card color based on community category
  Color _categoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'programming':
        return Colors.blue.shade700;
      case 'education':
        return Colors.amber.shade600;
      case 'ai':
        return Colors.deepPurple.shade600;
      default:
        return AppTheme.primaryColor.withValues(alpha: 0.1);
    }
  }

  String _fmt(dynamic ts) {
    try {
      final d = DateTime.tryParse(ts.toString())?.toLocal();
      if (d == null) return '';
      final diff = DateTime.now().difference(d);
      if (diff.inDays > 0) return '${d.day}/${d.month}';
      
      // [UX] تحسين عرض الوقت بصيغة AM/PM
      final hour = d.hour == 0 ? 12 : (d.hour > 12 ? d.hour - 12 : d.hour);
      final amPm = d.hour < 12 ? 'ص' : 'م';
      return '$hour:${d.minute.toString().padLeft(2, '0')} $amPm';
    } catch (_) { return ''; }
  }
}
