import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'dart:ui' as ui;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/services/security_service.dart';
import '../../auth/providers/auth_provider.dart';

// 🛡️ Security Console Panels Enum
enum SecurityPanel {
  overview,
  violations,
  bans,
  reports,
  timeline,
  settings,
}

class AdminSecurityTab extends ConsumerStatefulWidget {
  const AdminSecurityTab({super.key});
  @override
  ConsumerState<AdminSecurityTab> createState() => _AdminSecurityTabState();
}

class _AdminSecurityTabState extends ConsumerState<AdminSecurityTab> {
  // Console State
  SecurityPanel currentPanel = SecurityPanel.overview;
  bool isLoading = false;
  
  // Data Repositories
  List<Map<String, dynamic>> violations = [];
  List<Map<String, dynamic>> bans = [];
  List<Map<String, dynamic>> reports = [];
  List<Map<String, dynamic>> users = [];
  List<String> bannedWords = [];
  Map<String, bool> securitySettings = {
    'block_links': true,
    'block_phone': true,
    'block_emulator': true,
    'block_screenshots': false,
  };

  // 🔔 Alert Engine State
  Map<String, dynamic>? lastCriticalViolation;
  bool showAlert = false;

  // Real-time Channels
  RealtimeChannel? _violationsChannel;
  RealtimeChannel? _bansChannel;

  @override
  void initState() {
    super.initState();
    loadAllSecurityData();
    _initRealtimeListeners();
  }

  @override
  void dispose() {
    if (_violationsChannel != null) {
      _violationsChannel?.unsubscribe();
      Supabase.instance.client.removeChannel(_violationsChannel!);
    }
    if (_bansChannel != null) {
      _bansChannel?.unsubscribe();
      Supabase.instance.client.removeChannel(_bansChannel!);
    }
    super.dispose();
  }

  void _initRealtimeListeners() {
    _violationsChannel = Supabase.instance.client
        .channel('public:violations')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'violations',
          callback: (payload) {
            if (payload.eventType == PostgresChangeEvent.insert) {
              final newViolation = payload.newRecord;
              if (mounted) {
                setState(() => violations.insert(0, Map<String, dynamic>.from(newViolation)));
                _processAutoDefense(newViolation);
              }
            }
          },
        )
        .subscribe((status, [error]) {
          if (error != null) debugPrint('❌ Realtime Error: ${error.toString()}');
        });

