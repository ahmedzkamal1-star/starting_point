import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import '../student/screens/public_profile_screen.dart';
import '../../core/utils/route_transitions.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

class CommunityMembersScreen extends StatefulWidget {
  final String communityId;
  final String communityName;
  final String createdBy;

  const CommunityMembersScreen({
    super.key,
    required this.communityId,
    required this.communityName,
    required this.createdBy,
  });

  @override
  State<CommunityMembersScreen> createState() => _CommunityMembersScreenState();
}

class _CommunityMembersScreenState extends State<CommunityMembersScreen> with TickerProviderStateMixin {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _members = [];
  bool _isLoading = true;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() => setState(() {}));
    _fetchMembers();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchMembers() async {
    try {
      setState(() => _isLoading = true);
      // 1. Fetch roles and status from member_roles table
      final dynamic rolesResRaw = await _supabase
          .from('member_roles')
          .select('user_id, role, status')
          .eq('community_id', widget.communityId);
      
      final List rolesRes = (rolesResRaw as List?) ?? [];

      if (rolesRes.isEmpty) {
        if (mounted) setState(() { _members = []; _isLoading = false; });
        return;
      }

      final List<String> userIds = rolesRes.map((r) => r['user_id'].toString()).toList();
      
      // 2. Fetch profiles for these IDs
      final dynamic profilesRaw = await _supabase
          .from('profiles')
          .select()
          .inFilter('id', userIds);
      
      final List profiles = (profilesRaw as List?) ?? [];

      if (!mounted) return;
      
      setState(() {
        _members = List<Map<String, dynamic>>.from(profiles);
        
        // [PERFORMANCE] Convert roles to Map for O(1) lookup
        final roleMap = {
          for (final dynamic r in rolesRes) 
            (r as Map<String, dynamic>)['user_id'].toString(): r
        };
        
        // Map roles and status to profiles
        for (var m in _members) {
          final roleData = roleMap[m['id'].toString()];
          
          m['community_role'] = roleData?['role'] ?? 'member';
          m['community_status'] = roleData?['status'] ?? 'approved';
          
          final String role = m['community_role'].toString();
          m['is_community_admin'] = role == 'admin' || role == 'moderator';
        }
        
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error fetching members: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentUid = _supabase.auth.currentUser?.id;
    
    // [SAFETY] Safe role lookup for current user
    final currentUserDataList = _members.where((m) => m['id'].toString() == currentUid).toList();
    final String currentUserRole = currentUserDataList.isNotEmpty 
        ? currentUserDataList.first['community_role'].toString() 
        : 'member';
    
    final isModOrAdmin = currentUserRole == 'admin' || currentUserRole == 'moderator' || currentUid == widget.createdBy;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: Text(widget.communityName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          elevation: 0,
          backgroundColor: isDark ? AppTheme.surfaceDark : Colors.white,
          foregroundColor: isDark ? Colors.white : Colors.black,
          bottom: isModOrAdmin ? TabBar(
            controller: _tabController,
            indicatorColor: AppTheme.primaryColor,
            labelColor: AppTheme.primaryColor,
            unselectedLabelColor: Colors.grey,
            tabs: const [
              Tab(text: 'الأعضاء'),
              Tab(text: 'الطلبات'),
              Tab(text: 'المحظورين'),
            ],
          ) : null,
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabController,
                physics: isModOrAdmin ? null : const NeverScrollableScrollPhysics(),
                children: [
                  _buildMemberListView('approved', isDark),
                  _buildMemberListView('pending', isDark),
                  _buildMemberListView('banned', isDark),
                ],
              ),
      ),
    );
  }

  Widget _buildMemberListView(String status, bool isDark) {
    final filtered = _members.where((m) => m['community_status'] == status).toList();
    if (filtered.isEmpty) {
      return Center(child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.people_outline, size: 48, color: Colors.grey.withValues(alpha: 0.5)),
          const SizedBox(height: 16),
          Text(status == 'approved' ? 'لا يوجد أعضاء' : (status == 'pending' ? 'لا توجد طلبات معلقة' : 'لا يوجد أعضاء محظورين'), 
               style: const TextStyle(color: Colors.grey)),
        ],
      ));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final member = filtered[index];
        final isOwner = member['id'] == widget.createdBy;
        final isModerator = member['community_role'] == 'moderator';

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: isDark ? AppTheme.surfaceDark : Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: ListTile(
            onTap: () => Navigator.push(context, AppTransitions.fadeScaleRoute(PublicProfileScreen(userId: member['id']))),
            leading: Stack(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                  backgroundImage: member['photo_url'] != null ? CachedNetworkImageProvider(member['photo_url']) : null,
                  child: member['photo_url'] == null ? const Icon(Icons.person, color: AppTheme.primaryColor) : null,
                ),
                if (isOwner || isModerator)
                  Positioned(bottom: 0, right: 0, child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(color: isOwner ? Colors.amber : Colors.blue, shape: BoxShape.circle),
                    child: Icon(isOwner ? Icons.star : Icons.shield, size: 10, color: Colors.white),
                  )),
              ],
            ),
            title: Text(member['name'] ?? 'مستخدم', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
              isOwner ? 'مؤسس المجتمع 👑' : (isModerator ? 'مشرف مساعد 🛡️' : (status == 'pending' ? 'ينتظر القبول...' : 'طالب 🎓')),
              style: TextStyle(
                color: isOwner ? Colors.amber.shade700 : (isModerator ? Colors.blue : Colors.grey),
                fontSize: 12,
                fontWeight: isOwner || isModerator ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            trailing: _buildTrailing(member, isDark),
          ),
        ).animate().fadeIn(delay: (index * 50).ms).slideX(begin: 0.1);
      },
    );
  }

  Widget _buildTrailing(Map<String, dynamic> member, bool isDark) {
    final currentUid = _supabase.auth.currentUser?.id;
    final isMe = member['id'] == currentUid;
    final currentUserData = _members.firstWhere((m) => m['id'] == currentUid, orElse: () => {});
    final currentUserRole = currentUserData['community_role'] ?? 'member';
    final isCurrentAdmin = currentUserRole == 'admin' || currentUserRole == 'moderator' || currentUid == widget.createdBy;

    if (member['community_status'] == 'pending') {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(icon: const Icon(Icons.check_circle_rounded, color: Colors.green), onPressed: () => _updateMemberStatus(member['id'], 'approved')),
          IconButton(icon: const Icon(Icons.cancel_rounded, color: Colors.red), onPressed: () => _removeMember(member['id'])),
        ],
      );
    }

    if (isCurrentAdmin && !isMe && member['id'] != widget.createdBy) {
      return IconButton(
        icon: const Icon(Icons.more_vert_rounded, size: 20, color: Colors.grey),
        onPressed: () => _showMemberActions(member),
      );
    }

    return const Icon(Icons.arrow_back_ios_new_rounded, size: 14, color: Colors.grey);
  }

  void _showMemberActions(Map<String, dynamic> member) {
    final currentRole = member['community_role'];
    final currentStatus = member['community_status'];
    final isCurrentOwner = _supabase.auth.currentUser?.id == widget.createdBy;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(member['name'] ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            if (isCurrentOwner && currentStatus == 'approved')
              ListTile(
                leading: Icon(currentRole == 'moderator' ? Icons.shield_outlined : Icons.shield_rounded, color: Colors.blue),
                title: Text(currentRole == 'moderator' ? 'إلغاء كمشرف مساعد' : 'تعيين كمشرف مساعد'),
                onTap: () {
                  Navigator.pop(context);
                  _toggleRole(member['id'], currentRole == 'moderator' ? 'member' : 'moderator');
                },
              ),
            if (currentStatus == 'approved')
              ListTile(
                leading: const Icon(Icons.block_rounded, color: Colors.orange),
                title: const Text('حظر من المجتمع', style: TextStyle(color: Colors.orange)),
                onTap: () {
                  Navigator.pop(context);
                  _updateMemberStatus(member['id'], 'banned');
                },
              ),
            if (currentStatus == 'banned')
              ListTile(
                leading: const Icon(Icons.undo_rounded, color: Colors.green),
                title: const Text('فك الحظر', style: TextStyle(color: Colors.green)),
                onTap: () {
                  Navigator.pop(context);
                  _updateMemberStatus(member['id'], 'approved');
                },
              ),
            ListTile(
              leading: const Icon(Icons.person_remove_outlined, color: Colors.red),
              title: const Text('حذف نهائي', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(context);
                _confirmRemoveMember(member);
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleRole(String userId, String newRole) async {
    try {
      await _supabase.from('member_roles').update({'role': newRole}).match({'community_id': widget.communityId, 'user_id': userId});
      _fetchMembers();
      if (mounted) showSuccessSnackBar(context, 'تم تحديث الرتبة بنجاح ✅');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل التحديث: $e');
    }
  }

  Future<void> _updateMemberStatus(String userId, String status) async {
    try {
      await _supabase
          .from('member_roles')
          .update({'status': status})
          .match({'community_id': widget.communityId, 'user_id': userId}); 
          
      await _fetchMembers();
      if (mounted) showSuccessSnackBar(context, status == 'approved' ? 'تم القبول ✅' : (status == 'banned' ? 'تم الحظر 🚫' : 'تم التحديث'));
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل التحديث: $e');
    }
  }

  void _confirmRemoveMember(Map<String, dynamic> member) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: Text('هل أنت متأكد من حذف ${member['name']} من المجتمع؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(ctx);
              _removeMember(member['id']);
            },
            child: const Text('حذف', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _removeMember(String userId) async {
    try {
      await _supabase.from('member_roles').delete().match({
        'community_id': widget.communityId,
        'user_id': userId,
      });
      
      setState(() {
        _members.removeWhere((m) => m['id'] == userId);
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حذف العضو بنجاح'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ أثناء الحذف: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }
}
