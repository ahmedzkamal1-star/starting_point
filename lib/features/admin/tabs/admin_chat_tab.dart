import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import '../../chat/chat_room_screen.dart';
import '../../chat/private_chat_screen.dart';
import '../../chat/community_chat_tab.dart'; // To reuse openPrivateChat if needed
import 'package:one_pixel/core/services/community_service.dart'; // Import service for approval
import 'package:one_pixel/core/utils/route_transitions.dart';
import '../../chat/community_settings_screen.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import '../../auth/providers/auth_provider.dart';
import 'package:one_pixel/core/models/user_role.dart';
import 'package:intl/intl.dart' as intl;

// ✅ Admin Chats Provider
final adminChatsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final uid = Supabase.instance.client.auth.currentUser?.id;
  if (uid == null) return [];
  
  // 1. Fetch All Groups for Admin
  final groups = await Supabase.instance.client.from('chat_groups').select();
  
  // 2. Fetch Direct Chats for Admin
  final directs = await Supabase.instance.client
      .from('direct_chats')
      .select('*, user2:user2_id(name, photo_url, role), user1:user1_id(name, photo_url, role)');
      
  final merged = <Map<String, dynamic>>[];
  
  for (final g in groups) {
    merged.add({
      ...g, 
      'is_group': true, 
      '_sort': g['last_message_time'] ?? g['created_at'] ?? ''
    });
  }
  
  for (final d in directs) {
    final partner = d['user1_id'] == uid ? d['user2'] : d['user1'];
    final other = d['user1_id'] == uid ? d['user1'] : d['user2'];
    
    // For admin monitoring, if admin is not participant, show both names
    final displayName = (d['user1_id'] == uid || d['user2_id'] == uid) 
        ? (partner?['name'] ?? 'مستخدم')
        : '${d['user1']?['name'] ?? '؟'} ↔ ${d['user2']?['name'] ?? '؟'}';

    merged.add({
      ...d, 
      'is_group': false, 
      'name': displayName, 
      'photo_url': partner?['photo_url'], 
      'partner_id': d['user1_id'] == uid ? d['user2_id'] : d['user1_id'],
      '_sort': d['updated_at'] ?? d['created_at'] ?? ''
    });
  }
  
  merged.sort((a, b) => b['_sort'].toString().compareTo(a['_sort'].toString()));
  return merged;
});

class AdminChatTab extends ConsumerStatefulWidget {
  const AdminChatTab({super.key});

  @override
  ConsumerState<AdminChatTab> createState() => _AdminChatTabState();
}

class _AdminChatTabState extends ConsumerState<AdminChatTab> with TickerProviderStateMixin {
  late TabController _tabCtrl;
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    _tabCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // Background blobs for premium feel
          if (isDark) ...[
            _buildAnimatedBlob(top: -50, right: -50, size: 200, color: AppTheme.primaryColor.withValues(alpha: 0.1), duration: 4.seconds),
            _buildAnimatedBlob(bottom: 100, left: -50, size: 250, color: Colors.blue.withValues(alpha: 0.05), duration: 6.seconds),
          ],
          