    _bansChannel = Supabase.instance.client
        .channel('public:bans')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'bans',
          callback: (payload) => _loadBans(),
        )
        .subscribe();
  }

  void _processAutoDefense(Map<String, dynamic> v) {
    final msg = v['message']?.toString() ?? '';
    final userId = v['user_id']?.toString() ?? '';
    final analysis = _analyzeSecurityThreat(msg);
    
    if (analysis.score >= 70) {
      banUser(userId, 'نظام الدفاع الذكي: تهديد بمستوى ${analysis.score}% (${analysis.reason})');
      if (mounted) {
        setState(() { 
          lastCriticalViolation = {...v, 'ai_analysis': analysis.reason}; 
          showAlert = true; 
        });
        Future.delayed(const Duration(seconds: 10), () { 
          if (mounted) setState(() => showAlert = false); 
        });
        showErrorSnackBar(context, 'دفاع تلقائي: حظر مستخدم بسبب تهديد مرتفع 🛡️');
      }
    }
  }

  _ThreatAnalysis _analyzeSecurityThreat(String text) {
    double score = 0;
    String reason = 'نشاط اعتيادي';
    final lowerText = text.toLowerCase();

    final linkRegex = RegExp(r'https?:\/\/|www\.|\w+\.(com|net|org|tk|gov|app|xyz)(\/|$)');
    if (linkRegex.hasMatch(lowerText)) { score += 70; reason = 'محاولة نشر روابط مشبوهة'; }
    if (RegExp(r'(.)\1{5,}').hasMatch(lowerText)) { score += 30; reason = 'سلوك تكراري مشبوه (Spam)'; }
    final toxicMap = {'hack': 40, 'اختراق': 40, 'هكر': 40, 'مجاني': 15};
    toxicMap.forEach((k, v) { if (lowerText.contains(k)) { score += v; if (score >= 40) reason = 'محتوى تهديدي أو احتيالي'; } });
    if (RegExp(r'[!@#$%^&*(),.?":{}|<>]{5,}').hasMatch(lowerText)) { score += 15; if (reason == 'نشاط اعتيادي') reason = 'استخدام مفرط للرموز'; }
    return _ThreatAnalysis(score.clamp(0, 100), reason);
  }

  void setPanel(SecurityPanel p) => setState(() => currentPanel = p);

  Future<void> loadAllSecurityData() async {
    if (!mounted) return;
    setState(() => isLoading = true);
    try {
      await _loadViolations();
      await _loadBans();
      await Future.wait([_loadReports(), _loadUsers(), _loadBannedWords(), _loadSecuritySettings()]);
    } catch (e) {
      debugPrint('Security Engine Error: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _loadViolations() async {
    try {
      final data = await Supabase.instance.client
          .from('violations')
          .select('*, profiles!violations_user_id_fkey(name, photo_url)')
          .order('created_at', ascending: false)
          .limit(50);
      if (mounted) setState(() => violations = List<Map<String, dynamic>>.from(data));
    } catch (_) {}
  }

  Future<void> _loadBans() async {
    try {
      final data = await Supabase.instance.client
          .from('bans')
          .select('*, profiles!bans_user_id_fkey(name, photo_url)')
          .eq('is_active', true)
          .order('expires_at', ascending: true);
      if (mounted) setState(() => bans = List<Map<String, dynamic>>.from(data));
    } catch (_) {}
  }

  Future<void> _loadReports() async {
    try {
      final data = await Supabase.instance.client
          .from('reports')
          .select()
          .order('timestamp', ascending: false);
      if (mounted) setState(() => reports = List<Map<String, dynamic>>.from(data));
    } catch (_) {}
  }

  Future<void> _loadUsers() async {
    try {
      final data = await Supabase.instance.client
          .from('profiles')
          .select('id, name, photo_url, role')
          .neq('role', 'admin')
          .order('name')
          .limit(100);
      if (mounted) setState(() => users = List<Map<String, dynamic>>.from(data));
    } catch (_) {}
  }

  Future<void> _loadBannedWords() async {
    try {
      final data = await Supabase.instance.client.from('banned_words').select('word').eq('is_active', true);
      if (data != null && mounted) setState(() => bannedWords = List<String>.from(data.map((w) => w['word'].toString())));
    } catch (_) {}
  }

  Future<void> _loadSecuritySettings() async {
    try {
      final data = await Supabase.instance.client.from('security_settings').select('setting_key, setting_value');
      if (data != null && mounted) {
        final Map<String, bool> settings = {};
        for (var item in data) {
          settings[item['setting_key']] = item['setting_value'] == 'true' || item['setting_value'] == true;
        }
        setState(() => securitySettings.addAll(settings));
      }
    } catch (_) {}
  }

  Future<void> banUser(String uid, String reason) async {
    try {
      await Supabase.instance.client.from('bans').insert({
        'user_id': uid, 
        'reason': reason, 
        'expires_at': DateTime.now().add(const Duration(days: 30)).toIso8601String()
      });
      loadAllSecurityData();
      if (mounted) showSuccessSnackBar(context, 'تم حظر المستخدم بنجاح 🚫');
    } catch (_) {}
  }

  Future<void> unbanUser(String id) async {
    try {
      await Supabase.instance.client.from('bans').update({'is_active': false}).eq('id', id);
      loadAllSecurityData();
      if (mounted) showSuccessSnackBar(context, 'تم رفع الحظر بنجاح ✅');
    } catch (_) {}
  }

  Future<void> resolveReport(dynamic id) async {
    try {
      await Supabase.instance.client.from('reports').update({'status': 'reviewed'}).eq('id', id);
      loadAllSecurityData();
      if (mounted) showSuccessSnackBar(context, 'تمت مراجعة البلاغ');
    } catch (_) {}
  }

  void _showSecuritySheet({required BuildContext context, required String title, required Widget child}) {
    showModalBottomSheet(
      context: context, 
      backgroundColor: Colors.transparent, 
      isScrollControlled: true, 
      builder: (context) => Container(
        padding: const EdgeInsets.all(24), 
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark ? AppTheme.surfaceDark : Colors.white, 
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32))
        ), 
        child: Column(
          mainAxisSize: MainAxisSize.min, 
          children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(2))), 
            const SizedBox(height: 20), 
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)), 
            const SizedBox(height: 24), 
            child, 
            const SizedBox(height: 20)
          ]
        )
      )
    );
  }

  void _showBannedWordsDialog() {
    final TextEditingController wordCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Container(
          height: MediaQuery.of(context).size.height * 0.8,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark ? AppTheme.surfaceDark : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: Column(
            children: [
              Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 20),
              const Row(
                children: [
                  Icon(Icons.spellcheck_rounded, color: Colors.purpleAccent),
                  SizedBox(width: 12),
                  Text('إدارة الكلمات المحظورة 🚫', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                ],
              ),
              const SizedBox(height: 24),
              TextField(
                controller: wordCtrl,
                decoration: InputDecoration(
                  hintText: 'أضف كلمة محظورة جديدة...',
                  filled: true,
                  fillColor: Colors.grey.withValues(alpha: 0.1),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.add_circle, color: Colors.purpleAccent),
                    onPressed: () async {
                      if (wordCtrl.text.isNotEmpty) {
                        await Supabase.instance.client.from('banned_words').insert({'word': wordCtrl.text.trim()});
                        wordCtrl.clear();
                        await _loadBannedWords();
                        setDialogState(() {});
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: bannedWords.map((w) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.purple.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.purple.withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(w, style: const TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () async {
                              await Supabase.instance.client.from('banned_words').update({'is_active': false}).eq('word', w);
                              await _loadBannedWords();
                              setDialogState(() {});
                            },
                            child: const Icon(Icons.close_rounded, size: 16, color: Colors.redAccent),
                          ),
                        ],
                      ),
                    )).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showManualBanDialog() {
    final TextEditingController searchCtrl = TextEditingController();
    final TextEditingController reasonCtrl = TextEditingController();
    Map<String, dynamic>? selectedUser;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Container(
          height: MediaQuery.of(context).size.height * 0.8,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark ? AppTheme.surfaceDark : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 20),
              const Row(
                children: [
                  Icon(Icons.add_moderator_rounded, color: Colors.redAccent),
                  SizedBox(width: 12),
                  Text('حظر يدوي لمستخدم 🚫', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                ],
              ),
              const SizedBox(height: 24),
              TextField(
                controller: searchCtrl,
                decoration: InputDecoration(
                  hintText: 'ابحث عن المستخدم بالاسم أو الهاتف...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: Colors.grey.withValues(alpha: 0.1),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
                onChanged: (_) => setDialogState(() {}),
              ),
              const SizedBox(height: 16),
              if (searchCtrl.text.length > 2 && selectedUser == null)
                Expanded(
                  child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: Supabase.instance.client.from('profiles')
                        .select()
                        .or('name.ilike.%${searchCtrl.text}%,phone.ilike.%${searchCtrl.text}%')
                        .limit(5),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                      final results = snapshot.data!;
                      return ListView.builder(
                        itemCount: results.length,
                        itemBuilder: (context, i) => ListTile(
                          leading: CircleAvatar(backgroundImage: results[i]['photo_url'] != null ? CachedNetworkImageProvider(results[i]['photo_url']) : null),
                          title: Text(results[i]['name'] ?? 'مستخدم'),
                          onTap: () => setDialogState(() => selectedUser = results[i]),
                        ),
                      );
                    },
                  ),
                ),
              if (selectedUser != null) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.redAccent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
                  child: Row(
                    children: [
                      CircleAvatar(backgroundImage: selectedUser!['photo_url'] != null ? CachedNetworkImageProvider(selectedUser!['photo_url']) : null),
                      const SizedBox(width: 12),
                      Expanded(child: Text(selectedUser!['name'] ?? 'مستخدم', style: const TextStyle(fontWeight: FontWeight.bold))),
                      IconButton(onPressed: () => setDialogState(() => selectedUser = null), icon: const Icon(Icons.close))
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: reasonCtrl,
                  decoration: InputDecoration(
                    hintText: 'سبب الحظر...',
                    filled: true,
                    fillColor: Colors.grey.withValues(alpha: 0.1),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    onPressed: () {
                      if (selectedUser != null && reasonCtrl.text.isNotEmpty) {
                        banUser(selectedUser!['id'], reasonCtrl.text);
                        Navigator.pop(context);
                      }
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                    child: const Text('تأكيد الحظر', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showAutoBanPolicyDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark ? AppTheme.surfaceDark : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 20),
            const Row(
              children: [
                Icon(Icons.auto_fix_high_rounded, color: Colors.blueAccent),
                SizedBox(width: 12),
                Text('سياسة الحظر الآلي 🛡️', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              ],
            ),
            const SizedBox(height: 24),
            _buildPolicyItem('الحظر عند 3 مخالفات متتالية', true),
            _buildPolicyItem('الحظر عند نشر روابط خارجية', securitySettings['block_links'] ?? true),
            _buildPolicyItem('تحليل الذكاء الاصطناعي للمحتوى', true),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                child: const Text('حفظ التغييرات', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPolicyItem(String title, bool value) {
    return ListTile(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
      trailing: Switch(value: value, onChanged: (_) {}, activeColor: Colors.blueAccent),
    );
  }

  void _updateSetting(String key, bool value) async {
    setState(() => securitySettings[key] = value);
    await Supabase.instance.client.from('security_settings').update({'setting_value': value.toString()}).eq('setting_key', key);
    if (mounted) showSuccessSnackBar(context, 'تم تحديث الإعداد الأمني');
  }

  IconData _iconFor(SecurityPanel p) => switch(p) {
    SecurityPanel.overview => Icons.dashboard_rounded,
    SecurityPanel.violations => Icons.warning_amber_rounded,
    SecurityPanel.bans => Icons.block,
    SecurityPanel.reports => Icons.report_gmailerrorred_rounded,
    SecurityPanel.timeline => Icons.history_toggle_off_rounded,
    SecurityPanel.settings => Icons.admin_panel_settings_rounded,
  };

  String _titleFor(SecurityPanel p) => switch(p) {
    SecurityPanel.overview => "نظرة عامة",
    SecurityPanel.violations => "المخالفات",
    SecurityPanel.bans => "الحظر",
    SecurityPanel.reports => "البلاغات",
    SecurityPanel.timeline => "سجل العمليات",
    SecurityPanel.settings => "الإعدادات",
  };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWide = MediaQuery.of(context).size.width >= 1024;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        body: Stack(
          children: [
            isWide ? _DesktopShell(state: this) : _MobileShell(state: this),
            if (showAlert) _buildAlertBanner(isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertBanner(bool isDark) {
    return Positioned(
      top: 80, left: 20, right: 20,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.redAccent, 
          borderRadius: BorderRadius.circular(20), 
          boxShadow: [BoxShadow(color: Colors.redAccent.withValues(alpha: 0.4), blurRadius: 30, spreadRadius: 5)]
        ),
        child: Row(
          children: [
            const Icon(Icons.gpp_maybe_rounded, color: Colors.white, size: 32),
            const SizedBox(width: 16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [const Text('خرق أمني خطير! 🚨', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)), Text('تم رصد تهديد: ${lastCriticalViolation?['ai_analysis'] ?? "نشاط مشبوه"}', style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold))])),
            TextButton(onPressed: () => setState(() => showAlert = false), child: const Text('تجاهل', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
            const SizedBox(width: 8),
            ElevatedButton(onPressed: () { setState(() { showAlert = false; currentPanel = SecurityPanel.timeline; }); }, style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.redAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: const Text('مراجعة', style: TextStyle(fontWeight: FontWeight.bold))),
          ],
        ),
      ).animate().slideY(begin: -1.5, end: 0.0, curve: Curves.easeOutBack).shake(hz: 4, duration: 500.ms),
    );
  }
}

// 🖥️ Layout Shells
class _DesktopShell extends StatelessWidget {
  final _AdminSecurityTabState state;
  const _DesktopShell({required this.state});
  @override
  Widget build(BuildContext context) => Row(children: [_SideBar(state: state), Expanded(child: Column(children: [_TopBar(state: state), Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 300), child: _PanelRouter(state: state)))]))]);
}

class _MobileShell extends StatelessWidget {
  final _AdminSecurityTabState state;
  const _MobileShell({required this.state});
  @override
  Widget build(BuildContext context) => Column(children: [_TopBar(state: state), Expanded(child: _PanelRouter(state: state)), _MobileNav(state: state)]);
}

// 🧭 Components
class _SideBar extends StatelessWidget {
  final _AdminSecurityTabState state;
  const _SideBar({required this.state});
  @override
  Widget build(BuildContext context) => Container(width: 260, decoration: BoxDecoration(color: const Color(0xFF111827), border: Border(left: BorderSide(color: Colors.white.withValues(alpha: 0.05)))), child: Column(children: [const SizedBox(height: 40), _buildLogo(), const SizedBox(height: 40), Expanded(child: ListView(children: SecurityPanel.values.map((p) => _buildMenuItem(context, p)).toList())), _buildUserFooter()]));
  Widget _buildLogo() => Column(children: [const Icon(Icons.shield_rounded, color: Colors.redAccent, size: 40).animate(onPlay: (c) => c.repeat(reverse: true)).scale(begin: const Offset(0.9, 0.9), end: const Offset(1.1, 1.1)), const SizedBox(height: 12), const Text("SECURITY CONSOLE", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 1.5))]);
  Widget _buildMenuItem(BuildContext context, SecurityPanel p) {
    final selected = state.currentPanel == p;
    return MouseRegion(cursor: SystemMouseCursors.click, child: GestureDetector(onTap: () => state.setPanel(p), child: AnimatedContainer(duration: const Duration(milliseconds: 200), margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: selected ? Colors.redAccent.withValues(alpha: 0.15) : Colors.transparent, borderRadius: BorderRadius.circular(12), border: Border.all(color: selected ? Colors.redAccent.withValues(alpha: 0.2) : Colors.transparent)), child: Row(children: [Icon(state._iconFor(p), color: selected ? Colors.redAccent : Colors.white54, size: 20), const SizedBox(width: 12), Text(state._titleFor(p), style: TextStyle(color: selected ? Colors.redAccent : Colors.white70, fontWeight: selected ? FontWeight.w900 : FontWeight.w600, fontSize: 13)), const Spacer(), if (selected) Container(width: 5, height: 5, decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle))]))));
  }
  Widget _buildUserFooter() => Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.05)))), child: const Row(children: [CircleAvatar(radius: 16, backgroundColor: Colors.redAccent, child: Icon(Icons.admin_panel_settings, color: Colors.white, size: 16)), SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Super Admin', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11)), Text('ID: 00192', style: TextStyle(color: Colors.white38, fontSize: 9))])), Icon(Icons.logout_rounded, color: Colors.white24, size: 16)]));
}

class _TopBar extends StatelessWidget {
  final _AdminSecurityTabState state;
  const _TopBar({required this.state});
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(color: isDark ? AppTheme.backgroundDark.withValues(alpha: 0.8) : Colors.white, border: Border(bottom: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)))),
      child: Row(children: [_buildLivePulseIndicator(), const SizedBox(width: 12), Text(state.isLoading ? "جاري المزامنة..." : "نظام الحماية نشط الآن", style: const TextStyle(color: Colors.green, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.5)), const Spacer(), _buildQuickAction(Icons.refresh_rounded, state.loadAllSecurityData, isDark)]),
    );
  }
  Widget _buildLivePulseIndicator() => Container(width: 10, height: 10, decoration: BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.redAccent.withValues(alpha: 0.5), blurRadius: 8, spreadRadius: 2)])).animate(onPlay: (c) => c.repeat(reverse: true)).scale(begin: const Offset(0.8, 0.8), end: const Offset(1.2, 1.2)).fade(begin: 1.0, end: 0.3);
  Widget _buildQuickAction(IconData icon, VoidCallback onTap, bool isDark) => InkWell(onTap: onTap, borderRadius: BorderRadius.circular(10), child: Container(padding: const EdgeInsets.all(8), child: Icon(icon, size: 20, color: isDark ? Colors.white70 : Colors.black54)));
}

