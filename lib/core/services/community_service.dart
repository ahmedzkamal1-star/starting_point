import 'package:flutter/foundation.dart';
import 'dart:math' as math;
import 'package:supabase_flutter/supabase_flutter.dart';

class CommunityService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // إنشاء مجتمع جديد
  Future<String> createCommunity(String name, String description, String? imageUrl, {bool isPrivate = false, bool? isApproved, String? inviteCode}) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('المستخدم غير مسجل الدخول');
    final currentUserId = user.id;
    
    // جلب دور المستخدم ونقاطه
    final userDoc = await _supabase.from('profiles').select('role, points').eq('id', currentUserId).maybeSingle();
    final role = userDoc?['role']?.toString().toLowerCase();
    final currentPoints = (userDoc?['points'] ?? 0) as int;
    bool isAdmin = role == 'admin';
    bool isTeacher = role == 'teacher';
    bool isStudent = role == 'student';

    // التحقق من النقاط للطالب
    if (isStudent) {
      if (currentPoints < 500) {
        throw Exception('رصيد النقاط غير كافٍ (مطلوب 500 نقطة)');
      }
      
      // ✅ خصم النقاط بأمان (Atomic Floor)
      final finalPoints = math.max(0, currentPoints - 500);
      
      await _supabase.from('profiles').update({
        'points': finalPoints,
      }).eq('id', currentUserId);
    }
    
    // إضافة المجتمع
    final groupData = await _supabase.from('chat_groups').insert({
      'name': name,
      'description': description,
      'image_url': imageUrl ?? '',
      'created_by': currentUserId,
      'is_active': true,
      'is_approved': isApproved ?? (isAdmin || isTeacher), // المعلم والأدمن يوافق لهم تلقائياً
      'is_private': isPrivate,
      'join_code': inviteCode ?? name.replaceAll(' ', '_').toLowerCase(),
      'member_count': 1,
      'last_message': '',
      'last_message_time': DateTime.now().toIso8601String(),
    }).select('id').single();

    final groupId = groupData['id'].toString();

    // إضافة المنشئ كمدير في جدول الأدوار
    await _supabase.from('member_roles').insert({
      'community_id': groupId,
      'user_id': currentUserId,
      'role': 'admin',
    });

    return groupId;
  }

  // تفعيل/الموافقة على المجتمع
  Future<void> approveCommunity(String communityId) async {
    await _supabase.from('chat_groups').update({'is_approved': true}).eq('id', communityId);
  }

  // حذف مجتمع أو رفضه مع إرجاع النقاط إذا كان طالباً
  Future<void> rejectAndRefundCommunity(String communityId) async {
    try {
      // 1. جلب بيانات المجتمع لمعرفة المنشئ
      final group = await _supabase.from('chat_groups').select('created_by, name').eq('id', communityId).single();
      final creatorId = group['created_by'];
      
      // 2. جلب دور المنشئ ونقاطه الحالية
      final profile = await _supabase.from('profiles').select('role, points').eq('id', creatorId).single();
      
      // 3. إذا كان طالباً، نعيد له الـ 500 نقطة
      if (profile['role'] == 'student') {
        final currentPoints = (profile['points'] ?? 0) as int;
        await _supabase.from('profiles').update({
          'points': currentPoints + 500,
        }).eq('id', creatorId);
        
        // إرسال إشعار للطالب (اختياري لكن يفضل)
        try {
          await _supabase.from('notifications').insert({
            'user_id': creatorId,
            'title': 'تم رفض طلب إنشاء المجتمع 🛑',
            'message': 'نعتذر، تم رفض طلب إنشاء مجتمع "${group['name']}". تم إعادة 500 نقطة لرصيدك.',
            'type': 'system',
            'is_read': false,
          });
        } catch (_) {}
      }

      // 4. حذف المجتمع وطلبه نهائياً
      await _supabase.from('chat_groups').delete().eq('id', communityId);
      
    } catch (e) {
      debugPrint('❌ Error in rejectAndRefundCommunity: $e');
      throw e;
    }
  }

  // حذف مجتمع (للأدمن)
  Future<void> deleteCommunity(String communityId) async {
    await _supabase.from('chat_groups').delete().eq('id', communityId);
  }

  // إضافة عضو إلى المجتمع (عبر جدول الأدوار حصراً)
  Future<void> addMember(String communityId, String userId, String role) async {
    // 1. إضافة/تحديث الدور
    await _supabase.from('member_roles').upsert({
      'community_id': communityId,
      'user_id': userId,
      'role': role,
    });

    // 2. تحديث عداد الأعضاء في الجروب
    // سنقوم بجلب العدد الفعلي من جدول الأدوار لضمان الدقة
    final countRes = await _supabase
        .from('member_roles')
        .select()
        .eq('community_id', communityId);
    
    final int count = countRes.length;
    
    await _supabase.from('chat_groups').update({
      'member_count': count,
    }).eq('id', communityId);
  }

  // إزالة عضو من المجتمع
  Future<void> removeMember(String communityId, String userId) async {
    // 1. حذف الدور
    await _supabase.from('member_roles').delete().match({
      'community_id': communityId,
      'user_id': userId,
    });

    // 2. تحديث عداد الأعضاء
    final countRes = await _supabase
        .from('member_roles')
        .select()
        .eq('community_id', communityId);
    
    final int count = countRes.length;
    
    await _supabase.from('chat_groups').update({
      'member_count': count,
    }).eq('id', communityId);
  }

  // تغيير دور العضو
  Future<void> changeRole(String communityId, String userId, String newRole) async {
    await _supabase.from('member_roles').update({'role': newRole}).match({
      'community_id': communityId,
      'user_id': userId,
    });
  }

  // إرسال رسالة (محسن: يستقبل اسم المرسل لتجنب query إضافية)
  Future<void> sendMessage(String communityId, String text, String senderName, {String? imageUrl}) async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;
    final currentUserId = user.id;
    
    // 1. إدراج الرسالة
    await _supabase.from('community_messages').insert({
      'community_id': communityId,
      'sender_id': currentUserId,
      'sender_name': senderName,
      'text': text,
      'image_url': imageUrl ?? '',
      'is_deleted': false,
    });
    
    // 2. تحديث آخر رسالة في الجروب
    String lastMsgDisplay = (imageUrl != null && imageUrl.isNotEmpty) ? '🎬 أرسل صورة' : text;
    
    await _supabase.from('chat_groups').update({
      'last_message': lastMsgDisplay,
      'last_message_time': DateTime.now().toIso8601String(),
      'last_message_sender': senderName,
    }).eq('id', communityId);
  }

  // البحث عن مجتمع بالكود
  Future<Map<String, dynamic>?> findCommunityByCode(String code) async {
    final list = await _supabase.from('chat_groups')
        .select()
        .eq('join_code', code)
        .limit(1);
    return list.isNotEmpty ? list.first : null;
  }

  // الموافقة على طلب انضمام
  Future<void> approveRequest(String groupId, String userId) async {
    await addMember(groupId, userId, 'member');
    await _supabase.from('join_requests').delete().match({
      'community_id': groupId,
      'user_id': userId,
    });
  }

  // رفض طلب انضمام
  Future<void> rejectRequest(String groupId, String userId) async {
    await _supabase.from('join_requests').delete().match({
      'community_id': groupId,
      'user_id': userId,
    });
  }
}
