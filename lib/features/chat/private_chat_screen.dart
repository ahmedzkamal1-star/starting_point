import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/app_utils.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/services/security_service.dart';
import 'package:flutter/services.dart';
import '../student/screens/public_profile_screen.dart';
import 'package:one_pixel/core/utils/route_transitions.dart';

class PrivateChatScreen extends ConsumerStatefulWidget {
  final String chatId;
  final String partnerId; // ✅ أضفنا معرف الشريك
  final String partnerName;
  final String? partnerPhoto;

  const PrivateChatScreen({
    super.key,
    required this.chatId,
    required this.partnerId,
    required this.partnerName,
    this.partnerPhoto,
  });

  @override
  ConsumerState<PrivateChatScreen> createState() => _PrivateChatScreenState();
}

class _PrivateChatScreenState extends ConsumerState<PrivateChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isSending = false;

  final List<Map<String, dynamic>> _messages = [];
  bool _isLoadingMessages = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _page = 0;
  static const int _pageSize = 30;
  String? _editingMessageId;
  RealtimeChannel? _chatChannel;
  List<String> _typingUsers = [];
  Timer? _typingTimer;
  Map<String, dynamic>? _replyingMessage;

  final SecurityService _securityService = SecurityService();

  // ✅ متغيرات الأمان
  String? _lastMessageText;
  DateTime? _lastMessageTime;
  int _messageCountThisMinute = 0;
  DateTime? _minuteStart;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadInitialMessages();
    _subscribeToMessages();
  }

  @override
  void dispose() {
    _typingTimer?.cancel(); // [SAFETY] منع تسريب الذاكرة
    _messageController.dispose();
    _scrollController.dispose();
    _chatChannel?.unsubscribe(); // [CLEANUP] إغلاق القناة بشكل صحيح
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      if (!_isLoadingMore && _hasMore) {
        _loadMoreMessages();
      }
    }
  }

  void _showWarning(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('⚠️ $message'),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<bool> _checkSafety(String text) async {
    final result = await _securityService.checkTextSafety(text);
    
    if (!result.isSafe) {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid != null) {
        await _recordViolation(result.violationType!, text);
      }
      
      _showWarning(result.message);
      
      if (result.isCritical) {
        _sendAlertToAdmin(text);
      }
      
      return false;
    }
    
    // 4. منع التكرار
    if (_lastMessageText == text && 
        _lastMessageTime != null && 
        DateTime.now().difference(_lastMessageTime!) < const Duration(seconds: 5)) {
      _showWarning('لا يمكن إرسال نفس الرسالة مرتين متتاليتين');
      return false;
    }
    
    // 5. Rate Limit
    final now = DateTime.now();
    final settings = await _securityService.getSecuritySettings();
    final maxMsgs = int.tryParse(settings['max_messages_per_minute'] ?? '10') ?? 10;

    if (_minuteStart == null || now.difference(_minuteStart!) > const Duration(minutes: 1)) {
      _messageCountThisMinute = 0;
      _minuteStart = now;
    }
    _messageCountThisMinute++;
    if (_messageCountThisMinute > maxMsgs) {
      _showWarning('لقد تجاوزت الحد المسموح ($maxMsgs رسائل في الدقيقة)');
      return false;
    }
    
    _lastMessageText = text;
    _lastMessageTime = DateTime.now();
    
    return true;
  }

  Future<bool> _isUserBanned() async {
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) return false;
      
      final result = await Supabase.instance.client
          .from('bans')
          .select('expires_at')
          .eq('user_id', uid)
          .eq('community_id', widget.chatId)
          .eq('is_active', true)
          .maybeSingle();
      
      if (result != null) {
        final expiresAt = DateTime.parse(result['expires_at']);
        if (expiresAt.isAfter(DateTime.now())) {
          final remaining = expiresAt.difference(DateTime.now());
          final hours = remaining.inHours;
          final minutes = remaining.inMinutes.remainder(60);
          _showWarning('🚫 أنت محظور لمدة ${hours > 0 ? "$hours ساعة " : ""}$minutes دقيقة');
          return true;
        } else {
          // انتهت مدة الحظر
          await Supabase.instance.client
              .from('bans')
              .update({'is_active': false})
              .eq('user_id', uid)
              .eq('community_id', widget.chatId);
          return false;
        }
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<void> _recordViolation(String type, String message) async {
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) return;
      
      await Supabase.instance.client.from('violations').insert({
        'user_id': uid,
        'community_id': widget.chatId,
        'violation_type': type,
        'message': message.substring(0, message.length > 200 ? 200 : message.length),
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      
      // جلب عدد المخالفات في آخر 24 ساعة
      final yesterday = DateTime.now().subtract(const Duration(hours: 24)).toUtc();
      final violationsCount = await Supabase.instance.client
          .from('violations')
          .select('id')
          .eq('user_id', uid)
          .eq('community_id', widget.chatId)
          .gte('created_at', yesterday.toIso8601String());
      
      final count = (violationsCount as List).length;
      
      // تحديد مدة الحظر حسب عدد المخالفات
      Duration banDuration;
      String reason;
      
      if (count >= 10) {
        banDuration = const Duration(days: 7);  // أسبوع
        reason = 'تجاوز 10 مخالفات';
      } else if (count >= 5) {
        banDuration = const Duration(days: 1);  // يوم
        reason = 'تجاوز 5 مخالفات';
      } else if (count >= 3) {
        banDuration = const Duration(hours: 1); // ساعة
        reason = 'تجاوز 3 مخالفات';
      } else {
        return; // ما يحتاج حظر
      }
      
      // تطبيق الحظر
      await Supabase.instance.client.from('bans').insert({
        'user_id': uid,
        'community_id': widget.chatId,
        'reason': reason,
        'banned_by': 'system',
        'banned_at': DateTime.now().toUtc().toIso8601String(),
        'expires_at': DateTime.now().toUtc().add(banDuration).toIso8601String(),
        'is_active': true,
      });
      
      _showWarning('🚫 تم حظرك $reason');
      
    } catch (e) {
      debugPrint('Error recording violation: $e');
    }
  }

  Future<void> _sendAlertToAdmin(String text) async {
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) return;
      final userData = await Supabase.instance.client.from('profiles').select('name').eq('id', uid).maybeSingle();
      await Supabase.instance.client.from('alert_messages').insert({
        'chat_id': widget.chatId,
        'user_id': uid,
        'user_name': userData?['name'] ?? 'مستخدم',
        'message': text,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      debugPrint('⚠️ تنبيه: تم إرسال تنبيه للأدمن');
    } catch (e) {
      debugPrint('فشل إرسال التنبيه: $e');
    }
  }

  Future<void> _loadInitialMessages() async {
    if (!mounted) return;
    setState(() => _isLoadingMessages = true);
    
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) return;

      // ✅ فحص أمني: هل المستخدم الحالي طرف في هذه المحادثة أو أدمن؟
      final chatData = await Supabase.instance.client
          .from('direct_chats')
          .select('user1_id, user2_id')
          .eq('id', widget.chatId)
          .maybeSingle();

      final isAdmin = await _securityService.isAdmin(); // سنقوم بإضافتها في security_service

      if (chatData != null) {
        final u1 = chatData['user1_id'];
        final u2 = chatData['user2_id'];
        
        if (uid != u1 && uid != u2 && !isAdmin) {
          if (mounted) {
            showErrorSnackBar(context, '🚫 غير مسموح لك بالدخول لهذه المحادثة');
            Navigator.pop(context);
          }
          return;
        }
      }

      final data = await Supabase.instance.client
          .from('direct_messages')
          .select()
          .eq('chat_id', widget.chatId)
          .order('created_at', ascending: false)
          .limit(_pageSize);
      
      if (mounted) {
        setState(() {
          _messages.clear();
          _messages.addAll(List<Map<String, dynamic>>.from(data));
          _isLoadingMessages = false;
          _hasMore = data.length == _pageSize;
          _page = 1;
        });
        _markAsRead();
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingMessages = false);
    }
  }

  Future<void> _markAsRead() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_read_${widget.chatId}', DateTime.now().toUtc().toIso8601String());
  }

  Future<void> _loadMoreMessages() async {
    if (_isLoadingMore || !_hasMore) return;
    setState(() => _isLoadingMore = true);
    
    try {
      final data = await Supabase.instance.client
          .from('direct_messages')
          .select()
          .eq('chat_id', widget.chatId)
          .order('created_at', ascending: false)
          .range(_page * _pageSize, (_page + 1) * _pageSize - 1);
      
      if (mounted) {
        setState(() {
          _messages.addAll(List<Map<String, dynamic>>.from(data));
          _isLoadingMore = false;
          _hasMore = data.length == _pageSize;
          _page++;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  void _subscribeToMessages() {
    _chatChannel = Supabase.instance.client
        .channel('direct_messages:${widget.chatId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'direct_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'chat_id',
            value: widget.chatId,
          ),
          callback: (payload) {
            if (!mounted) return;
            
            // [HARDENING] فصل معالجة الأحداث لضمان الاستقرار
            switch (payload.eventType) {
              case PostgresChangeEvent.insert:
                final newMessage = payload.newRecord;
                final exists = _messages.any((m) => m['id'] == newMessage['id']);
                if (!exists) {
                  setState(() => _messages.insert(0, Map<String, dynamic>.from(newMessage)));
                  _markAsRead();
                  _scrollToBottom();
                }
                break;
              case PostgresChangeEvent.update:
                final updated = payload.newRecord;
                final idx = _messages.indexWhere((m) => m['id'] == updated['id']);
                if (idx != -1) {
                  setState(() => _messages[idx] = Map<String, dynamic>.from(updated));
                }
                break;
              case PostgresChangeEvent.delete:
                final deletedId = payload.oldRecord['id'];
                setState(() => _messages.removeWhere((m) => m['id'] == deletedId));
                break;
              default:
                break;
            }
          },
        )
        .onPresenceSync((payload) {
          if (!mounted) return;
          final newState = _chatChannel!.presenceState();
          final typing = <String>[];
          
          for (final presenceState in newState) {
            for (final presence in presenceState.presences) {
              final payload = presence.payload;
              if (payload['is_typing'] == true && payload['user_name'] != null) {
                final name = payload['user_name'].toString();
                final myId = Supabase.instance.client.auth.currentUser?.id;
                if (payload['user_id'] != myId && !typing.contains(name)) {
                  typing.add(name);
                }
              }
            }
          }
          setState(() => _typingUsers = typing);
        })
        .subscribe();
    
    _setTypingStatus(false);
  }

  void _setTypingStatus(bool typing) {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    
    // [FIX] استخدام اسم المستخدم الفعلي بدلاً من قيمة ثابتة
    final userName = user.userMetadata?['name']?.toString() ?? 'مستخدم';
    
    _chatChannel?.track({
      'user_id': user.id, 
      'user_name': userName, 
      'is_typing': typing
    });
    
    if (typing) {
      _typingTimer?.cancel();
      _typingTimer = Timer(const Duration(seconds: 3), () => _setTypingStatus(false));
    }
  }

  void _sendMessage() async {
    // ✅ فحص الحظر أولاً
    if (await _isUserBanned()) return;

    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;

    String text = _messageController.text.trim();
    if (text.isEmpty) return;

    // ✅ فحص الأمان
    if (!(await _checkSafety(text))) {
      _messageController.clear();
      if (_editingMessageId != null) setState(() => _editingMessageId = null);
      return;
    }

    if (!mounted) return;
    final currentEditingId = _editingMessageId;
    _messageController.clear();
    setState(() => _editingMessageId = null);

    // 🚀 Optimistic UI Update: Show message immediately
    final tempId = 'temp_${DateTime.now().millisecondsSinceEpoch}';
    if (currentEditingId == null) {
      final tempMsg = {
        'id': tempId,
        'chat_id': widget.chatId,
        'sender_id': uid,
        'content': text,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      };
      setState(() => _messages.insert(0, tempMsg));
      _scrollToBottom();
    }

    try {
      if (currentEditingId != null) {
        final updated = await Supabase.instance.client.from('direct_messages').update({
          'content': text,
        }).eq('id', currentEditingId).select().single();
        
        if (mounted) {
          setState(() {
            final idx = _messages.indexWhere((m) => m['id'] == updated['id']);
            if (idx != -1) _messages[idx] = updated;
          });
        }
      } else {
        final inserted = await Supabase.instance.client.from('direct_messages').insert({
          'chat_id': widget.chatId,
          'sender_id': uid,
          'content': text,
          // 'reply_to_id': _replyingMessage?['id'],
        }).select().single();
        
        setState(() => _replyingMessage = null);

        if (mounted) {
          setState(() {
            // [OPTIMISTIC UI] تبديل الرسالة المؤقتة بالرسالة الفعلية من السيرفر
            final idx = _messages.indexWhere((m) => m['id'] == tempId);
            if (idx != -1) {
              _messages[idx] = inserted;
            } else {
              // التحقق من عدم التكرار إذا وصلت عبر الـ Realtime أولاً
              final exists = _messages.any((m) => m['id'] == inserted['id']);
              if (!exists) _messages.insert(0, inserted);
            }
          });
        }
      }

      await Supabase.instance.client.from('direct_chats').update({
        'last_message': currentEditingId != null ? 'تم تعديل رسالة' : text,
        'last_sender_id': uid,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', widget.chatId);

    } catch (e) {
      if (mounted) {
        setState(() => _messages.removeWhere((m) => m['id'] == tempId));
        showErrorSnackBar(context, 'فشل الإرسال: $e');
      }
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _confirmClearChat() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('مسح المحادثة 🗑️'),
        content: const Text('هل أنت متأكد من مسح جميع الرسائل؟ لا يمكن التراجع عن هذا الإجراء.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await Supabase.instance.client.from('direct_messages').delete().eq('chat_id', widget.chatId);
                await Supabase.instance.client.from('direct_chats').update({'last_message': 'تم مسح المحادثة'}).eq('id', widget.chatId);
                setState(() => _messages.clear());
              } catch (e) {
                debugPrint('Clear chat error: $e');
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: const Text('مسح الآن', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final uid = Supabase.instance.client.auth.currentUser?.id;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF0F4FF),
        appBar: AppBar(
          elevation: 0,
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: isDark ? Colors.white : Colors.black87, size: 18),
            onPressed: () => Navigator.pop(context),
          ),
          title: InkWell(
            onTap: () => Navigator.push(context, AppTransitions.fadeScaleRoute(PublicProfileScreen(userId: widget.partnerId))),
            child: Row(
              children: [
                Hero(
                  tag: 'chat_avatar_${widget.partnerId}',
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.3))),
                    child: CircleAvatar(
                      radius: 18,
                      backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                      backgroundImage: widget.partnerPhoto != null ? CachedNetworkImageProvider(widget.partnerPhoto!) : null,
                      child: widget.partnerPhoto == null ? const Icon(Icons.person, size: 20) : null,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.partnerName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
                      Text(_typingUsers.isNotEmpty ? 'يكتب الآن...' : 'نشط الآن ✅', style: TextStyle(fontSize: 10, color: _typingUsers.isNotEmpty ? AppTheme.primaryColor : Colors.green, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.videocam_outlined),
              onPressed: () => showInfoSnackBar(context, 'خدمة الاتصال المرئي ستتوفر قريباً! 🔜'),
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'profile') {
                  Navigator.push(context, AppTransitions.fadeScaleRoute(PublicProfileScreen(userId: widget.partnerId)));
                } else if (value == 'clear') {
                  _confirmClearChat();
                }
              },
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              icon: const Icon(Icons.more_vert_rounded),
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'profile',
                  child: Row(
                    children: [
                      Icon(Icons.person_outline_rounded, size: 20, color: AppTheme.primaryColor),
                      SizedBox(width: 12),
                      Text('الملف الشخصي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'clear',
                  child: Row(
                    children: [
                      Icon(Icons.delete_sweep_outlined, size: 20, color: Colors.redAccent),
                      SizedBox(width: 12),
                      Text('مسح الدردشة', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        body: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  child: _isLoadingMessages
                      ? const Center(child: CircularProgressIndicator())
                      : _messages.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.chat_bubble_outline_rounded, size: 64, color: Colors.grey.withValues(alpha: 0.2)),
                                  const SizedBox(height: 16),
                                  const Text('ابدأ المحادثة الآن ✨', style: TextStyle(color: Colors.grey)),
                                ],
                              ),
                            )
                          : ListView.builder(
                              reverse: true,
                              controller: _scrollController,
                              padding: const EdgeInsets.all(16),
                              itemCount: _messages.length + (_isLoadingMore ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index == _messages.length) {
                                  return const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(strokeWidth: 2)));
                                }
                                final msg = _messages[index];
                                final isMe = msg['sender_id'] == uid;
                                return GestureDetector(
                                  onLongPress: () => _showMessageActions(msg, isMe),
                                  onTap: () => _showMessageActions(msg, isMe),
                                  child: _buildMessageBubble(msg, isMe, isDark),
                                );
                              },
                            ),
                ),
                if (_typingUsers.isNotEmpty)
                   Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    child: Row(
                      children: [
                        const SizedBox(width: 10, height: 10, child: CircularProgressIndicator(strokeWidth: 2)),
                        const SizedBox(width: 8),
                        Text('${widget.partnerName} يكتب الآن...', style: const TextStyle(fontSize: 10, color: AppTheme.primaryColor, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ).animate().fadeIn(),
                if (_replyingMessage != null)
                  _buildReplyPreview(isDark),
                _buildInputArea(isDark),
              ],
            ),
            if (_scrollController.hasClients && _scrollController.offset > 300)
              Positioned(
                bottom: 100,
                right: 20,
                child: FloatingActionButton.small(
                  onPressed: _scrollToBottom,
                  backgroundColor: AppTheme.primaryColor,
                  child: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white),
                ).animate().scale().fadeIn(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> msg, bool isMe, bool isDark) {
    final isRead = msg['is_read'] == true;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          /* if (msg['reply_to_id'] != null)
            GestureDetector(
              onTap: () {
                // Auto scroll logic could be added here
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 4, left: 12, right: 12),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(10),
                  border: const Border(right: BorderSide(color: AppTheme.primaryColor, width: 3)),
                ),
                child: Text(msg['reply_to_text'] ?? '', style: const TextStyle(fontSize: 10, color: Colors.grey), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ), */
          Dismissible(
            key: Key('private_msg_${msg['id']}'),
            direction: isMe ? DismissDirection.endToStart : DismissDirection.startToEnd,
            onDismissed: (_) => setState(() => _replyingMessage = msg),
            background: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
              child: const Icon(Icons.reply_rounded, color: AppTheme.primaryColor, size: 20),
            ),
            child: Container(
              margin: const EdgeInsets.only(bottom: 2),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
              decoration: BoxDecoration(
                gradient: isMe 
                    ? LinearGradient(colors: [AppTheme.primaryColor, AppTheme.primaryColor.withBlue(180)], begin: Alignment.topLeft, end: Alignment.bottomRight)
                    : null,
                color: isMe ? null : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(22),
                  topRight: const Radius.circular(22),
                  bottomLeft: Radius.circular(isMe ? 22 : 4),
                  bottomRight: Radius.circular(isMe ? 4 : 22),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isMe ? 0.15 : 0.03), 
                    blurRadius: 10, 
                    offset: const Offset(0, 4)
                  )
                ],
                border: isMe ? null : Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    msg['content'] ?? '',
                    style: TextStyle(
                      color: isMe ? Colors.white : (isDark ? Colors.white : Colors.black87),
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                  ),
                  
                  // --- Reactions Display ---
                  if (msg['reactions'] != null && (msg['reactions'] as Map).isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(
                        spacing: 4,
                        children: (msg['reactions'] as Map).entries.map((e) {
                          final count = (e.value as List).length;
                          if (count == 0) return const SizedBox.shrink();
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isMe ? Colors.white10 : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(e.key.toString(), style: const TextStyle(fontSize: 10)),
                                if (count > 1) ...[
                                  const SizedBox(width: 2),
                                  Text('$count', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: isMe ? Colors.white70 : Colors.grey)),
                                ],
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(
              msg['created_at'] != null 
                  ? '${DateTime.parse(msg['created_at']).hour.toString().padLeft(2, '0')}:${DateTime.parse(msg['created_at']).minute.toString().padLeft(2, '0')}'
                  : '',
              style: TextStyle(fontSize: 9, color: isDark ? Colors.white24 : Colors.grey.shade400, fontWeight: FontWeight.bold),
            ),
          ),
          if (isMe)
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 4),
              child: Icon(
                msg['is_read'] == true ? Icons.done_all_rounded : Icons.done_rounded,
                size: 14,
                color: msg['is_read'] == true ? Colors.blue : Colors.grey.shade400,
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms).moveX(begin: isMe ? 20 : -20, curve: Curves.easeOutCubic);
  }

  Widget _buildInputArea(bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF0F4FF),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 20, offset: const Offset(0, -5))
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_editingMessageId != null)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          const Icon(Icons.edit_rounded, size: 14, color: AppTheme.primaryColor),
                          const SizedBox(width: 8),
                          const Expanded(child: Text('تعديل الرسالة المحددة...', style: TextStyle(fontSize: 11, color: AppTheme.primaryColor, fontWeight: FontWeight.w900))),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 16, color: Colors.grey),
                            onPressed: () => setState(() { _editingMessageId = null; _messageController.clear(); }),
                            constraints: const BoxConstraints(),
                            padding: EdgeInsets.zero,
                          ),
                        ],
                      ),
                    ).animate().fadeIn().slideY(begin: 0.2),
                  TextField(
                    controller: _messageController,
                    maxLines: 5,
                    minLines: 1,
                    onChanged: (val) => _setTypingStatus(val.isNotEmpty),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                    decoration: const InputDecoration(hintText: 'اكتب رسالتك الذكية...', border: InputBorder.none, hintStyle: TextStyle(color: Colors.grey, fontSize: 14)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: _sendMessage,
            child: Container(
              height: 54,
              width: 54,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [AppTheme.primaryColor, AppTheme.primaryColor.withBlue(180)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.3), blurRadius: 15, offset: const Offset(0, 6))
                ],
              ),
              child: Icon(_editingMessageId != null ? Icons.check_rounded : Icons.send_rounded, color: Colors.white, size: 24),
            ),
          ).animate().scale(delay: 100.ms),
        ],
      ),
    );
  }

  Widget _buildReplyPreview(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        border: Border(top: BorderSide(color: isDark ? Colors.white10 : Colors.black12)),
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.primaryColor.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
          border: const Border(right: BorderSide(color: AppTheme.primaryColor, width: 4)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_replyingMessage?['sender_name'] ?? 'الشريك', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.primaryColor)),
                  const SizedBox(height: 2),
                  Text(_replyingMessage?['content'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54)),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 18),
              onPressed: () => setState(() => _replyingMessage = null),
            ),
          ],
        ),
      ),
    ).animate().fadeIn().slideY(begin: 0.5);
  }

  void _showMessageActions(Map<String, dynamic> msg, bool isMe) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.symmetric(vertical: 24),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.reply_rounded, color: AppTheme.primaryColor),
              title: const Text('رد على الرسالة', style: TextStyle(fontWeight: FontWeight.bold)),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _replyingMessage = msg);
              },
            ),
            const Divider(height: 1),
            // Reactions Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: ['❤️', '👍', '😂', '🔥', '😮', '😢'].map((emoji) {
                  return InkWell(
                    onTap: () {
                      Navigator.pop(ctx);
                      _reactToMessage(msg['id'].toString(), emoji);
                    },
                    borderRadius: BorderRadius.circular(15),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Text(emoji, style: const TextStyle(fontSize: 24)),
                    ),
                  );
                }).toList(),
              ),
            ),
            const Divider(height: 30, indent: 30, endIndent: 30),
            if (isMe)
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('تعديل الرسالة'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _editingMessageId = msg['id'].toString();
                    _messageController.text = msg['content'] ?? '';
                  });
                },
              ),
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('نسخ النص'),
              onTap: () {
                Clipboard.setData(ClipboardData(text: msg['content'] ?? ''));
                Navigator.pop(ctx);
                showSuccessSnackBar(context, 'تم نسخ الرسالة ✅');
              },
            ),
            if (isMe)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                title: const Text('حذف الرسالة', style: TextStyle(color: Colors.redAccent)),
                onTap: () async {
                  Navigator.pop(ctx);
                  await Supabase.instance.client.from('direct_messages').delete().eq('id', msg['id']);
                },
              ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Future<void> _reactToMessage(String messageId, String emoji) async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;

    try {
      // 1. Fetch current reactions
      final msgRes = await Supabase.instance.client
          .from('direct_messages')
          .select('reactions')
          .eq('id', messageId)
          .single();
      
      Map<String, dynamic> reactions = Map<String, dynamic>.from(msgRes['reactions'] ?? {});
      
      // 2. Toggle reaction
      List<String> users = List<String>.from(reactions[emoji] ?? []);
      if (users.contains(uid)) {
        users.remove(uid);
      } else {
        // Remove user from other emojis if you want one reaction per user
        reactions.forEach((key, val) {
          if (val is List) (val as List).remove(uid);
        });
        users.add(uid);
      }
      
      if (users.isEmpty) {
        reactions.remove(emoji);
      } else {
        reactions[emoji] = users;
      }

      // 3. Update DB
      await Supabase.instance.client
          .from('direct_messages')
          .update({'reactions': reactions})
          .eq('id', messageId);
      
      // Realtime will handle the UI update
    } catch (e) {
      debugPrint('Reaction error: $e');
      if (e.toString().contains('column "reactions" of relation "direct_messages" does not exist')) {
        showErrorSnackBar(context, 'يجب إضافة عمود reactions لقاعدة البيانات أولاً 🛑');
      }
    }
  }
}