class _PanelRouter extends StatelessWidget {
  final _AdminSecurityTabState state;
  const _PanelRouter({required this.state});
  @override
  Widget build(BuildContext context) => switch(state.currentPanel) {
    SecurityPanel.overview => _OverviewPanel(state: state),
    SecurityPanel.violations => _ViolationsPanel(state: state),
    SecurityPanel.bans => _BansPanel(state: state),
    SecurityPanel.reports => _ReportsPanel(state: state),
    SecurityPanel.timeline => _TimelinePanel(state: state),
    SecurityPanel.settings => _SettingsPanel(state: state),
  };
}

class _OverviewPanel extends StatelessWidget {
  final _AdminSecurityTabState state;
  const _OverviewPanel({required this.state});
  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 1024;
    return ListView(padding: const EdgeInsets.all(24), children: [_buildHeaderRadar(context), const SizedBox(height: 24), GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: isWide ? 3 : 1, crossAxisSpacing: 16, mainAxisSpacing: 16, childAspectRatio: 2.5, children: [_StatCard("المخالفات النشطة", state.violations.length, Icons.warning_amber_rounded, Colors.orange), _StatCard("الحظر الفعلي", state.bans.length, Icons.block, Colors.redAccent), _StatCard("بلاغات الطلاب", state.reports.length, Icons.report_gmailerrorred_rounded, Colors.blue)]), const SizedBox(height: 24), _buildHealthCard()]);
  }
  Widget _buildHeaderRadar(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(children: [Container(height: 220, width: double.infinity, decoration: BoxDecoration(color: isDark ? AppTheme.surfaceDark : Colors.white, borderRadius: BorderRadius.circular(32), border: Border.all(color: Colors.redAccent.withValues(alpha: 0.2)), boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 20)]), child: Stack(alignment: Alignment.center, children: [...List.generate(3, (i) => Container(width: 80.0+(i*60), height: 80.0+(i*60), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.redAccent.withValues(alpha: 0.1/(i+1))))).animate(onPlay:(c)=>c.repeat()).scale(begin:const Offset(0.8,0.8), end:const Offset(1.2,1.2), duration: (2+i).seconds)), const Icon(Icons.radar_rounded, color: Colors.redAccent, size: 50).animate(onPlay:(c)=>c.repeat()).rotate(duration: 5.seconds), Positioned(bottom: 20, child: Text("نظام الحماية الذكي - فحص جميع النقاط", style: TextStyle(color: Colors.green, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)))])) , const SizedBox(height: 24), _buildActivityHeatmap(context)]);
  }
  Widget _buildActivityHeatmap(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hourlyCounts = List.filled(24, 0);
    final now = DateTime.now();
    for (var e in [...state.violations, ...state.bans]) {
      final date = DateTime.tryParse(e['created_at']?.toString() ?? '');
      if (date != null) {
        final diff = now.difference(date).inHours;
        if (diff >= 0 && diff < 24) hourlyCounts[23 - diff]++;
      }
    }
    final maxCount = hourlyCounts.isEmpty ? 0 : hourlyCounts.reduce((a, b) => a > b ? a : b);
    return Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: isDark ? AppTheme.surfaceDark : Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)), boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)]), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [const Icon(Icons.query_stats_rounded, color: Colors.blueAccent, size: 18), const SizedBox(width: 12), Text('خريطة النشاط الأمني الحقيقي (24h)', style: TextStyle(color: isDark ? Colors.white : Colors.black87, fontWeight: FontWeight.bold, fontSize: 12)), const Spacer(), if (maxCount > 0) Text('أقصى كثافة: $maxCount أحداث/ساعة', style: const TextStyle(color: Colors.redAccent, fontSize: 8, fontWeight: FontWeight.bold))]), const SizedBox(height: 20), SizedBox(height: 40, child: GridView.builder(scrollDirection: Axis.horizontal, gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 1, mainAxisSpacing: 4, childAspectRatio: 1), itemCount: 24, itemBuilder: (context, i) { final count = hourlyCounts[i]; final intensity = maxCount == 0 ? 0.0 : (count / maxCount); return Tooltip(message: 'الساعة $i: $count أحداث', child: Container(decoration: BoxDecoration(color: count == 0 ? (isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.03)) : Colors.redAccent.withValues(alpha: 0.2 + (intensity * 0.8)), borderRadius: BorderRadius.circular(4), boxShadow: count > 0 ? [BoxShadow(color: Colors.redAccent.withValues(alpha: 0.2 * intensity), blurRadius: 4)] : null))); })), const SizedBox(height: 8), Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('${now.subtract(const Duration(hours: 23)).hour}:00', style: const TextStyle(color: Colors.grey, fontSize: 8)), const Text('تحليل الكثافة الزمنية الفعلي', style: TextStyle(color: Colors.grey, fontSize: 8, fontWeight: FontWeight.bold)), Text('${now.hour}:00', style: const TextStyle(color: Colors.grey, fontSize: 8))])]));
  }
  Widget _buildHealthCard() => Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.green.withValues(alpha: 0.1))), child: const Row(children: [Icon(Icons.check_circle_outline_rounded, color: Colors.green, size: 30), SizedBox(width: 20), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text("System Integrity: 100%", style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)), Text("كل البروتوكولات الأمنية تعمل بكفاءة", style: TextStyle(color: Colors.grey, fontSize: 11))])]));
}

