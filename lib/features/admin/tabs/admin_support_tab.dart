import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import 'package:one_pixel/core/services/community_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../../common/widgets/premium_loading.dart';
import 'package:one_pixel/core/models/user_role.dart';
import 'package:intl/intl.dart' as intl;
import 'package:one_pixel/core/services/admin_service.dart';
import '../screens/admin_complaints_screen.dart';

class AdminSupportTab extends ConsumerStatefulWidget {
  final Function(int)? onTabChange;
  const AdminSupportTab({super.key, this.onTabChange});

  @override
  ConsumerState<AdminSupportTab> createState() => _AdminSupportTabState();
}

class _AdminSupportTabState extends ConsumerState<AdminSupportTab> {
  String _whatsapp = "...";
  String _rechargeInstructions = "...";
  Map<String, dynamic> _paymentSettings = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchSettings();
  }

  Future<void> _fetchSettings() async {
    try {
      final res = await Supabase.instance.client.from('app_settings').select();
      for (final item in res) {
        if (item['key'] == 'support_whatsapp') _whatsapp = item['value'];
        if (item['key'] == 'recharge_instructions') _rechargeInstructions = item['value'];
        _paymentSettings[item['key']] = item['value'];
      }
    } catch (e) {
      debugPrint('Error fetching settings: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateSetting(String key, String value) async {
    context.showPremiumLoading(message: 'جاري الحفظ...');
    try {
      await Supabase.instance.client.from('app_settings').upsert({
        'key': key,
        'value': value,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      
      AdminService().logAction(
        action: 'تعديل إعدادات المنصة ⚙️',
        details: {'key': key, 'new_value': value},
      );
      
      await _fetchSettings();
      if (mounted) showSuccessSnackBar(context, 'تم الحفظ بنجاح! ✨');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل الحفظ: $e');
    } finally {
      if (mounted) context.hidePremiumLoading();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'مركز الدعم والمساعدة 🎧',
                    style: TextStyle(
                      fontSize: 28, 
                      fontWeight: FontWeight.w900, 
                      letterSpacing: -1,
                      color: isDark ? Colors.white : AppTheme.surfaceDark
                    ),
                  ).animate().fadeIn().slideX(begin: -0.2),
                  const SizedBox(height: 8),
                  Text(
                    'تواصل مع الطلاب، حل المشكلات التقنية، وإدارة طلبات المساعدة.',
                    style: TextStyle(color: isDark ? Colors.white70 : Colors.black54, fontSize: 14),
                  ).animate().fadeIn(delay: 100.ms),
                  const SizedBox(height: 32),
                  
                  _buildQuickActions(context, isDark),
                  const SizedBox(height: 40),
                  
                  Text(
                    'إعدادات التواصل ⚙️',
                    style: TextStyle(
                      fontSize: 18, 
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSettingsSection(context, isDark),
                ],
              ),
            ),
          ),
          
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }

  Widget _buildQuickActions(BuildContext context, bool isDark) {
    return Column(
      children: [
        _supportActionCard(
          context,
          title: 'الشكاوى والاقتراحات',
          subtitle: 'عرض الرسائل الواردة من الطلاب',
          icon: Icons.feedback_rounded,
          color: Colors.orange,
          onTap: () {
            Navigator.push(context, MaterialPageRoute(builder: (context) => const AdminComplaintsScreen()));
          },
          isDark: isDark,
        ),
      ],
    ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1);
  }

  Widget _supportActionCard(BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
       child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isDark ? AppTheme.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
          boxShadow: [
            if (!isDark) BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 15, offset: const Offset(0, 8)),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: Colors.grey[500])),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.grey[400]),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsSection(BuildContext context, bool isDark) {
     return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
        boxShadow: [
          if (!isDark) BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 15, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        children: [
          _buildSettingTile(
            'تحديث رقم الواتساب',
            _whatsapp,
            Icons.chat_rounded,
            Colors.green,
            () => _showUpdatePhoneDialog(context),
            isDark,
          ),
        ],
      ),
    );
  }

  Widget _buildSettingTile(String title, String sub, IconData icon, Color color, VoidCallback onTap, bool isDark) {
    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                Text(sub, style: TextStyle(fontSize: 11, color: Colors.grey[500]), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const Icon(Icons.edit_rounded, size: 18, color: Colors.grey),
        ],
      ),
    );
  }

  void _showUpdatePhoneDialog(BuildContext context) {
    final controller = TextEditingController(text: _whatsapp);
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('تحديث رقم الدعم'),
          content: TextField(
            controller: controller,
            decoration: InputDecoration(
              labelText: 'رقم الواتساب (بالصيغة الدولية)',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
              filled: true,
              fillColor: Theme.of(context).brightness == Brightness.dark ? Colors.white10 : Colors.grey[100],
            ),
            keyboardType: TextInputType.phone,
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء', style: TextStyle(color: Colors.grey))),
            ElevatedButton(
              onPressed: () {
                final val = controller.text.trim();
                if (val.isNotEmpty) {
                  Navigator.pop(ctx);
                  _updateSetting('support_whatsapp', val);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: const Text('حفظ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _showUpdateInstructionsDialog(BuildContext context) {
    final controller = TextEditingController(text: _rechargeInstructions);
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('تحديث تعليمات الشحن'),
          content: TextField(
            controller: controller,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: 'تعليمات الشحن اليدوي',
              hintText: 'اكتب التعليمات التي ستظهر للطالب...',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
              filled: true,
              fillColor: Theme.of(context).brightness == Brightness.dark ? Colors.white10 : Colors.grey[100],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء', style: TextStyle(color: Colors.grey))),
            ElevatedButton(
              onPressed: () {
                final val = controller.text.trim();
                if (val.isNotEmpty) {
                  Navigator.pop(ctx);
                  _updateSetting('recharge_instructions', val);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: const Text('حفظ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _showUpdateVodafoneDialog(BuildContext context) {
    final controller = TextEditingController(text: _paymentSettings['vodafone_cash']);
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('تحديث رقم فودافون كاش'),
          content: TextField(
            controller: controller,
            decoration: InputDecoration(
              labelText: 'الرقم (مثلاً: 01012345678)',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
              filled: true,
              fillColor: Theme.of(context).brightness == Brightness.dark ? Colors.white10 : Colors.grey[100],
            ),
            keyboardType: TextInputType.phone,
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء', style: TextStyle(color: Colors.grey))),
            ElevatedButton(
              onPressed: () {
                final val = controller.text.trim();
                if (val.isNotEmpty) {
                  Navigator.pop(ctx);
                  _updateSetting('vodafone_cash', val);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: const Text('حفظ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