          Column(
            children: [
              _buildHeader(isDark),
              _buildSearchAndFilter(isDark),
              _buildTabs(isDark),
              Expanded(child: _buildBody(isDark)),
            ],
          ),
        ],
      ),
      floatingActionButton: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 10))
          ],
        ),
        child: FloatingActionButton.extended(
          onPressed: _showStartChatDialog,
          backgroundColor: AppTheme.primaryColor,
          elevation: 0,
          icon: const Icon(Icons.add_comment_rounded, color: Colors.white),
          label: const Text('بدء محادثة جديدة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
        ),
      ).animate().scale(delay: 400.ms).fadeIn(),
    );
  }

  Widget _buildHeader(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'مركز التواصل الإداري 🛡️', 
                style: TextStyle(
                  fontSize: 24, 
                  fontWeight: FontWeight.w900,
                  color: isDark ? Colors.white : AppTheme.surfaceDark,
                  letterSpacing: -0.5
                )
              ),
              Text(
                'إدارة المحادثات المباشرة والمجموعات',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.white38 : Colors.black38,
                  fontWeight: FontWeight.bold
                )
              ),
            ],
          ),
          const Spacer(),
          _headerActionBtn(Icons.refresh_rounded, () => ref.invalidate(adminChatsProvider), isDark),
        ],
      ),
    );
  }

  Widget _headerActionBtn(IconData icon, VoidCallback onTap, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
        shape: BoxShape.circle,
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05)),
      ),
      child: IconButton(
        onPressed: onTap,
        icon: Icon(icon, color: isDark ? Colors.white70 : Colors.black54, size: 20),
      ),
    );
  }

  Widget _buildSearchAndFilter(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppTheme.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.02), blurRadius: 20, offset: const Offset(0, 10))
          ],
        ),
        child: TextField(
          controller: _searchCtrl,
          onChanged: (v) => setState(() => _searchQuery = v.toLowerCase()),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          decoration: InputDecoration(
            hintText: 'بحث في المحادثات أو المجموعات...',
            hintStyle: TextStyle(color: isDark ? Colors.white24 : Colors.black26, fontSize: 13),
            prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.primaryColor),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 18),
          ),
        ),
      ),
    );
  }

  Widget _buildTabs(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Container(
        height: 50,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(18),
        ),
        child: TabBar(
          controller: _tabCtrl,
          indicator: BoxDecoration(
            gradient: const LinearGradient(colors: [AppTheme.primaryColor, Color(0xFFF59E0B)]),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 4))],
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          labelColor: Colors.white,
          unselectedLabelColor: isDark ? Colors.white30 : Colors.black38,
          labelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11),
          tabs: const [
            Tab(text: 'الكل'), 
            Tab(text: 'المجموعات'), 
            Tab(text: 'الخاص'),
            Tab(text: 'طلبات الإنشاء 🔔'),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(bool isDark) {
    final chatsAsync = ref.watch(adminChatsProvider);
    return chatsAsync.when(
      loading: () => Center(child: CircularProgressIndicator(color: AppTheme.primaryColor.withValues(alpha: 0.5))),
      error: (e, s) => Center(child: Text('خطأ في جلب البيانات: $e')),
      data: (chats) {
        var filtered = chats.where((c) {
          final matchesSearch = (c['name'] ?? '').toString().toLowerCase().contains(_searchQuery);
          if (_tabCtrl.index == 1) return matchesSearch && c['is_group'] == true && (c['is_approved'] ?? true);
          if (_tabCtrl.index == 2) return matchesSearch && c['is_group'] == false;
          if (_tabCtrl.index == 3) return matchesSearch && c['is_group'] == true && (c['is_approved'] == false);
          return matchesSearch && (c['is_approved'] ?? true);
        }).toList();

        if (filtered.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(30),
                  decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.05), shape: BoxShape.circle),
                  child: Icon(Icons.forum_outlined, size: 64, color: AppTheme.primaryColor.withValues(alpha: 0.2)),
                ).animate().scale(duration: 500.ms),
                const SizedBox(height: 24),
                Text(
                  'لا توجد محادثات نشطة حالياً', 
                  style: TextStyle(color: isDark ? Colors.white24 : Colors.black26, fontWeight: FontWeight.w900, fontSize: 16)
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(10, 5, 10, 100),
          physics: const BouncingScrollPhysics(),
          itemCount: filtered.length,
          itemBuilder: (context, index) {
            final chat = filtered[index];
            final isPending = chat['is_approved'] == false;
            
            return _ChatTile(
              chat: chat,
              isDark: isDark,
              index: index,
              onTap: () => _openChat(chat),
              trailing: isPending ? _buildApprovalActions(chat, context) : null,
            );
          },
        );
      },
    );
  }

  Widget _buildApprovalActions(Map<String, dynamic> chat, BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.check_circle_rounded, color: Colors.green),
          onPressed: () async {
            await CommunityService().approveCommunity(chat['id'].toString());
            ref.invalidate(adminChatsProvider);
            if (context.mounted) showSuccessSnackBar(context, 'تمت الموافقة على المجتمع ✅');
          },
        ),
        IconButton(
          icon: const Icon(Icons.cancel_rounded, color: Colors.red),
          onPressed: () async {
            await CommunityService().deleteCommunity(chat['id'].toString());
            ref.invalidate(adminChatsProvider);
            if (context.mounted) showInfoSnackBar(context, 'تم رفض وحذف طلب المجتمع');
          },
        ),
      ],
    );
  }

  Widget _buildAnimatedBlob({double? top, double? right, double? left, double? bottom, required double size, required Color color, required Duration duration}) {
    return Positioned(
      top: top, right: right, left: left, bottom: bottom, 
      child: Container(
        width: size, height: size, 
        decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: color, blurRadius: 100, spreadRadius: 50)])
      ).animate(onPlay: (c) => c.repeat(reverse: true)).move(begin: const Offset(-20, -20), end: const Offset(20, 20), duration: duration, curve: Curves.easeInOutSine)
    );
  }

  void _openChat(Map<String, dynamic> chat) {
    if (chat['is_group'] == true) {
      Navigator.push(context, AppTransitions.fadeScaleRoute(ChatRoomScreen(
        groupId: chat['id'].toString(),
        groupName: chat['name'] ?? 'مجتمع',
        isPrivate: chat['is_private'] ?? false,
        onlyAdminsCanChat: chat['only_admins_can_chat'] ?? false,
        createdBy: chat['created_by'] ?? '',
      ))).then((_) => ref.invalidate(adminChatsProvider));
    } else {
      Navigator.push(context, AppTransitions.fadeScaleRoute(PrivateChatScreen(
        chatId: chat['id'].toString(),
        partnerName: chat['name'] ?? 'مستخدم',
        partnerPhoto: chat['photo_url'],
        partnerId: chat['partner_id'].toString(),
      ))).then((_) => ref.invalidate(adminChatsProvider));
    }
  }

  void _showStartChatDialog() {
    final searchCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Padding(
          // ─── هذا يمنع الكيبورد من تغطية المحتوى ────────────────────
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark
                  ? AppTheme.backgroundDark
                  : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ─── Handle bar ────────────────────────────────────────────────────────
                const SizedBox(height: 12),
                Center(
                  child: Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      const Icon(Icons.person_add_rounded, color: AppTheme.primaryColor),
                      const SizedBox(width: 12),
                      const Text('بدء محادثة مع مستخدم 👤',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: searchCtrl,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'ابحث بالاسم أو رقم الهاتف...',
                      prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.primaryColor),
                      filled: true,
                      fillColor: Colors.black.withValues(alpha: 0.05),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide.none),
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                ),
                Flexible(
                  child: searchCtrl.text.length > 2
                      ? FutureBuilder<List<Map<String, dynamic>>>(
                          future: Supabase.instance.client
                              .from('profiles')
                              .select()
                              .or('name.ilike.%${searchCtrl.text}%,phone.ilike.%${searchCtrl.text}%')
                              .neq('id', Supabase.instance.client.auth.currentUser?.id ?? '')
                              .limit(10),
                          builder: (context, snapshot) {
                            if (!snapshot.hasData)
                              return const Center(
                                  child: Padding(
                                padding: EdgeInsets.all(20),
                                child: CircularProgressIndicator(),
                              ));
                            final users = snapshot.data!;
                            if (users.isEmpty)
                              return const Center(
                                  child: Padding(
                                padding: EdgeInsets.all(30),
                                child: Text('لم يتم العثور على نتائج',
                                    style: TextStyle(color: Colors.grey)),
                              ));
                            return ListView.builder(
                              shrinkWrap: true,
                              padding: const EdgeInsets.only(bottom: 16),
                              itemCount: users.length,
                              itemBuilder: (context, index) {
                                final u = users[index];
                                final roleIcon = u['role'] == 'teacher'
                                    ? Icons.school_rounded
                                    : Icons.person_rounded;
                                return ListTile(
                                  leading: CircleAvatar(
                                    backgroundImage: u['photo_url'] != null
                                        ? CachedNetworkImageProvider(u['photo_url'])
                                        : null,
                                    child: u['photo_url'] == null
                                        ? Icon(roleIcon)
                                        : null,
                                  ),
                                  title: Text(u['name'] ?? 'مستخدم',
                                      style: const TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: Text(u['role'] == 'teacher' ? 'معلم' : 'طالب'),
                                  trailing: const Icon(Icons.message_rounded,
                                      color: AppTheme.primaryColor),
                                  onTap: () async {
                                    Navigator.pop(context);
                                    await CommunityChatTab.openPrivateChat(
                                        context,
                                        u['id'].toString(),
                                        u['name'] ?? 'مستخدم',
                                        u['photo_url']);
                                    ref.invalidate(adminChatsProvider);
                                  },
                                );
                              },
                            );
                          },
                        )
                      : const Center(
                          child: Padding(
                            padding: EdgeInsets.all(30),
                            child: Text('اكتب 3 أحرف على الأقل للبحث',
                                style: TextStyle(color: Colors.grey)),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  final Map<String, dynamic> chat;
  final bool isDark;
  final int index;
  final VoidCallback onTap;
  final Widget? trailing;

  const _ChatTile({required this.chat, required this.isDark, required this.index, required this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    final isGroup = chat['is_group'] == true;
    final name = chat['name'] ?? (isGroup ? 'مجتمع' : 'مستخدم');
    final lastMsg = chat['last_message'] ?? (isGroup ? 'تفاعل مع المجتمع ✨' : 'ابدأ المحادثة الآن...');
    final time = chat['_sort'] != null && chat['_sort'] != '' ? DateTime.tryParse(chat['_sort'].toString()) : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.02) : Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          if (!isDark) BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))
        ],
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.all(12),
        leading: Stack(
          children: [
            Container(
              width: 50, height: 50,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isGroup 
                    ? [AppTheme.primaryColor, const Color(0xFFF59E0B)] 
                    : [const Color(0xFF3B82F6), const Color(0xFF06B6D4)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(isGroup ? Icons.groups_rounded : Icons.person_rounded, color: Colors.white, size: 24),
            ),
            // ✅ Notification Dot
            if (chat['unread_count'] != null && (chat['unread_count'] as int) > 0)
              Positioned(
                top: 0, right: 0,
                child: Container(
                  width: 14, height: 14,
                  decoration: BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                    border: Border.all(color: isDark ? AppTheme.backgroundDark : Colors.white, width: 2),
                  ),
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: -0.3))),
            if (time != null) 
              Text(
                intl.DateFormat('hh:mm a').format(time), 
                style: TextStyle(fontSize: 9, color: isDark ? Colors.white24 : Colors.black26, fontWeight: FontWeight.bold)
              ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            lastMsg, 
            maxLines: 1, 
            overflow: TextOverflow.ellipsis, 
            style: TextStyle(fontSize: 12, color: isDark ? Colors.white38 : Colors.black45, fontWeight: FontWeight.w500)
          ),
        ),
        trailing: trailing ?? Icon(Icons.arrow_back_ios_new_rounded, size: 12, color: isDark ? Colors.white10 : Colors.black12),
      ),
    ).animate().fadeIn(delay: (index * 50).ms).slideX(begin: 0.05);
  }
}
