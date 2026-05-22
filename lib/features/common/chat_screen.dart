import 'package:flutter/material.dart';
import 'dart:ui' as ui;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../auth/providers/auth_provider.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/services/security_service.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final String chatId;
  final String otherUserName;

  const ChatScreen({
    super.key, 
    this.chatId = 'technical_support', 
    this.otherUserName = 'الدعم الفني',
  });

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  bool _isSending = false;

  final SecurityService _securityService = SecurityService();

  // ✅ متغيرات الأمان
  String? _lastMessageText;
  DateTime? _lastMessageTime;
  int _messageCountThisMinute = 0;
  DateTime? _minuteStart;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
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
      
      _showWarning('🚫 تم تسجيل مخالفة وتطبيق حظر على الأقسام الأخرى: $reason');
      
    } catch (e) {
      debugPrint('Error recording violation: $e');
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending) return;

    // ✅ فحص الأمان
    if (!(await _checkSafety(text))) {
      _messageController.clear();
      return;
    }

    setState(() => _isSending = true);

    try {
      final user = ref.read(userModelProvider).valueOrNull;
      String senderId = user?.uid ?? 'unknown_user';
      String senderName = user?.name ?? 'مستخدم';

      final messageData = {
        'chat_id': widget.chatId,
        'text': text,
        'sender_id': senderId,
        'sender_name': senderName,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      };

      await Supabase.instance.client
          .from('private_messages')
          .insert(messageData)
          .timeout(const Duration(seconds: 10));

      _messageController.clear();
    } catch (e) {
      debugPrint('Send Private Message Error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('❌ فشل إرسال الرسالة: تحقق من الاتصال')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userModelProvider).valueOrNull;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: Text('محادثة: ${widget.otherUserName}')),
        body: Column(
          children: [
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: Supabase.instance.client
                    .from('private_messages')
                    .stream(primaryKey: ['id'])
                    .eq('chat_id', widget.chatId)
                    .order('timestamp', ascending: false),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return const Center(child: Text('❌ حدث خطأ في تحميل الرسائل'));
                  }
                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return const Center(child: Text('ابدأ المحادثة الآن... 👋'));
                  }

                  final messages = snapshot.data!;

                  return ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final msg = messages[index];
                      final currentUserId = user?.uid ?? '';
                      final bool isMe = msg['sender_id'] == currentUserId || msg['senderId'] == currentUserId;

                      return Align(
                        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                          decoration: BoxDecoration(
                            color: isMe ? AppTheme.primaryColor : Theme.of(context).cardColor,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(16),
                              topRight: const Radius.circular(16),
                              bottomLeft: Radius.circular(isMe ? 16 : 0),
                              bottomRight: Radius.circular(isMe ? 0 : 16),
                            ),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 2))
                            ],
                          ),
                          child: Text(
                            msg['text'] ?? '',
                            style: TextStyle(
                              color: isMe ? Colors.white : Theme.of(context).textTheme.bodyLarge?.color,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            _buildInputArea(),
          ],
        ),
      ),
    );
  }

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 8, offset: const Offset(0, -2))],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              decoration: InputDecoration(
                hintText: 'اكتب رسالتك هنا...',
                filled: true,
                fillColor: Theme.of(context).brightness == Brightness.dark ? Colors.white.withValues(alpha: 0.05) : Colors.grey[100],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            backgroundColor: AppTheme.primaryColor,
            child: IconButton(
              onPressed: _isSending ? null : _sendMessage,
              icon: _isSending 
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.send, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}