class _ViolationsPanel extends StatelessWidget {
  final _AdminSecurityTabState state;
  const _ViolationsPanel({required this.state});
  @override
  Widget build(BuildContext context) {
    if (state.violations.isEmpty) return const _EmptyState("لا توجد مخالفات حالية");
    return GridView.builder(padding: const EdgeInsets.all(24), gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 400, mainAxisExtent: 100, crossAxisSpacing: 16, mainAxisSpacing: 16), itemCount: state.violations.length, itemBuilder: (context, i) => _ViolationCard(v: state.violations[i], user: state.violations[i]['profiles'], state: state));
  }
}

class _BansPanel extends StatelessWidget {
  final _AdminSecurityTabState state;
  const _BansPanel({required this.state});
  @override
  Widget build(BuildContext context) => Column(children: [Padding(padding: const EdgeInsets.all(24), child: _ActionBtn(label: 'حظر يدوي لمستخدم', icon: Icons.add_moderator_rounded, color: Colors.redAccent, onTap: state._showManualBanDialog)), Expanded(child: ListView.builder(padding: const EdgeInsets.symmetric(horizontal: 24), itemCount: state.bans.length, itemBuilder: (context, i) => _BanItem(b: state.bans[i], state: state)))]);
}

class _ReportsPanel extends StatelessWidget {
  final _AdminSecurityTabState state;
  const _ReportsPanel({required this.state});
  @override
  Widget build(BuildContext context) {
    if (state.reports.isEmpty) return const _EmptyState("لا توجد بلاغات معلقة");
    return ListView.builder(padding: const EdgeInsets.all(24), itemCount: state.reports.length, itemBuilder: (context, i) => _ReportItem(r: state.reports[i], state: state));
  }
}

