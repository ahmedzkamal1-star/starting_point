import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

class CommunitySettingsScreen extends StatefulWidget {
  final String communityId;
  final String communityName;
  final bool isAdmin;

  const CommunitySettingsScreen({
    super.key,
    required this.communityId,
    required this.communityName,
    required this.isAdmin,
  });

  @override
  State<CommunitySettingsScreen> createState() => _CommunitySettingsScreenState();
}

class _CommunitySettingsScreenState extends State<CommunitySettingsScreen> {
  final _supabase = Supabase.instance.client;
  Map<String, dynamic>? _settings;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final dynamic response = await _supabase
          .from('community_settings')
          .select()
          .eq('community_id', widget.communityId)
          .maybeSingle();
      
      if (!mounted) return;
      setState(() {
        _settings = (response as Map<String, dynamic>?) ?? {};
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading settings: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateSetting(String key, dynamic value) async {
    if (!widget.isAdmin) return;
    
    try {
      await _supabase
          .from('community_settings')
          .upsert({
            'community_id': widget.communityId,
            key: value,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          }, onConflict: 'community_id');
      
      if (!mounted) return;
      setState(() => _settings?[key] = value);
      showSuccessSnackBar(context, 'تم حفظ التعديل بنجاح ✅');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل التحديث: $e');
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
          title: Text('إعدادات ${widget.communityName}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          elevation: 0,
          backgroundColor: isDark ? AppTheme.surfaceDark : Colors.white,
          centerTitle: true,
        ),
        body: _isLoading 
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildSectionHeader('💬 إعدادات الرسائل والمحتوى', isDark),
                _buildSettingsCard([
                  _buildSwitchTile(
                    'من يمكنه الإرسال؟', 
                    'تفعيل وضع الإرسال للمشرفين فقط',
                    _settings?['who_can_send'] == 'admins_only',
                    (val) => _updateSetting('who_can_send', val ? 'admins_only' : 'all'),
                    Icons.admin_panel_settings_rounded,
                    Colors.orange,
                  ),
                  _buildSwitchTile(
                    'تقييد الروابط', 
                    'منع الأعضاء من إرسال روابط خارجية',
                    _settings?['restrict_links'] ?? false,
                    (val) => _updateSetting('restrict_links', val),
                    Icons.link_off_rounded,
                    AppTheme.primaryColor,
                  ),
                  _buildSwitchTile(
                    'تقييد الملفات', 
                    'منع إرسال الملفات والـ PDF',
                    _settings?['restrict_files'] ?? false,
                    (val) => _updateSetting('restrict_files', val),
                    Icons.file_present_rounded,
                    Colors.purple,
                  ),
                ], isDark),

                const SizedBox(height: 24),
                _buildSectionHeader('📜 قوانين المجتمع', isDark),
                _buildSettingsCard([
                  _buildSwitchTile(
                    'تفعيل القوانين', 
                    'إظهار القوانين عند الانضمام',
                    _settings?['rules_enabled'] ?? false,
                    (val) => _updateSetting('rules_enabled', val),
                    Icons.gavel_rounded,
                    Colors.redAccent,
                  ),
                  if (_settings?['rules_enabled'] == true)
                    _buildSettingsTile(
                      'نص القوانين 📜',
                      _settings?['rules_text'] ?? 'لم يتم تعيين قوانين بعد',
                      () => _showEditDialog('rules_text', 'تعديل قوانين المجتمع'),
                      Icons.description_rounded,
                      AppTheme.primaryColor,
                    ),
                ], isDark),

                const SizedBox(height: 24),
                _buildSectionHeader('✨ رسالة الترحيب', isDark),
                _buildSettingsCard([
                  _buildSettingsTile(
                    'نص الترحيب الآلي',
                    _settings?['welcome_message'] ?? 'لم يتم تعيين رسالة بعد',
                    () => _showEditDialog('welcome_message', 'تعديل رسالة الترحيب'),
                    Icons.waving_hand_rounded,
                    Colors.amber,
                  ),
                ], isDark),

                if (widget.isAdmin) ...[
                  const SizedBox(height: 40),
                  _buildDangerZone(isDark),
                ],
              ],
            ).animate().fadeIn(),
      ),
    );
  }

  Widget _buildSectionHeader(String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 12),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w900,
          color: isDark ? Colors.white70 : Colors.black54,
        ),
      ),
    );
  }

  Widget _buildSettingsCard(List<Widget> children, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 15, offset: const Offset(0, 4))],
      ),
      child: Column(children: children),
    );
  }

  Widget _buildSwitchTile(String title, String subtitle, bool value, Function(bool) onChanged, IconData icon, Color color) {
    return SwitchListTile(
      secondary: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      value: value,
      activeColor: AppTheme.primaryColor,
      onChanged: widget.isAdmin ? onChanged : null,
    );
  }

  Widget _buildSettingsTile(String title, String subtitle, VoidCallback onTap, IconData icon, Color color) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
      subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      trailing: const Icon(Icons.edit_note_rounded, color: AppTheme.primaryColor, size: 20),
      onTap: widget.isAdmin ? onTap : null,
    );
  }

  Widget _buildDangerZone(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.red.withValues(alpha: 0.1)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 20),
              const SizedBox(width: 8),
              const Text('منطقة الخطر ⚠️', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => _confirmDelete(),
            icon: const Icon(Icons.delete_forever_rounded, color: Colors.white),
            label: const Text('حذف هذا المجتمع نهائياً', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red, 
              minimumSize: const Size(double.infinity, 55),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }

  void _showEditDialog(String key, String title) {
    final controller = TextEditingController(text: _settings?[key]);
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
          content: TextField(
            controller: controller, 
            maxLines: 4, 
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.black.withValues(alpha: 0.05),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
              hintText: 'اكتب هنا...',
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء', style: TextStyle(color: Colors.grey))),
            ElevatedButton(
              onPressed: () {
                _updateSetting(key, controller.text);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              child: const Text('حفظ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: const Text('تأكيد الحذف النهائي 🗑️', style: TextStyle(fontWeight: FontWeight.w900)),
          content: const Text('هل أنت متأكد من حذف المجتمع؟ سيؤدي هذا لمسح كل الرسائل والأعضاء ولا يمكن التراجع عن هذا الإجراء أبداً!'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء', style: TextStyle(color: Colors.grey))),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true), 
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))), 
              child: const Text('نعم، حذف نهائياً', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );

    if (confirm == true) {
      try {
        await _supabase.from('chat_groups').delete().eq('id', widget.communityId);
        if (mounted) {
          Navigator.pop(context); // إغلاق الإعدادات
          Navigator.pop(context); // إغلاق الشات
          showSuccessSnackBar(context, 'تم حذف المجتمع بنجاح ✅');
        }
      } catch (e) {
        if (mounted) showErrorSnackBar(context, 'فشل الحذف: $e');
      }
    }
  }
}
