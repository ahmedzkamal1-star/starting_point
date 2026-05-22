import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/services/cloudinary_service.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/services/security_service.dart';

class CommunityChatScreen extends StatefulWidget {
  final String communityId;
  final String communityName;

  const CommunityChatScreen({
    super.key,
    required this.communityId,
    required this.communityName,
  });

  @override
  State<CommunityChatScreen> createState() => _CommunityChatScreenState();
}

class _CommunityChatScreenState extends State<CommunityChatScreen> with TickerProviderStateMixin {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _sb = Supabase.instance.client;
  final _cloudinaryService = CloudinaryService();

  String? _uid;
  String? _userName;
  bool _isUploading = false;
  bool _isLoading = true;
  bool _isPickerActive = false;
  String _searchQuery = '';
  bool _isSearching = false;

  // ✅ متغيرات الأمان والتحكم في السبام للجروبات
  String? _lastMessageText;
  DateTime? _lastMessageTime;
  int _messageCountThisMinute = 0;
  DateTime? _minuteStart;
  final SecurityService _securityService = SecurityService();

  @override
  void initState() {
    super.initState();
    _uid = _sb.auth.currentUser?.id;
    _loadUser();
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadUser() async {
    if (_uid == null) return;
    try {
      final profile = await _sb.from('profiles').select().eq('id', _uid!).maybeSingle();
      if (profile != null) _userName = profile['name'];
      if (mounted) setState(() => _isLoading = false);
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendMessage({String? imageUrl}) async {
    // ✅ التحقق من صحة الرسالة وتطهيرها (Sanitization)
    final text = _msgCtrl.text.trim();
    if (text.isEmpty && imageUrl == null) return;
    if (text.length > 5000) {
      if (mounted) showErrorSnackBar(context, 'الرسالة طويلة جداً (الحد الأقصى 5000 حرف)');
      return;
    }

    try {
      final currentUid = _sb.auth.currentUser?.id;
      if (currentUid == null) return;
      
      // ✅ [SECURITY] معدل إرسال الرسائل ومنع السبام والتكرار
      if (text.isNotEmpty) {
        // 1. منع التكرار
        if (_lastMessageText == text && 
            _lastMessageTime != null && 
            DateTime.now().difference(_lastMessageTime!) < const Duration(seconds: 5)) {
          if (mounted) showErrorSnackBar(context, 'لا يمكن إرسال نفس الرسالة مرتين متتاليتين ⚠️');
          return;
        }
        
        // 2. معدل إرسال الرسائل (Rate Limit)
        final now = DateTime.now();
        final settings = await _securityService.getSecuritySettings();
        final maxMsgs = int.tryParse(settings['max_messages_per_minute'] ?? '10') ?? 10;

        if (_minuteStart == null || now.difference(_minuteStart!) > const Duration(minutes: 1)) {
          _messageCountThisMinute = 0;
          _minuteStart = now;
        }
        _messageCountThisMinute++;
        if (_messageCountThisMinute > maxMsgs) {
          if (mounted) showErrorSnackBar(context, 'لقد تجاوزت الحد المسموح ($maxMsgs رسائل في الدقيقة) ⚠️');
          return;
        }

        // 3. فحص الكلمات المحظورة والروابط
        final safetyResult = await _securityService.checkTextSafety(text);
        if (!safetyResult.isSafe) {
          if (mounted) showErrorSnackBar(context, safetyResult.message);
          
          // تسجيل المخالفة تلقائياً في قاعدة البيانات وتفعيل إنذار الحظر
          final profileData = await _sb.from('profiles').select('name').eq('id', currentUid).maybeSingle();
          final senderName = profileData?['name'] ?? 'مستخدم';
          
          await SecurityService.reportViolation(
            type: safetyResult.violationType ?? 'unknown',
            userId: currentUid,
            userName: senderName,
          );
          return;
        }

        // حفظ الرسالة الأخيرة وتوقيتها للتحقق القادم
        _lastMessageText = text;
        _lastMessageTime = DateTime.now();
      }
      
      final profileData = await _sb.from('profiles').select('name').eq('id', currentUid).maybeSingle();
      final senderName = profileData?['name'] ?? 'مستخدم';


      await _sb.from('community_messages').insert({
        'community_id': widget.communityId,
        'sender_id': currentUid,
        'sender_name': senderName,
        'text': text,
        'image_url': imageUrl ?? '',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      
      if (!mounted) return;
      _msgCtrl.clear();
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل الإرسال: $e');
    }
  }

  Future<void> _pickImage() async {
    if (_isPickerActive) return;
    XFile? image;
    try {
      setState(() => _isPickerActive = true);
      image = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 70);
    } finally {
      if (mounted) setState(() => _isPickerActive = false);
    }

    if (image == null) return;

    setState(() => _isUploading = true);
    try {
      final bytes = await image.readAsBytes();
      final url = await _cloudinaryService.uploadFile(bytes, image.name);
      if (url != null) await _sendMessage(imageUrl: url);
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppTheme.backgroundDark : const Color(0xFFF1F5F9);

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bg,
        appBar: _buildAppBar(isDark),
        body: Column(
          children: [
            Expanded(child: _buildMessagesList(isDark)),
            _ChatInputBar(
              isDark: isDark,
              controller: _msgCtrl,
              isUploading: _isUploading,
              onSend: () => _sendMessage(),
              onPickImage: _pickImage,
            ),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(bool isDark) {
    return AppBar(
      backgroundColor: isDark ? AppTheme.backgroundDark : Colors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
        onPressed: () => Navigator.pop(context),
      ),
      title: _isSearching 
        ? TextField(
            autofocus: true,
            decoration: const InputDecoration(hintText: 'بحث في الرسائل...', border: InputBorder.none),
            onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
          )
        : Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                child: const Icon(Icons.groups_rounded, size: 18, color: AppTheme.primaryColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.communityName,
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
      actions: [
        IconButton(
          icon: Icon(_isSearching ? Icons.close : Icons.search_rounded),
          onPressed: () => setState(() {
            _isSearching = !_isSearching;
            if (!_isSearching) _searchQuery = '';
          }),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildMessagesList(bool isDark) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _sb
          .from('community_messages')
          .stream(primaryKey: ['id'])
          .eq('community_id', widget.communityId)
          .order('created_at', ascending: false),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 40),
                const SizedBox(height: 12),
                Text('عذراً، حدث خطأ في تحميل الرسائل', style: TextStyle(color: isDark ? Colors.white70 : Colors.black54)),
                TextButton(onPressed: () => setState(() {}), child: const Text('إعادة المحاولة')),
              ],
            ),
          );
        }

        if (snap.connectionState == ConnectionState.waiting) {
          return _buildSkeletonList(isDark);
        }

        List<Map<String, dynamic>> msgs = snap.data ?? [];
        
        // [FIX] Supabase .stream().order() is not always reliable, sort on client side
        msgs.sort((a, b) {
          final da = DateTime.tryParse(a['created_at'].toString()) ?? DateTime.now();
          final db = DateTime.tryParse(b['created_at'].toString()) ?? DateTime.now();
          return db.compareTo(da);
        });
        
        if (_searchQuery.isNotEmpty) {
          msgs = msgs.where((m) => (m['text'] ?? '').toString().toLowerCase().contains(_searchQuery)).toList();
        }

        if (msgs.isEmpty) return _buildEmptyState(isDark);

        final currentUserId = _sb.auth.currentUser?.id;

        return ListView.builder(
          reverse: true,
          controller: _scrollCtrl,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          itemCount: msgs.length,
          itemBuilder: (context, i) {
            final msg = msgs[i];
            final isMe = msg['sender_id'] == currentUserId;
            return _MessageBubble(msg: msg, isMe: isMe, isDark: isDark)
                .animate()
                .fadeIn(duration: 300.ms)
                .slideX(begin: isMe ? 0.1 : -0.1, curve: Curves.easeOut);
          },
        );
      },
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.chat_bubble_outline_rounded, size: 60, color: Colors.grey.withValues(alpha: 0.2)),
          const SizedBox(height: 16),
          const Text('لا توجد رسائل بعد.. ابدأ النقاش الآن! 🚀', style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildSkeletonList(bool isDark) {
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.all(20),
      itemCount: 5,
      itemBuilder: (_, i) => Align(
        alignment: i % 2 == 0 ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 200, height: 60,
          margin: const EdgeInsets.only(bottom: 15),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
            borderRadius: BorderRadius.circular(15),
          ),
        ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1.5.seconds, color: Colors.white12),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final Map<String, dynamic> msg;
  final bool isMe;
  final bool isDark;
  const _MessageBubble({required this.msg, required this.isMe, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final text = msg['text'] ?? '';
    final imageUrl = msg['image_url'] ?? '';
    final senderName = msg['sender_name'] ?? 'مستخدم';

    return Align(
      // [FIX] RTL alignment: Me should be on the Right, Others on the Left
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        child: Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (!isMe)
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 4),
                child: Text(senderName, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
              ),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: isMe 
                  ? LinearGradient(colors: [AppTheme.primaryColor, AppTheme.primaryColor.withValues(alpha: 0.8)], begin: Alignment.topLeft, end: Alignment.bottomRight)
                  : null,
                color: isMe ? null : (isDark ? AppTheme.surfaceDark : Colors.white),
                borderRadius: BorderRadius.circular(18).copyWith(
                  bottomRight: isMe ? Radius.zero : const Radius.circular(18),
                  bottomLeft: isMe ? const Radius.circular(18) : Radius.zero,
                ),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 5, offset: const Offset(0, 2))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (imageUrl.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: CachedNetworkImage(imageUrl: imageUrl, placeholder: (_, __) => const SizedBox(height: 150, child: Center(child: CircularProgressIndicator())),),
                      ),
                    ),
                  if (text.isNotEmpty)
                    Text(text, style: TextStyle(color: isMe ? Colors.white : (isDark ? Colors.white70 : Colors.black87), fontSize: 14, height: 1.4)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatInputBar extends StatelessWidget {
  final bool isDark;
  final TextEditingController controller;
  final bool isUploading;
  final VoidCallback onSend;
  final VoidCallback onPickImage;

  const _ChatInputBar({required this.isDark, required this.controller, required this.isUploading, required this.onSend, required this.onPickImage});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.backgroundDark : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -2))],
      ),
      child: SafeArea(
        child: Row(
          children: [
            GestureDetector(
              onTap: isUploading ? null : onPickImage,
              child: Container(
                width: 44, height: 44,
                decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), shape: BoxShape.circle),
                child: isUploading 
                  ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.add_photo_alternate_rounded, color: AppTheme.primaryColor, size: 22),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: isDark ? AppTheme.surfaceDark : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    TextField(
                      controller: controller,
                      maxLines: 4, minLines: 1,
                      style: const TextStyle(fontSize: 14),
                      decoration: const InputDecoration(
                        hintText: 'اكتب رسالتك...', 
                        border: InputBorder.none, 
                        hintStyle: TextStyle(fontSize: 14, color: Colors.grey)
                      ),
                    ),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: controller,
                      builder: (context, val, _) {
                        if (val.text.length < 4000) return const SizedBox.shrink();
                        return Text(
                          '${val.text.length}/5000',
                          style: TextStyle(
                            fontSize: 9, 
                            color: val.text.length > 4900 ? Colors.red : Colors.grey
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, val, _) {
                final hasText = val.text.trim().isNotEmpty;
                return GestureDetector(
                  onTap: hasText ? onSend : null,
                  child: Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(
                      gradient: hasText ? LinearGradient(colors: [AppTheme.primaryColor, AppTheme.primaryColor.withValues(alpha: 0.8)]) : null,
                      color: hasText ? null : Colors.grey.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.send_rounded, color: hasText ? Colors.white : Colors.grey.shade400, size: 20),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