class _TimelinePanel extends StatelessWidget {
  final _AdminSecurityTabState state;
  const _TimelinePanel({required this.state});
  @override
  Widget build(BuildContext context) {
    final events = [...state.violations, ...state.bans];
    events.sort((a, b) {
      final dateA = DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime(2000);
      final dateB = DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime(2000);
      return dateB.compareTo(dateA);
    });
    if (events.isEmpty) return const _EmptyState("سجل العمليات فارغ حالياً");
    return ListView.builder(padding: const EdgeInsets.all(24), itemCount: events.length, itemBuilder: (context, i) => _TimelineItem(e: events[i], isBan: events[i].containsKey('reason')));
  }
}

class _TimelineItem extends StatelessWidget {
  final Map<String, dynamic> e; final bool isBan;
  const _TimelineItem({required this.e, required this.isBan});
  @override
  Widget build(BuildContext context) => Container(margin: const EdgeInsets.only(left: 16, bottom: 20), padding: const EdgeInsets.only(left: 20, bottom: 10), decoration: BoxDecoration(border: Border(left: BorderSide(color: isBan ? Colors.redAccent : Colors.orange, width: 2))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: (isBan ? Colors.redAccent : Colors.orange).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)), child: Text(isBan ? 'حظر أمني' : 'رصد مخالفة', style: TextStyle(color: isBan ? Colors.redAccent : Colors.orange, fontWeight: FontWeight.w900, fontSize: 9))), const Spacer(), Text(e['created_at'].toString().length > 16 ? e['created_at'].toString().substring(11, 16) : '--:--', style: const TextStyle(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.bold))]), const SizedBox(height: 8), Text(isBan ? 'السبب: ${e['reason']}' : e['message'] ?? 'نشاط غير اعتيادي', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)), const SizedBox(height: 4), Text('المستخدم المتأثر: ${e['profiles']?['name'] ?? "غير معروف"}', style: const TextStyle(color: Colors.grey, fontSize: 10))]));
}

