import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/services/security_service.dart';
import '../../auth/providers/auth_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../tabs/admin_categories_tab.dart';

class AdminSecurityScreen extends ConsumerStatefulWidget {
  final String? communityId;
  final String? communityName;

  const AdminSecurityScreen({
    super.key,
    this.communityId,
    this.communityName,
  });

  @override
  ConsumerState<AdminSecurityScreen> createState() => _AdminSecurityScreenState();
}

class _AdminSecurityScreenState extends ConsumerState<AdminSecurityScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final SecurityService _securityService = SecurityService();
  bool _isLoading = false;

  // Data for Violations & Bans
  List<Map<String, dynamic>> _violations = [];
  List<Map<String, dynamic>> _bans = [];
  List<Map<String, dynamic>> _users = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _loadAllSecurityData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAllSecurityData() async {
    setState(() => _isLoading = true);
    await Future.wait([
      _loadViolations(),
      _loadBans(),
    ]);
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _loadViolations() async {
    try {
      var query = Supabase.instance.client
          .from('violations')
          .select('*, profiles!violations_user_id_fkey(name, photo_url)');
          
      if (widget.communityId != null) {
        query = query.eq('community_id', widget.communityId!);
      }
      
      final data = await query.order('created_at', ascending: false);
      if (mounted) setState(() => _violations = List<Map<String, dynamic>>.from(data));
    } catch (e) {
      // FirebaseCrashlytics.instance.recordError(e, null);
    }
  }

  Future<void> _loadBans() async {
    try {
      var query = Supabase.instance.client
          .from('bans')
          .select('*, profiles!bans_user_id_fkey(name, photo_url)')
          .eq('is_active', true);
          
      if (widget.communityId != null) {
        query = query.eq('community_id', widget.communityId!);
      }
      
      final data = await query.order('expires_at', ascending: true);
      if (mounted) setState(() => _bans = List<Map<String, dynamic>>.from(data));
    } catch (e) {
      // FirebaseCrashlytics.instance.recordError(e, null);
    }
  }

  Future<void> _searchUsers(String query) async {
    if (query.isEmpty) { setState(() => _users = []); return; }
    try {
      final data = await Supabase.instance.client
          .from('profiles')
          .select('id, name, photo_url, role')
          .neq('role', 'admin')
          .ilike('name', '%$query%')
          .limit(20);
      if (mounted) setState(() => _users = List<Map<String, dynamic>>.from(data));
    } catch (e) {
      // FirebaseCrashlytics.instance.recordError(e, null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: Text(widget.communityName != null 
              ? 'أمان ${widget.communityName} 🛡️' 
              : 'مركز الأمان والرقابة 🛡️', 
              style: const TextStyle(fontWeight: FontWeight.bold)),
          bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabs: const [
              Tab(text: '📋 المخالفات', icon: Icon(Icons.warning_amber_rounded, size: 18)),
              Tab(text: '🚫 الحظر', icon: Icon(Icons.block_flipped, size: 18)),
              Tab(text: '🔞 الكلمات الممنوعة', icon: Icon(Icons.spellcheck_rounded, size: 18)),
              Tab(text: '⚙️ الإعدادات', icon: Icon(Icons.settings_suggest_rounded, size: 18)),
              Tab(text: '📂 التصنيفات', icon: Icon(Icons.category_rounded, size: 18)),
            ],
            indicatorColor: AppTheme.primaryColor,
            labelColor: AppTheme.primaryColor,
            unselectedLabelColor: Colors.grey,
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadAllSecurityData,
            ),
          ],
        ),
        body: _isLoading 
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabController,
                children: [
                  _buildViolationsTab(isDark),
                  _buildBansTab(isDark),
                  _buildBannedWordsTab(isDark),
                  _buildGeneralSettingsTab(isDark),
                  AdminCategoriesTab(),
                ],
              ),
      ),
    );
  }

  // --- 1. تبويب المخالفات ---
  Widget _buildViolationsTab(bool isDark) {
    if (_violations.isEmpty) {
      return Center(child: Text('لا توجد مخالفات حالياً ✅', style: TextStyle(color: Colors.grey)));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _violations.length,
      itemBuilder: (context, index) {
        final v = _violations[index];
        final user = v['profiles'] as Map<String, dynamic>?;
        final userName = user?['name'] ?? 'مستخدم';
        final type = v['violation_type'] ?? 'unknown';
        final severityColor = type == 'banned_word' ? Colors.red : (type == 'link' ? Colors.orange : Colors.blue);
        
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: isDark ? AppTheme.surfaceDark : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: severityColor.withValues(alpha: 0.2), width: 1),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: Stack(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: severityColor.withValues(alpha: 0.1),
                  backgroundImage: user?['photo_url'] != null ? CachedNetworkImageProvider(user!['photo_url']) : null,
                  child: user?['photo_url'] == null ? Text(userName[0], style: TextStyle(color: severityColor, fontWeight: FontWeight.bold)) : null,
                ),
                Positioned(
                  bottom: 0, right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(color: severityColor, shape: BoxShape.circle, border: Border.all(color: isDark ? AppTheme.surfaceDark : Colors.white, width: 2)),
                    child: Icon(_getViolationIcon(type), size: 10, color: Colors.white),
                  ),
                ),
              ],
            ),
            title: Text(userName, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text(v['message'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: isDark ? Colors.white70 : Colors.black87)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: severityColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                  child: Text(_getViolationTypeName(type), style: TextStyle(fontSize: 10, color: severityColor, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 4),
                Text(_formatDate(v['created_at']), style: TextStyle(fontSize: 9, color: Colors.grey.withValues(alpha: 0.6))),
              ],
            ),
            trailing: PopupMenuButton(
              icon: const Icon(Icons.more_vert_rounded, color: Colors.grey),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              itemBuilder: (ctx) => [
                const PopupMenuItem(value: 'ban', child: Row(children: [Icon(Icons.block, color: Colors.red, size: 18), SizedBox(width: 10), Text('🚫 حظر المستخدم')])),
                const PopupMenuItem(value: 'clear', child: Row(children: [Icon(Icons.delete_sweep, color: Colors.blue, size: 18), SizedBox(width: 10), Text('🗑️ مسح المخالفات')])),
              ],
              onSelected: (val) {
                if (val == 'ban') _showBanDialog({'id': v['user_id'], 'name': userName});
                if (val == 'clear') _clearViolations(v['user_id'], userName);
              },
            ),
          ),
        ).animate().fadeIn(delay: (index * 20).ms).slideX(begin: 0.1);
      },
    );
  }

  // --- 2. تبويب الحظر ---
  Widget _buildBansTab(bool isDark) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: ElevatedButton.icon(
            onPressed: _showQuickBanDialog,
            icon: const Icon(Icons.add_moderator_rounded, color: Colors.white),
            label: const Text('إضافة حظر جديد', style: TextStyle(color: Colors.white)),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, minimumSize: const Size(double.infinity, 45)),
          ),
        ),
        Expanded(
          child: _bans.isEmpty
              ? const Center(child: Text('لا يوجد أعضاء محظورون حالياً'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _bans.length,
                  itemBuilder: (context, index) {
                    final ban = _bans[index];
                    final user = ban['profiles'] as Map<String, dynamic>?;
                    final userName = user?['name'] ?? 'مستخدم';
                    return Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 8),
                      color: Colors.red.withValues(alpha: 0.05),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                        title: Text(userName, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('السبب: ${ban['reason']} | ينتهي: ${_formatDate(ban['expires_at'])}', style: const TextStyle(fontSize: 11)),
                        trailing: TextButton(
                          onPressed: () => _unbanUser(ban['id'].toString(), ban['user_id'], userName),
                          child: const Text('رفع الحظر', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // --- 3. تبويب الكلمات الممنوعة ---
  Widget _buildBannedWordsTab(bool isDark) {
    return Column(
      children: [
        _buildAddWordCard(isDark),
        Expanded(
          child: FutureBuilder<List<dynamic>>(
            future: Supabase.instance.client
                .from('banned_words')
                .select()
                .eq('is_active', true)
                .order('created_at', ascending: false),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              final words = snapshot.data ?? [];
              if (words.isEmpty) return Center(child: Text('لا توجد كلمات ممنوعة حالياً', style: TextStyle(color: Colors.grey)));

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: words.length,
                itemBuilder: (context, index) {
                  final word = words[index];
                  return Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05))),
                    child: ListTile(
                      title: Text(word['word'], style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('الخطورة: ${_translateSeverity(word['severity'])} | التصنيف: ${_translateCategory(word['category'] ?? "عام")}'),
                      trailing: IconButton(icon: const Icon(Icons.delete_outline, color: Colors.redAccent), onPressed: () => _removeWord(word['word'])),
                    ),
                  ).animate().fadeIn().slideX(begin: 0.1);
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAddWordCard(bool isDark) {
    final wordController = TextEditingController();
    String severity = 'medium';
    String category = 'عام';

    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: isDark ? AppTheme.surfaceDark : Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)]),
      child: Column(
        children: [
          TextField(controller: wordController, decoration: const InputDecoration(hintText: 'أضف كلمة ممنوعة جديدة...', prefixIcon: Icon(Icons.add_moderator_rounded))),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: severity,
                  decoration: const InputDecoration(labelText: 'الخطورة', border: OutlineInputBorder()),
                  items: [
                    {'val': 'low', 'label': 'منخفضة'},
                    {'val': 'medium', 'label': 'متوسطة'},
                    {'val': 'high', 'label': 'عالية'},
                    {'val': 'critical', 'label': 'حرجة جداً'},
                  ].map((s) => DropdownMenuItem(value: s['val'], child: Text(s['label']!))).toList(),
                  onChanged: (v) => severity = v!,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: category,
                  decoration: const InputDecoration(labelText: 'التصنيف', border: OutlineInputBorder()),
                  items: [
                    {'val': 'عام', 'label': 'عام'},
                    {'val': 'sexual', 'label': 'محتوى غير لائق'},
                    {'val': 'violence', 'label': 'عنف / تهديد'},
                    {'val': 'spam', 'label': 'إزعاج / تكرار'},
                    {'val': 'insult', 'label': 'شتائم / إهانة'},
                  ].map((c) => DropdownMenuItem(value: c['val'], child: Text(c['label']!))).toList(),
                  onChanged: (v) => category = v!,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => _addWord(wordController.text, severity, category),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, minimumSize: const Size(double.infinity, 45), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            child: const Text('إضافة للقاموس الممنوع 🔒', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // --- 4. تبويب الإعدادات العامة ---
  Widget _buildGeneralSettingsTab(bool isDark) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client.from('security_settings').stream(primaryKey: ['id']),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final settings = snapshot.data ?? [];
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: settings.length,
          itemBuilder: (context, index) {
            final setting = settings[index];
            final key = setting['setting_key'];
            final value = setting['setting_value'];
            final desc = setting['description'];
            if (value == 'true' || value == 'false') return _buildSwitchSetting(key, desc, value == 'true', isDark);
            return _buildTextSetting(key, desc, value, isDark);
          },
        );
      },
    );
  }

  Widget _buildSwitchSetting(String key, String title, bool value, bool isDark) {
    return Card(
      elevation: 0, margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: SwitchListTile(
        title: Text(_getTranslatedTitle(key, title), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        value: value, onChanged: (v) => _updateSetting(key, v.toString()), activeColor: AppTheme.primaryColor,
      ),
    );
  }

  Widget _buildTextSetting(String key, String title, String value, bool isDark) {
    return Card(
      elevation: 0, margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        title: Text(_getTranslatedTitle(key, title), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        trailing: SizedBox(width: 80, child: TextField(textAlign: TextAlign.center, decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()), controller: TextEditingController(text: value), onSubmitted: (v) => _updateSetting(key, v))),
      ),
    );
  }

  // --- Helper Methods ---

  String _getViolationTypeName(String type) {
    switch (type) {
      case 'banned_word': return 'كلمات ممنوعة 🔞';
      case 'link': return 'روابط خارجية 🔗';
      case 'phone': return 'أرقام هواتف 📱';
      case 'spam': return 'تكرار/سبام 🛡️';
      case 'screen_recording': return 'تسجيل شاشة 📸';
      default: return 'مخالفة عامة ⚠️';
    }
  }

  String _getTranslatedTitle(String key, String fallback) {
    switch (key) {
      case 'link_blocking_enabled': return 'حظر الروابط التلقائي 🔗';
      case 'profanity_filter_enabled': return 'فلتر الكلمات البذيئة 🔞';
      case 'spam_protection_enabled': return 'الحماية من الرسائل المزعجة 🛡️';
      case 'max_messages_per_minute': return 'الحد الأقصى للرسائل (دقيقة) ⏱️';
      case 'maintenance_mode': return 'وضع الصيانة للمنصة 🛠️';
      case 'emulator_protection_enabled': return 'حماية من المحاكيات 🛡️';
      default: return fallback;
    }
  }

  String _translateSeverity(String s) {
    switch (s) {
      case 'low': return 'منخفضة';
      case 'medium': return 'متوسطة';
      case 'high': return 'عالية';
      case 'critical': return 'حرجة جداً';
      default: return s;
    }
  }

  String _translateCategory(String c) {
    switch (c) {
      case 'sexual': return 'محتوى غير لائق';
      case 'violence': return 'عنف / تهديد';
      case 'spam': return 'إزعاج / تكرار';
      case 'insult': return 'شتائم / إهانة';
      default: return c;
    }
  }

  IconData _getViolationIcon(String type) {
    switch (type) {
      case 'banned_word': return Icons.block;
      case 'link': return Icons.link_off;
      case 'phone': return Icons.phone_disabled;
      case 'spam': return Icons.timer_off;
      case 'screen_recording': return Icons.videocam_off;
      default: return Icons.warning;
    }
  }

  String _formatDate(dynamic dateTime) {
    if (dateTime == null) return '';
    try {
      final d = DateTime.parse(dateTime.toString()).toLocal();
      final now = DateTime.now();
      final diff = now.difference(d);
      if (diff.inMinutes < 1) return 'الآن';
      if (diff.inHours < 1) return 'منذ ${diff.inMinutes} دقيقة';
      if (diff.inDays < 1) return 'منذ ${diff.inHours} ساعة';
      return '${d.day}/${d.month}/${d.year}';
    } catch (_) { return ''; }
  }

  void _showQuickBanDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          height: MediaQuery.of(context).size.height * 0.7,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Text('ابحث عن مستخدم لحظره', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              TextField(
                decoration: const InputDecoration(hintText: 'اكتب اسم المستخدم...', prefixIcon: Icon(Icons.search)),
                onChanged: (val) async {
                  await _searchUsers(val);
                  setModalState(() {});
                },
              ),
              const SizedBox(height: 16),
              Expanded(
              child: ListView.builder(
                itemCount: _users.length,
                itemBuilder: (ctx, i) => ListTile(
                  leading: CircleAvatar(backgroundImage: _users[i]['photo_url'] != null ? CachedNetworkImageProvider(_users[i]['photo_url']) : null),
                  title: Text(_users[i]['name'] ?? 'بدون اسم'),
                  onTap: () { Navigator.pop(ctx); _showBanDialog(_users[i]); },
                ),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  void _showBanDialog(Map<String, dynamic> user) {
    final reasonCtrl = TextEditingController();
    Duration duration = const Duration(hours: 1);
    showModalBottomSheet(
      context: context, isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheetState) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom, top: 20, left: 20, right: 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('حظر ${user['name']} 🚫', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'السبب', border: OutlineInputBorder())),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            ChoiceChip(label: const Text('ساعة'), selected: duration.inHours == 1, onSelected: (_) => setSheetState(() => duration = const Duration(hours: 1))),
            ChoiceChip(label: const Text('يوم'), selected: duration.inDays == 1, onSelected: (_) => setSheetState(() => duration = const Duration(days: 1))),
            ChoiceChip(label: const Text('أسبوع'), selected: duration.inDays == 7, onSelected: (_) => setSheetState(() => duration = const Duration(days: 7))),
          ]),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () { Navigator.pop(ctx); _banUser(user['id'], user['name'], duration, reasonCtrl.text); },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, minimumSize: const Size(double.infinity, 45)),
            child: const Text('تأكيد الحظر', style: TextStyle(color: Colors.white)),
          ),
          const SizedBox(height: 20),
        ]),
      )),
    );
  }

  // --- Database Operations ---

  Future<void> _addWord(String word, String severity, String category) async {
    if (word.isEmpty) return;
    final user = ref.read(userModelProvider).valueOrNull;
    final success = await _securityService.addBannedWord(word, severity, category, user?.uid ?? '', user?.name ?? 'Admin');
    if (success && mounted) showSuccessSnackBar(context, 'تمت إضافة الكلمة بنجاح ✨');
  }

  Future<void> _removeWord(String word) async {
    final user = ref.read(userModelProvider).valueOrNull;
    final success = await _securityService.removeBannedWord(word, user?.uid ?? '', user?.name ?? 'Admin');
    if (success && mounted) showSuccessSnackBar(context, 'تم حذف الكلمة 🗑️');
  }

  Future<void> _updateSetting(String key, String value) async {
    final success = await _securityService.updateSecuritySetting(key, value);
    if (success && mounted) showSuccessSnackBar(context, 'تم تحديث الإعداد ✅');
  }

  Future<void> _banUser(String userId, String userName, Duration duration, String reason) async {
    try {
      await Supabase.instance.client.from('bans').insert({
        'user_id': userId,
        'community_id': widget.communityId,
        'reason': reason,
        'banned_by': Supabase.instance.client.auth.currentUser?.id,
        'banned_at': DateTime.now().toUtc().toIso8601String(),
        'expires_at': DateTime.now().toUtc().add(duration).toIso8601String(),
        'is_active': true,
      });
      showSuccessSnackBar(context, 'تم حظر $userName ✅');
      _loadBans();
    } catch (e) { showErrorSnackBar(context, 'فشل الحظر: $e'); }
  }

  Future<void> _unbanUser(String banId, String userId, String userName) async {
    try {
      // ✅ [SECURITY] Atomic Unban via RPC ensures all tables update simultaneously
      await Supabase.instance.client.rpc('unban_user_v1', params: {'p_ban_id': banId, 'p_user_id': userId});
      showSuccessSnackBar(context, 'تم رفع الحظر ✅');
      _loadBans();
    } catch (e) { showErrorSnackBar(context, 'فشل الإجراء: $e'); }
  }

  Future<void> _clearViolations(String userId, String userName) async {
    try {
      await Supabase.instance.client.from('violations').delete().eq('user_id', userId);
      showSuccessSnackBar(context, 'تم مسح مخالفات $userName ✅');
      _loadViolations();
    } catch (e) { showErrorSnackBar(context, 'فشل المسح: $e'); }
  }
}
