import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' as intl;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart'; // For local caching
import 'package:audioplayers/audioplayers.dart'; // For playing and caching audio

import 'package:one_pixel/core/services/security_service.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/models/user_role.dart';
import 'package:one_pixel/core/utils/route_transitions.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/features/auth/providers/auth_provider.dart';
import 'package:one_pixel/features/auth/models/user_model.dart';
import 'package:one_pixel/core/services/cloudinary_service.dart';
import 'package:one_pixel/features/chat/community_members_screen.dart';
import 'package:one_pixel/features/chat/community_settings_screen.dart';
import 'package:one_pixel/features/student/widgets/profile_frame_widget.dart';
import 'package:one_pixel/features/student/screens/public_profile_screen.dart';
import 'package:one_pixel/features/chat/widgets/full_screen_image_viewer.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:ui';

import 'package:one_pixel/core/services/local_db_service.dart';

class ChatRoomScreen extends ConsumerStatefulWidget {
  final String groupId;
  final String groupName;
  final bool isPrivate;
  final bool onlyAdminsCanChat;
  final String createdBy;

  const ChatRoomScreen({
    super.key,
    required this.groupId,
    required this.groupName,
    required this.isPrivate,
    required this.onlyAdminsCanChat,
    required this.createdBy,
  });

  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> with TickerProviderStateMixin {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  
  List<Map<String, dynamic>> _messages = [];
  bool _isLoadingMessages = true;
  bool _isLoadingMore = false;
  String? _editingMessageId;
  bool _hasMore = true;
  // Cursor for pagination
  DateTime? _lastMessageTimestamp; 
  static const int _pageSize = 25;

  Map<String, dynamic>? _communitySettings;
  Map<String, dynamic>? _pinnedMessage;
  bool _isMember = false;
  bool _isPending = false;
  bool _isBanned = false;
  bool _checkingMembership = true;
  List<String> _typingUsers = [];
  Timer? _typingTimer;
  RealtimeChannel? _chatChannel;
  Map<String, dynamic>? _replyingMessage;

  final SecurityService _securityService = SecurityService();
  final AudioPlayer _audioPlayer = AudioPlayer(); // Audio player for voice notes
  final Map<String, String> _cachedAudioPaths = {}; // Cache for local audio file paths

  // ✅ متغيرات الأمان
  String? _lastMessageText;
  DateTime? _lastMessageTime;
  int _messageCountThisMinute = 0;
  DateTime? _minuteStart;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    // Load more messages when user scrolls near the top (end of the list in reverse order)
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent * 0.8) {
      if (!_isLoadingMore && _hasMore) _loadMoreMessages();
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
      final user = ref.read(userModelProvider).valueOrNull;
      if (user != null) {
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
      final user = ref.read(userModelProvider).valueOrNull;
      if (user == null) return false;
      
      final result = await Supabase.instance.client
          .from('bans')
          .select('expires_at')
          .eq('user_id', user.uid)
          .eq('community_id', widget.groupId)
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
              .eq('user_id', user.uid)
              .eq('community_id', widget.groupId);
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
      final user = ref.read(userModelProvider).valueOrNull;
      if (user == null) return;
      
      await Supabase.instance.client.from('violations').insert({
        'user_id': user.uid,
        'community_id': widget.groupId,
        'violation_type': type,
        'message': message.substring(0, message.length > 200 ? 200 : message.length),
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      
      // جلب عدد المخالفات في آخر 24 ساعة
      final yesterday = DateTime.now().subtract(const Duration(hours: 24)).toUtc();
      final violationsCount = await Supabase.instance.client
          .from('violations')
          .select('id')
          .eq('user_id', user.uid)
          .eq('community_id', widget.groupId)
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
        'user_id': user.uid,
        'community_id': widget.groupId,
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
      final user = ref.read(userModelProvider).valueOrNull;
      await Supabase.instance.client.from('alert_messages').insert({
        'community_id': widget.groupId,
        'user_id': user?.uid,
        'user_name': user?.name,
        'message': text,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      debugPrint('⚠️ تنبيه: تم إرسال تنبيه للأدمن');
    } catch (e) {
      debugPrint('فشل إرسال التنبيه: $e');
    }
  }

  Future<void> _loadInitialData() async {
    await _checkMembership();
    // ✅ الانضمام التلقائي للمجتمعات العامة لتسريع التجربة
    if (!_isMember && !widget.isPrivate) {
      _joinCommunity();
    }
    await _loadCommunitySettings();
    await _loadPinnedMessage();
    await _loadMessages();
    _markAsRead();
    _subscribeToChat();
  }

  Future<void> _joinCommunity() async {
    final user = ref.read(userModelProvider).valueOrNull;
    if (user == null) return;
    try {
      await Supabase.instance.client.from('member_roles').upsert({
        'community_id': widget.groupId,
        'user_id': user.uid,
        'role': 'member',
      });
      if (mounted) setState(() => _isMember = true);
    } catch (e) {
      debugPrint('Auto-join error: $e');
    }
  }

  Future<void> _markAsRead() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_read_${widget.groupId}', DateTime.now().toUtc().toIso8601String());
  }

  Future<void> _checkMembership() async {
    final user = ref.read(userModelProvider).valueOrNull;
    if (user == null) return;
    if (user.role == UserRole.admin || user.uid == widget.createdBy) {
      if (mounted) setState(() { _isMember = true; _checkingMembership = false; });
      return;
    }
    try {
      final res = await Supabase.instance.client.from('member_roles').select('role').eq('community_id', widget.groupId).eq('user_id', user.uid).maybeSingle();
      if (mounted) {
        setState(() { 
          // بما أن عمود status مفقود، نعتبر أي مستخدم موجود في الجدول هو عضو مقبول
          _isMember = res != null; 
          _isPending = false;
          _isBanned = false;
          _checkingMembership = false; 
        });
      }
    } catch (e) {
      if (mounted) setState(() => _checkingMembership = false);
    }
  }

  Future<void> _loadCommunitySettings() async {
    try {
      final data = await Supabase.instance.client.from('community_settings').select().eq('community_id', widget.groupId).maybeSingle();
      if (mounted) setState(() => _communitySettings = data ?? {});
    } catch (e) {
      debugPrint('Settings Error: $e');
    }
  }

  Future<void> _loadPinnedMessage() async {
    try {
      final data = await Supabase.instance.client.from('community_messages').select().eq('community_id', widget.groupId).eq('is_pinned', true).maybeSingle();
      if (mounted) setState(() => _pinnedMessage = data);
    } catch (e) {
      debugPrint('Pinned Error: $e');
    }
  }

  Future<void> _loadMessages() async {
    try {
      final data = await Supabase.instance.client
          .from('community_messages')
          .select()
          .eq('community_id', widget.groupId)
          .order('created_at', ascending: false)
          .limit(_pageSize);
      
      if (mounted) {
        setState(() {
          _messages = List<Map<String, dynamic>>.from(data);
          _isLoadingMessages = false;
          _hasMore = data.length == _pageSize;
          if (_messages.isNotEmpty) {
            _lastMessageTimestamp = DateTime.parse(_messages.last['created_at']);
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingMessages = false);
    }
  }

  Future<void> _loadMoreMessages() async {
    if (_isLoadingMore || !_hasMore || _lastMessageTimestamp == null) return;
    setState(() => _isLoadingMore = true);
    try {
      final data = await Supabase.instance.client
          .from('community_messages')
          .select()
          .eq('community_id', widget.groupId)
          .lt('created_at', _lastMessageTimestamp!.toIso8601String()) // Cursor-based pagination
          .order('created_at', ascending: false)
          .limit(_pageSize);
      
      if (mounted) {
        setState(() {
          _messages.addAll(List<Map<String, dynamic>>.from(data));
          _isLoadingMore = false;
          _hasMore = data.length == _pageSize;
          if (data.isNotEmpty) {
            _lastMessageTimestamp = DateTime.parse(data.last['created_at']);
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  void _subscribeToChat() {
    _chatChannel = Supabase.instance.client.channel('public:community_messages:${widget.groupId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'community_messages',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'community_id', value: widget.groupId),
          callback: (payload) {
            if (payload.eventType == PostgresChangeEvent.insert) {
              final newMessage = payload.newRecord;
              if (mounted && !_messages.any((m) => m['id'] == newMessage['id'])) {
                setState(() => _messages.insert(0, newMessage));
                _markAsRead();
                // Scroll to bottom for new messages
                _scrollController.animateTo(
                  0.0,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                );
              }
            } else if (payload.eventType == PostgresChangeEvent.update) {
              final updated = payload.newRecord;
              if (mounted) {
                final idx = _messages.indexWhere((m) => m['id'] == updated['id']);
                if (idx != -1) setState(() => _messages[idx] = updated);
              }
            } else if (payload.eventType == PostgresChangeEvent.delete) {
              final deletedId = payload.oldRecord['id'];
              if (mounted) setState(() => _messages.removeWhere((m) => m['id'] == deletedId));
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
                final myName = ref.read(userModelProvider).valueOrNull?.name;
                if (name != myName && !typing.contains(name)) {
                  typing.add(name);
                }
              }
            }
          }
          setState(() => _typingUsers = typing);
        })
        .subscribe();
  }

  void _setTypingStatus(bool typing) {
    final user = ref.read(userModelProvider).valueOrNull;
    if (user == null) return;
    _chatChannel?.track({'user_name': user.name, 'is_typing': typing});
    
    // Debounce typing status
    _typingTimer?.cancel();
    if (typing) {
      _typingTimer = Timer(const Duration(seconds: 3), () {
        _chatChannel?.track({'user_name': user.name, 'is_typing': false});
      });
    }
  }

  Future<void> _sendMessage({String? imageUrl, String? voiceNoteUrl}) async {
    if (!await _isUserBanned()) {
      // ✅ التأكد من الانضمام قبل الإرسال
      if (!_isMember) {
        await _joinCommunity();
      }
      
      final text = _messageController.text.trim();
      if (text.isEmpty && imageUrl == null && voiceNoteUrl == null) return;

      if (text.isNotEmpty && !await _checkSafety(text)) return; // Check safety for text messages

      final user = ref.read(userModelProvider).valueOrNull;
      if (user == null) return;

      final message = {
        'community_id': widget.groupId,
        'sender_id': user.uid,
        'sender_name': user.name,
        'sender_photo': user.photoUrl,
        'text': text.isEmpty ? null : text,
        'image_url': imageUrl,
        'voice_note_url': voiceNoteUrl,
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'reply_to_message_id': _replyingMessage?['id'],
        'reply_to_sender_name': _replyingMessage?['sender_name'],
        'reply_to_text': _replyingMessage?['text'],
      };

      try {
        await Supabase.instance.client.from('community_messages').insert(message);
        _messageController.clear();
        setState(() => _replyingMessage = null);
        _setTypingStatus(false); // Stop typing after sending message
      } catch (e) {
        debugPrint('Error sending message: $e');
        _showWarning('فشل إرسال الرسالة.');
      }
    }
  }

  Future<void> _editMessage(String messageId, String newText) async {
    if (!await _isUserBanned()) {
      if (newText.trim().isEmpty) return;
      if (!await _checkSafety(newText)) return; // Check safety for edited messages

      try {
        await Supabase.instance.client.from('community_messages').update({'text': newText, 'edited_at': DateTime.now().toUtc().toIso8601String()}).eq('id', messageId);
        _messageController.clear();
        setState(() => _editingMessageId = null);
      } catch (e) {
        debugPrint('Error editing message: $e');
        _showWarning('فشل تعديل الرسالة.');
      }
    }
  }

  Future<void> _deleteMessage(String messageId) async {
    try {
      await Supabase.instance.client.from('community_messages').delete().eq('id', messageId);
    } catch (e) {
      debugPrint('Error deleting message: $e');
      _showWarning('فشل حذف الرسالة.');
    }
  }

  Future<void> _uploadImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      try {
        final bytes = await image.readAsBytes();
        final imageUrl = await CloudinaryService().uploadFile(bytes, image.name);
        if (imageUrl != null) {
          _sendMessage(imageUrl: imageUrl);
        } else {
          _showWarning('فشل رفع الصورة.');
        }
      } catch (e) {
        debugPrint('Error uploading image: $e');
        _showWarning('فشل رفع الصورة.');
      }
    }
  }

  Future<void> _uploadFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles();
    if (result != null) {
      File file = File(result.files.single.path!);
      // Implement file upload logic, similar to image upload
      _showWarning('رفع الملفات غير مدعوم حالياً.');
    }
  }

  Future<void> _startVoiceNoteRecording() async {
    _showWarning('تسجيل الملاحظات الصوتية غير مدعوم حالياً.');
    // Implement voice note recording logic
  }

  Future<void> _addReaction(String messageId, String emoji) async {
    try {
      final user = ref.read(userModelProvider).valueOrNull;
      if (user == null) return;

      final message = _messages.firstWhere((m) => m['id'] == messageId);
      Map<String, dynamic> reactions = Map<String, dynamic>.from(message['reactions'] ?? {});

      List<String> users = List<String>.from(reactions[emoji] ?? []);
      if (users.contains(user.uid)) users.remove(user.uid); else users.add(user.uid);
      if (users.isEmpty) reactions.remove(emoji); else reactions[emoji] = users;
      await Supabase.instance.client.from('community_messages').update({'reactions': reactions}).eq('id', messageId);
    } catch (e) {
      debugPrint('Reaction Error: $e');
    }
  }

  // Caching and playing voice notes
  Future<void> _playVoiceNote(String url) async {
    try {
      String? localPath = _cachedAudioPaths[url];
      if (localPath == null || !File(localPath).existsSync()) {
        // Download and cache the audio file
        final directory = await getTemporaryDirectory();
        final filePath = '${directory.path}/${url.split('/').last}';
        final response = await Supabase.instance.client.storage.from('chat_audio').download(url.split('/').last);
        final file = File(filePath);
        await file.writeAsBytes(response);
        localPath = filePath;
        _cachedAudioPaths[url] = localPath;
      }
      await _audioPlayer.play(DeviceFileSource(localPath!));
    } catch (e) {
      debugPrint('Error playing or caching voice note: $e');
      _showWarning('فشل تشغيل الملاحظة الصوتية.');
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _typingTimer?.cancel();
    _chatChannel?.unsubscribe();
    _audioPlayer.dispose(); // Dispose audio player
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = ref.watch(userModelProvider).valueOrNull;
    final isAdminStatus = (user?.role == UserRole.admin) || (user?.uid == widget.createdBy);
    final isAdminsOnly = _communitySettings?['who_can_send'] == 'admins_only' || widget.onlyAdminsCanChat;
    final bool canChat = !isAdminsOnly || isAdminStatus;

    return Scaffold(
      backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF1F5F9),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: isDark ? AppTheme.surfaceDark : Colors.white,
        title: InkWell(
          onTap: () => Navigator.push(context, AppTransitions.fadeScaleRoute(CommunityMembersScreen(communityId: widget.groupId, communityName: widget.groupName, createdBy: widget.createdBy))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.groupName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              Text(_isMember ? 'عضو في المجتمع ✅' : 'زائر لم يشترك بعد', style: TextStyle(fontSize: 10, color: Colors.grey.withOpacity(0.8))),
            ],
          ),
        ),
        actions: [
          if (_isMember)
            IconButton(
              icon: const Icon(Icons.people_alt_rounded),
              tooltip: 'الأعضاء والطلبات',
              onPressed: () => Navigator.push(context, AppTransitions.fadeScaleRoute(CommunityMembersScreen(communityId: widget.groupId, communityName: widget.groupName, createdBy: widget.createdBy))),
            ),
          if (isAdminStatus)
            IconButton(
              icon: const Icon(Icons.settings_rounded),
              onPressed: () => Navigator.push(context, AppTransitions.fadeScaleRoute(CommunitySettingsScreen(communityId: widget.groupId, communityName: widget.groupName, isAdmin: isAdminStatus))).then((_) => _loadCommunitySettings()),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          if (_pinnedMessage != null) _buildPinnedBar(isDark),
          Expanded(
            child: _isLoadingMessages
                ? const Center(child: CircularProgressIndicator())
                : _buildMessageList(user),
          ),
          if (_typingUsers.isNotEmpty)
            _buildTypingIndicator(isDark),
          if (_replyingMessage != null)
            _buildReplyPreview(isDark),
          if (_isBanned) _buildBannedNotice(isDark)
          // ✅ إظهار الواجهة مباشرة إذا كان المجتمع عاماً أو المستخدم عضواً
          else if (_isMember || !widget.isPrivate) (canChat ? _buildInputArea(isDark) : _buildRestrictedNotice(isDark))
          else if (_isPending) _buildPendingNotice(isDark)
          else _buildJoinFooter(isDark),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        children: [
          const SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(strokeWidth: 1.5, valueColor: AlwaysStoppedAnimation(AppTheme.primaryColor)),
          ),
          const SizedBox(width: 8),
          Text(
            '${_typingUsers.join(", ")} ${ _typingUsers.length > 1 ? "يكتبون الآن..." : "يكتب الآن..." }',
            style: TextStyle(fontSize: 10, color: AppTheme.primaryColor.withOpacity(0.8), fontWeight: FontWeight.bold),
          ),
        ],
      ).animate().fadeIn().slideX(begin: 0.1),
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
          color: AppTheme.primaryColor.withOpacity(0.05),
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
                  Text(_replyingMessage?['sender_name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.primaryColor)),
                  const SizedBox(height: 2),
                  Text(_replyingMessage?['text'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54)),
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

  Widget _buildPendingNotice(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: isDark ? AppTheme.surfaceDark : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.hourglass_empty_rounded, color: Colors.orange),
          SizedBox(width: 12),
          Text('طلب الانضمام قيد المراجعة... ✨', style: TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildBannedNotice(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: isDark ? AppTheme.surfaceDark : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.block_rounded, color: Colors.red),
          SizedBox(width: 12),
          Text('🚫 تم حظرك من هذا المجتمع', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildPinnedBar(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: AppTheme.primaryColor.withOpacity(0.1),
      child: Row(
        children: [
          const Icon(Icons.push_pin_rounded, size: 16, color: AppTheme.primaryColor),
          const SizedBox(width: 8),
          Expanded(child: Text(_pinnedMessage!['text'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
          IconButton(
            icon: const Icon(Icons.close, size: 16),
            onPressed: () async {
              await Supabase.instance.client.from('community_messages').update({'is_pinned': false}).eq('id', _pinnedMessage!['id']);
              _loadPinnedMessage();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMessageList(UserModel? user) {
    if (_messages.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.05),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.forum_rounded, size: 64, color: AppTheme.primaryColor.withOpacity(0.3)),
            ),
            const SizedBox(height: 24),
            const Text(
              'لا توجد رسائل بعد... 👋',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              'كن أول من يشارك في هذا المجتمع الرائع!',
              style: TextStyle(color: Colors.grey.withOpacity(0.8), fontSize: 13),
            ),
          ],
        ).animate().fadeIn(duration: 600.ms).scale(begin: const Offset(0.9, 0.9)),
      );
    }

    return ListView.builder(
      reverse: true,
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(vertical: 16),
      itemCount: _messages.length + (_isLoadingMore ? 1 : 0),
      itemBuilder: (ctx, idx) {
        if (idx == _messages.length) return const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()));
        final msg = _messages[idx];
        return ChatBubble(
          msg: msg,
          isMe: msg['sender_id'] == Supabase.instance.client.auth.currentUser?.id,
          onReaction: (emoji) => _addReaction(msg['id'], emoji),
          onLongPress: () => _showActions(msg, Theme.of(context).brightness == Brightness.dark),
          onAvatarTap: () => _viewProfile(msg['sender_id'], msg['sender_name'], msg['sender_photo']),
          onReply: () => setState(() => _replyingMessage = msg),
          onScrollToReply: (replyId) {
            final idx = _messages.indexWhere((m) => m['id'] == replyId);
            if (idx != -1) {
              _scrollController.animateTo(
                _scrollController.position.maxScrollExtent - (idx * 80.0), // Adjust for reverse list
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            }
          },
          onPlayVoiceNote: _playVoiceNote, // Pass the play voice note function
        ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.1);
      },
    );
  }

  Widget _buildInputArea(bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A).withOpacity(0.9) : Colors.white.withOpacity(0.9),
        border: Border(top: BorderSide(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05))),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(isDark ? 0.3 : 0.05), blurRadius: 20, offset: const Offset(0, -5))
        ],
      ),
      child: ClipRRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: const Icon(Icons.add_rounded, color: AppTheme.primaryColor), 
                  onPressed: () => _showAttachmentMenu(isDark)
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withOpacity(0.05) : const Color(0xFFF1F5F9), 
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: _editingMessageId != null ? AppTheme.primaryColor : (isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
                      width: 1
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_editingMessageId != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8, right: 8),
                          child: Row(
                            children: [
                              const Icon(Icons.edit_rounded, size: 12, color: AppTheme.primaryColor),
                              const SizedBox(width: 4),
                              const Text('تعديل الرسالة...', style: TextStyle(fontSize: 10, color: AppTheme.primaryColor, fontWeight: FontWeight.bold)),
                              const Spacer(),
                              InkWell(onTap: () => setState(() { _editingMessageId = null; _messageController.clear(); }), child: const Icon(Icons.close, size: 12, color: Colors.grey)),
                            ],
                          ),
                        ),
                      TextField(
                        controller: _messageController,
                        style: const TextStyle(fontSize: 14),
                        maxLines: 4,
                        minLines: 1,
                        onChanged: (text) => _setTypingStatus(text.isNotEmpty), // Update typing status
                        decoration: const InputDecoration(
                          hintText: 'اكتب رسالتك...', 
                          hintStyle: TextStyle(fontSize: 14, color: Colors.grey),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [AppTheme.primaryColor, Color(0xFF6366F1)]),
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: AppTheme.primaryColor.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 2))],
                ),
                child: IconButton(
                  icon: Icon(_editingMessageId != null ? Icons.check_rounded : Icons.send_rounded, color: Colors.white, size: 20), 
                  onPressed: () => _sendMessage()
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAttachmentMenu(bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: isDark ? AppTheme.surfaceDark : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(32))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.image, color: Colors.blue), title: const Text('صورة'), onTap: () { Navigator.pop(ctx); _uploadImage(); }),
            ListTile(leading: const Icon(Icons.audiotrack, color: Colors.green), title: const Text('ملاحظة صوتية'), onTap: () { Navigator.pop(ctx); _startVoiceNoteRecording(); }),
            ListTile(leading: const Icon(Icons.attach_file, color: Colors.purple), title: const Text('ملف'), onTap: () { Navigator.pop(ctx); _uploadFile(); }),
          ],
        ),
      ),
    );
  }

  void _showActions(Map<String, dynamic> msg, bool isDark) {
    final user = ref.read(userModelProvider).valueOrNull;
    final bool isMe = msg['sender_id'] == user?.uid;
    final bool isAdmin = user?.role == UserRole.admin;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: isDark ? AppTheme.surfaceDark : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(32))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isMe) ListTile(leading: const Icon(Icons.edit_rounded), title: const Text('تعديل'), onTap: () { Navigator.pop(ctx); setState(() { _editingMessageId = msg['id']; _messageController.text = msg['text']; }); }),
            if (isMe || isAdmin) ListTile(leading: const Icon(Icons.delete_rounded, color: Colors.red), title: const Text('حذف', style: TextStyle(color: Colors.red)), onTap: () { Navigator.pop(ctx); _deleteMessage(msg['id']); }),
            ListTile(leading: const Icon(Icons.reply_rounded), title: const Text('رد'), onTap: () { Navigator.pop(ctx); setState(() => _replyingMessage = msg); }),
            ListTile(leading: const Icon(Icons.copy_rounded), title: const Text('نسخ'), onTap: () { Clipboard.setData(ClipboardData(text: msg['text'])); Navigator.pop(ctx); SuccessSnackBar.show(context, 'تم نسخ الرسالة.'); }),
            ListTile(leading: const Icon(Icons.push_pin_rounded), title: const Text('تثبيت'), onTap: () async { Navigator.pop(ctx); await Supabase.instance.client.from('community_messages').update({'is_pinned': true}).eq('id', msg['id']); _loadPinnedMessage(); SuccessSnackBar.show(context, 'تم تثبيت الرسالة.'); }),
          ],
        ),
      ),
    );
  }

  void _viewProfile(String userId, String userName, String? userPhoto) {
    Navigator.push(context, AppTransitions.fadeScaleRoute(PublicProfileScreen(userId: userId)));
  }

  Widget _buildRestrictedNotice(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: isDark ? AppTheme.surfaceDark : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.lock_outline_rounded, color: Colors.grey),
          SizedBox(width: 12),
          Text('المحادثة مقتصرة على المشرفين فقط', style: TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildJoinFooter(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: isDark ? AppTheme.surfaceDark : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
      child: Column(
        children: [
          const Text('انضم إلى المجتمع للمشاركة في المحادثة!', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () => _joinCommunity(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
            ),
            child: const Text('انضم الآن ✨', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

// Assuming ChatBubble widget is defined elsewhere and handles message display
// It should be updated to handle voice notes and cached images
class ChatBubble extends StatelessWidget {
  final Map<String, dynamic> msg;
  final bool isMe;
  final Function(String) onReaction;
  final VoidCallback onLongPress;
  final VoidCallback onAvatarTap;
  final VoidCallback onReply;
  final Function(String) onScrollToReply;
  final Function(String) onPlayVoiceNote; // New callback for playing voice notes

  const ChatBubble({
    super.key,
    required this.msg,
    required this.isMe,
    required this.onReaction,
    required this.onLongPress,
    required this.onAvatarTap,
    required this.onReply,
    required this.onScrollToReply,
    required this.onPlayVoiceNote,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final String? imageUrl = msg['image_url'];
    final String? voiceNoteUrl = msg['voice_note_url'];
    final String? text = msg['text'];
    final String? replyToSenderName = msg['reply_to_sender_name'];
    final String? replyToText = msg['reply_to_text'];
    final String? replyToMessageId = msg['reply_to_message_id'];

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          padding: const EdgeInsets.all(12),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
          decoration: BoxDecoration(
            color: isMe ? AppTheme.primaryColor : (isDark ? Colors.grey[800] : Colors.grey[200]),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: isMe ? const Radius.circular(16) : const Radius.circular(4),
              bottomRight: isMe ? const Radius.circular(4) : const Radius.circular(16),
            ),
          ),
          child: Column(
            crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              if (replyToMessageId != null && (replyToSenderName != null || replyToText != null))
                GestureDetector(
                  onTap: () => onScrollToReply(replyToMessageId),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: isMe ? Colors.white.withOpacity(0.2) : Colors.black.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border(left: BorderSide(color: isMe ? Colors.white : AppTheme.primaryColor, width: 3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(replyToSenderName ?? 'رسالة سابقة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: isMe ? Colors.white70 : AppTheme.primaryColor)),
                        if (replyToText != null) Text(replyToText, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: isMe ? Colors.white54 : Colors.black54)),
                      ],
                    ),
                  ),
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isMe) ...[
                    GestureDetector(
                      onTap: onAvatarTap,
                      child: ProfileFrameWidget(
                        frameType: msg['sender_frame'],
                        radius: 12,
                        child: CircleAvatar(
                          radius: 12,
                          backgroundImage: (msg['sender_photo'] != null && msg['sender_photo'].isNotEmpty) 
                            ? NetworkImage(msg['sender_photo']) 
                            : null,
                          child: (msg['sender_photo'] == null || msg['sender_photo'].isEmpty) 
                            ? const Icon(Icons.person, size: 12) 
                            : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    msg['sender_name'] ?? 'مجهول',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: isMe ? Colors.white70 : AppTheme.primaryColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (text != null) 
                Text(
                  text,
                  style: TextStyle(color: isMe ? Colors.white : (isDark ? Colors.white : Colors.black)),
                ),
              if (imageUrl != null)
                Padding(
                  padding: EdgeInsets.only(top: text != null ? 8.0 : 0.0),
                  child: GestureDetector(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FullScreenImageViewer(imageUrl: imageUrl))),
                    child: CachedNetworkImage(
                      imageUrl: imageUrl,
                      placeholder: (context, url) => const CircularProgressIndicator(),
                      errorWidget: (context, url, error) => const Icon(Icons.error),
                      imageBuilder: (context, imageProvider) => Container(
                        width: 200,
                        height: 150,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          image: DecorationImage(image: imageProvider, fit: BoxFit.cover),
                        ),
                      ),
                    ),
                  ),
                ),
              if (voiceNoteUrl != null)
                Padding(
                  padding: EdgeInsets.only(top: text != null || imageUrl != null ? 8.0 : 0.0),
                  child: _VoiceNotePlayer(voiceNoteUrl: voiceNoteUrl, onPlay: onPlayVoiceNote, isMe: isMe), // Use dedicated voice note player widget
                ),
              const SizedBox(height: 4),
              Text(
                intl.DateFormat('hh:mm a').format(DateTime.parse(msg['created_at']).toLocal()),
                style: TextStyle(fontSize: 9, color: isMe ? Colors.white54 : (isDark ? Colors.grey[400] : Colors.grey[600])),
              ),
              if (msg['reactions'] != null && (msg['reactions'] as Map).isNotEmpty)
                _buildReactions(msg['reactions'], isMe, onReaction),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReactions(Map<String, dynamic> reactions, bool isMe, Function(String) onReaction) {
    return Padding(
      padding: const EdgeInsets.only(top: 8.0),
      child: Wrap(
        alignment: isMe ? WrapAlignment.end : WrapAlignment.start,
        spacing: 4,
        runSpacing: 4,
        children: reactions.entries.map((entry) {
          final emoji = entry.key;
          final users = List<String>.from(entry.value);
          return GestureDetector(
            onTap: () => onReaction(emoji),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isMe ? Colors.white.withOpacity(0.3) : Colors.black.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withOpacity(0.1)),
              ),
              child: Text('$emoji ${users.length}', style: const TextStyle(fontSize: 10)),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _VoiceNotePlayer extends StatefulWidget {
  final String voiceNoteUrl;
  final Function(String) onPlay;
  final bool isMe;

  const _VoiceNotePlayer({
    required this.voiceNoteUrl,
    required this.onPlay,
    required this.isMe,
  });

  @override
  State<_VoiceNotePlayer> createState() => _VoiceNotePlayerState();
}

class _VoiceNotePlayerState extends State<_VoiceNotePlayer> {
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  final AudioPlayer _audioPlayer = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _initAudioPlayer();
  }

  void _initAudioPlayer() {
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state == PlayerState.playing;
        });
      }
    });

    _audioPlayer.onDurationChanged.listen((newDuration) {
      if (mounted) {
        setState(() {
          _duration = newDuration;
        });
      }
    });

    _audioPlayer.onPositionChanged.listen((newPosition) {
      if (mounted) {
        setState(() {
          _position = newPosition;
        });
      }
    });

    _audioPlayer.onPlayerComplete.listen((event) {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _position = Duration.zero;
        });
      }
    });
  }

  Future<void> _play() async {
    if (_isPlaying) {
      await _audioPlayer.pause();
    } else {
      // This will trigger the caching logic in the parent widget's _playVoiceNote
      await widget.onPlay(widget.voiceNoteUrl);
      // Once cached and played, we can control it directly
      await _audioPlayer.play(UrlSource(widget.voiceNoteUrl)); // Use UrlSource for direct playback after initial caching
    }
  }

  String _formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(d.inMinutes.remainder(60));
    final seconds = twoDigits(d.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: widget.isMe ? Colors.white.withOpacity(0.3) : Colors.black.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(_isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: widget.isMe ? Colors.white : AppTheme.primaryColor),
            onPressed: _play,
          ),
          Expanded(
            child: Slider(
              min: 0,
              max: _duration.inSeconds.toDouble(),
              value: _position.inSeconds.toDouble(),
              onChanged: (value) async {
                final position = Duration(seconds: value.toInt());
                await _audioPlayer.seek(position);
              },
              activeColor: widget.isMe ? Colors.white : AppTheme.primaryColor,
              inactiveColor: widget.isMe ? Colors.white.withOpacity(0.5) : Colors.grey.withOpacity(0.5),
            ),
          ),
          Text(
            _formatDuration(_duration - _position),
            style: TextStyle(fontSize: 10, color: widget.isMe ? Colors.white70 : Colors.black54),
          ),
        ],
      ),
    );
  }
}