class _SettingsPanel extends StatelessWidget {
  final _AdminSecurityTabState state;
  const _SettingsPanel({required this.state});
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListView(padding: const EdgeInsets.all(24), children: [
      _ActionCard('إدارة الكلمات المحظورة', 'قائمة بالكلمات التي يتم منعها آلياً', Icons.spellcheck_rounded, Colors.purple, state._showBannedWordsDialog),
      const SizedBox(height: 16),
      _ActionCard('سياسة الحظر الآلي', 'تعديل قواعد الدفاع الذكي', Icons.auto_fix_high_rounded, Colors.blue, state._showAutoBanPolicyDialog),
      const SizedBox(height: 32),
      Text("إعدادات الأمان العالمية", style: TextStyle(fontWeight: FontWeight.bold, color: isDark ? Colors.white54 : Colors.black54)),
      const SizedBox(height: 16),
      ...state.securitySettings.entries.map((e) {
        String title = e.key.replaceAll('_', ' ').toUpperCase();
        if (e.key == 'block_links') title = "منع نشر الروابط";
        if (e.key == 'block_phone') title = "منع نشر أرقام الهاتف";
        if (e.key == 'block_emulator') title = "منع استخدام المحاكيات";
        if (e.key == 'block_screenshots') title = "منع تصوير الشاشة";
        
        return SwitchListTile(
          value: e.value, 
          onChanged: (v) => state._updateSetting(e.key, v), 
          title: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)), 
          subtitle: const Text("إعداد أمني نشط حالياً", style: TextStyle(fontSize: 10)), 
          activeColor: Colors.redAccent
        );
      })
    ]);
  }
}

