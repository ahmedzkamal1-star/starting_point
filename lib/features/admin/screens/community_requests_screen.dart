import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/services/community_service.dart';
import 'package:one_pixel/core/theme/app_theme.dart';

class CommunityRequestsScreen extends StatelessWidget {
  final CommunityService _communityService = CommunityService();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
          appBar: AppBar(
            title: const Text('مركز إدارة الطلبات 🛡️', style: TextStyle(fontWeight: FontWeight.bold)),
            elevation: 0,
            backgroundColor: isDark ? AppTheme.surfaceDark : Colors.white,
            foregroundColor: isDark ? Colors.white : Colors.black,
            bottom: TabBar(
              indicatorColor: AppTheme.primaryColor,
              labelColor: AppTheme.primaryColor,
              unselectedLabelColor: Colors.grey,
              indicatorWeight: 3,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              tabs: const [
                Tab(text: 'طلبات الانضمام 👥', height: 50),
                Tab(text: 'مجتمعات جديدة 🏗️', height: 50),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              _buildJoinRequests(isDark),
              _buildCommunityApprovals(isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildJoinRequests(bool isDark) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client
          .from('join_requests')
          .stream(primaryKey: ['id']),
      builder: (ctx, snapshot) {
        if (snapshot.hasError) return Center(child: Text('خطأ: ${snapshot.error}'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        
        var requests = snapshot.data!;
        if (requests.isEmpty) {
          return _buildEmptyState('لا توجد طلبات انضمام حالياً', Icons.group_add_rounded);
        }
        
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: requests.length,
          itemBuilder: (ctx, i) {
            var req = requests[i];
            String reqId = req['id'].toString();
            String groupId = req['community_id']?.toString() ?? '';
            
            return _buildRequestCard(ctx, reqId, req, groupId: groupId, isJoinRequest: true, isDark: isDark)
                .animate().fadeIn(delay: (i * 100).ms).slideY(begin: 0.1, end: 0);
          },
        );
      },
    );
  }

  Widget _buildCommunityApprovals(bool isDark) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client
          .from('chat_groups')
          .stream(primaryKey: ['id']),
      builder: (ctx, snapshot) {
        if (snapshot.hasError) return Center(child: Text('خطأ: ${snapshot.error}'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        
        var communities = snapshot.data!.where((doc) {
          bool isApproved = doc['is_approved'] ?? false;
          bool isRejected = doc['is_rejected'] ?? false;
          return !isApproved && !isRejected;
        }).toList();
        
        if (communities.isEmpty) {
          return _buildEmptyState('لا توجد طلبات تأسيس مجتمعات', Icons.business_center_rounded);
        }
        
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: communities.length,
          itemBuilder: (ctx, i) {
            var comm = communities[i];
            String commId = comm['id'].toString();
            return _buildRequestCard(ctx, commId, comm, isJoinRequest: false, isDark: isDark)
                .animate().fadeIn(delay: (i * 100).ms).slideY(begin: 0.1, end: 0);
          },
        );
      },
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 80, color: Colors.grey.withValues(alpha: 0.2)),
          const SizedBox(height: 16),
          message == '' ? const SizedBox.shrink() : Text(message, style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildRequestCard(BuildContext context, String id, Map<String, dynamic> data, {String? groupId, required bool isJoinRequest, required bool isDark}) {
    final title = isJoinRequest ? (data['user_name'] ?? 'مستخدم') : (data['name'] ?? 'مجتمع جديد');
    final subtitlePrefix = isJoinRequest ? 'يريد الانضمام لـ: ' : 'طلب إنشاء: ';
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          )
        ],
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _buildAvatar(isJoinRequest, data, isDark),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      if (isJoinRequest && groupId != null && groupId.isNotEmpty)
                        FutureBuilder<Map<String, dynamic>?>(
                          future: Supabase.instance.client.from('chat_groups').select().eq('id', groupId).maybeSingle(),
                          builder: (context, groupSnap) {
                            var gName = groupSnap.data?['name'] ?? '...';
                            return Text('$subtitlePrefix $gName', style: TextStyle(color: Colors.grey[500], fontSize: 12));
                          },
                        )
                      else if (!isJoinRequest)
                        Text('الوصف: ${data['description'] ?? 'لا يوجد'}', 
                             maxLines: 1, overflow: TextOverflow.ellipsis,
                             style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                      const SizedBox(height: 4),
                      Text('التوقيت: ${data['requested_at'] != null ? DateTime.tryParse(data['requested_at'].toString())?.toLocal().toString().substring(0, 16) ?? 'الآن' : 'الآن'}', 
                           style: TextStyle(color: Colors.grey[400], fontSize: 10)),
                    ],
                  ),
                ),
                _buildTypeBadge(isJoinRequest),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: _buildActionButton(
                    context, 
                    'قبول', 
                    Colors.green, 
                    Icons.check_circle_rounded,
                    () async {
                      if (isJoinRequest) {
                        if (groupId == null || groupId.isEmpty) return;
                        await _communityService.approveRequest(groupId, data['user_id']?.toString() ?? '');
                      } else {
                        await _communityService.approveCommunity(id);
                      }
                      _showSuccess(context, 'تمت الموافقة بنجاح ✅');
                    }
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildActionButton(
                    context, 
                    'رفض', 
                    Colors.redAccent, 
                    Icons.cancel_rounded,
                    () async {
                      if (isJoinRequest) {
                        if (groupId == null || groupId.isEmpty) return;
                        await _communityService.rejectRequest(groupId, data['user_id']?.toString() ?? '');
                      } else {
                        await _communityService.deleteCommunity(id);
                      }
                      _showSuccess(context, 'تم الرفض ❌');
                    },
                    isOutlined: true,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar(bool isJoinRequest, Map<String, dynamic> data, bool isDark) {
    return Container(
      width: 52, height: 52,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: isJoinRequest 
            ? [Colors.blue.shade400, Colors.blue.shade700] 
            : [Colors.orange.shade400, Colors.orange.shade700],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: (!isJoinRequest && data['image_url'] != null && data['image_url'].toString().isNotEmpty)
          ? ClipRRect(borderRadius: BorderRadius.circular(26), child: Image.network(data['image_url'], fit: BoxFit.cover))
          : Icon(isJoinRequest ? Icons.person : Icons.groups_rounded, color: Colors.white, size: 28),
      ),
    );
  }

  Widget _buildTypeBadge(bool isJoinRequest) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: (isJoinRequest ? Colors.blue : Colors.orange).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        isJoinRequest ? 'طلب انضمام' : 'إنشاء مجتمع',
        style: TextStyle(
          color: isJoinRequest ? Colors.blue.shade700 : Colors.orange.shade700,
          fontWeight: FontWeight.bold, 
          fontSize: 10
        ),
      ),
    );
  }

  Widget _buildActionButton(BuildContext context, String label, Color color, IconData icon, VoidCallback onPressed, {bool isOutlined = false}) {
    if (isOutlined) {
      return OutlinedButton.icon(
        icon: Icon(icon, size: 18),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color.withValues(alpha: 0.5)),
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        ),
      );
    }
    return ElevatedButton.icon(
      icon: Icon(icon, size: 18),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
    );
  }

  void _showSuccess(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, textAlign: TextAlign.center),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        backgroundColor: Colors.black87,
      )
    );
  }
}