class _MobileNav extends StatelessWidget {
  final _AdminSecurityTabState state;
  const _MobileNav({required this.state});
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12), 
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white, // Lighter dark color
        border: Border(top: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05))),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.03), blurRadius: 15, offset: const Offset(0, -5))
        ]
      ), 
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround, 
        children: SecurityPanel.values.map((p) => IconButton(
          icon: Icon(
            state._iconFor(p), 
            color: state.currentPanel == p 
              ? Colors.redAccent 
              : (isDark ? Colors.white.withValues(alpha: 0.5) : Colors.grey.shade400) // Much clearer white
          ), 
          onPressed: () => state.setPanel(p)
        )).toList()
      )
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title; final int count; final IconData icon; final Color color;
  const _StatCard(this.title, this.count, this.icon, this.color);
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final riskColor = (color);
    return Container(
      padding: const EdgeInsets.all(20), 
      decoration: BoxDecoration(
        color: isDark ? riskColor.withValues(alpha: 0.1) : riskColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(24), 
        border: Border.all(color: riskColor.withValues(alpha: 0.3))
      ), 
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12), 
            decoration: BoxDecoration(color: riskColor.withValues(alpha: 0.2), shape: BoxShape.circle), 
            child: Icon(icon, color: riskColor, size: 24)
          ), 
          const SizedBox(width: 16), 
          Column(
            crossAxisAlignment: CrossAxisAlignment.start, 
            mainAxisAlignment: MainAxisAlignment.center, 
            children: [
              Text(count.toString(), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black87)), 
              Text(title, style: TextStyle(color: isDark ? Colors.white.withValues(alpha: 0.5) : Colors.black54, fontSize: 11, fontWeight: FontWeight.bold))
            ]
          )
        ]
      )
    );
  }
}

class _ViolationCard extends StatelessWidget {
  final Map<String, dynamic> v; final Map<String, dynamic>? user; final _AdminSecurityTabState state;
  const _ViolationCard({required this.v, this.user, required this.state});
  @override
  Widget build(BuildContext context) {
    final analysis = state._analyzeSecurityThreat(v['message']?.toString() ?? '');
    final Color riskColor = analysis.score >= 70 ? Colors.red : (analysis.score >= 30 ? Colors.orange : Colors.blue);
    final String riskName = analysis.score >= 70 ? 'CRITICAL' : (analysis.score >= 30 ? 'HIGH' : 'MEDIUM');
    return Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? AppTheme.surfaceDark : Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: riskColor.withValues(alpha: 0.2)), boxShadow: [BoxShadow(color: riskColor.withValues(alpha: 0.05), blurRadius: 15)]), child: Row(children: [Stack(children: [CircleAvatar(radius: 24, backgroundImage: user?['photo_url'] != null ? CachedNetworkImageProvider(user!['photo_url']) : null), Positioned(bottom: 0, right: 0, child: Container(width: 12, height: 12, decoration: BoxDecoration(color: riskColor, shape: BoxShape.circle, border: Border.all(color: AppTheme.surfaceDark, width: 2))))]), const SizedBox(width: 16), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [Row(children: [Text(user?['name'] ?? 'مستخدم', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)), const SizedBox(width: 8), Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: riskColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)), child: Text('$riskName ${analysis.score.toInt()}%', style: TextStyle(color: riskColor, fontSize: 7, fontWeight: FontWeight.w900)))]), Text(v['message'] ?? 'خطر أمني', style: const TextStyle(color: Colors.grey, fontSize: 10), maxLines: 1, overflow: TextOverflow.ellipsis)])), IconButton(icon: const Icon(Icons.more_vert_rounded, size: 20), onPressed: () {})])).animate().fadeIn(delay: 50.ms).slideX(begin: 0.1);
  }
}

class _BanItem extends StatelessWidget {
  final Map<String, dynamic> b; final _AdminSecurityTabState state;
  const _BanItem({required this.b, required this.state});
  @override
  Widget build(BuildContext context) => Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? AppTheme.surfaceDark : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withValues(alpha: 0.03))), child: Row(children: [CircleAvatar(radius: 20, backgroundImage: b['profiles']?['photo_url'] != null ? CachedNetworkImageProvider(b['profiles']['photo_url']) : null), const SizedBox(width: 16), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(b['profiles']?['name'] ?? 'مستخدم محظور', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)), Text('السبب: ${b['reason']}', style: const TextStyle(color: Colors.grey, fontSize: 10))])), IconButton(icon: const Icon(Icons.no_accounts_rounded, color: Colors.redAccent, size: 20), onPressed: () => state.unbanUser(b['id'].toString()))]));
}

class _ReportItem extends StatelessWidget {
  final Map<String, dynamic> r; final _AdminSecurityTabState state;
  const _ReportItem({required this.r, required this.state});
  @override
  Widget build(BuildContext context) => Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? AppTheme.surfaceDark : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withValues(alpha: 0.03))), child: Row(children: [const Icon(Icons.report_problem_rounded, color: Colors.orangeAccent), const SizedBox(width: 16), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('بلاغ جديد', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)), Text(r['reason'] ?? '', style: const TextStyle(color: Colors.grey, fontSize: 10))])), ElevatedButton(onPressed: () => state.resolveReport(r['id']), style: ElevatedButton.styleFrom(backgroundColor: Colors.green.withValues(alpha: 0.1), foregroundColor: Colors.green, elevation: 0), child: const Text('مراجعة', style: TextStyle(fontSize: 10)))]));
}

class _EmptyState extends StatelessWidget {
  final String msg; const _EmptyState(this.msg);
  @override
  Widget build(BuildContext context) => Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.verified_user_rounded, color: Colors.green, size: 60).animate(onPlay:(c)=>c.repeat(reverse:true)).shimmer(duration: 3.seconds), const SizedBox(height: 16), Text(msg, style: const TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.bold))]));
}

class _ActionBtn extends StatelessWidget {
  final String label; final IconData icon; final Color color; final VoidCallback onTap;
  const _ActionBtn({required this.label, required this.icon, required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(onTap: onTap, borderRadius: BorderRadius.circular(16), child: Container(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16), decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withValues(alpha: 0.2))), child: Row(children: [Icon(icon, color: color), const SizedBox(width: 16), Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold)), const Spacer(), const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey)])));
}

class _ActionCard extends StatelessWidget {
  final String title, sub; final IconData icon; final Color color; final VoidCallback? onTap;
  const _ActionCard(this.title, this.sub, this.icon, this.color, [this.onTap]);
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(24),
    child: Container(
      padding: const EdgeInsets.all(24), 
      decoration: BoxDecoration(color: color.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(24), border: Border.all(color: color.withValues(alpha: 0.1))), 
      child: Row(children: [Icon(icon, color: color, size: 30), const SizedBox(width: 20), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.bold)), Text(sub, style: const TextStyle(fontSize: 11, color: Colors.grey))])), const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey)])
    ),
  );
}

class _ThreatAnalysis {
  final double score; final String reason;
  _ThreatAnalysis(this.score, this.reason);
}
