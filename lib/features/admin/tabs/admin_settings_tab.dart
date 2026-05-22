import 'dart:ui' as ui;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../screens/coupon_management_screen.dart';
import 'package:one_pixel/core/providers/theme_provider.dart';
import '../../auth/login_screen.dart';
import '../screens/admin_payment_setup_screen.dart';
import '../../auth/providers/auth_provider.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/services/backup_service.dart';
import 'package:one_pixel/core/services/certificate_service.dart';
import 'package:one_pixel/core/services/storage_service.dart';
import 'package:flutter_animate/flutter_animate.dart';

class AdminSettingsTab extends ConsumerStatefulWidget {
  const AdminSettingsTab({super.key});

  @override
  ConsumerState<AdminSettingsTab> createState() => _AdminSettingsTabState();
}

class _AdminSettingsTabState extends ConsumerState<AdminSettingsTab> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final ImagePicker _picker = ImagePicker();
  
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: isDark ? AppTheme.backgroundDark : Colors.white,
          elevation: 0,
          toolbarHeight: 90,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text('مركز تحكم المنصة ✨', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
              Text('الإعدادات العامة وإدارة النظام الأساسية', style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : Colors.grey)),
            ],
          ),
          centerTitle: true,
          actions: [
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          physics: const BouncingScrollPhysics(),
          children: [
            _buildAdminProfileHeader(context, isDark),
            const SizedBox(height: 24),
            _buildCategoryTile(
              context,
              icon: Icons.dashboard_customize_rounded,
              title: 'الإعدادات العامة والربط',
              subtitle: 'هوية المنصة، الشعار، والعمولات النظامية',
              color: Colors.blueAccent,
              onTap: () => _openGeneralSettings(context),
            ),
            _buildCategoryTile(
              context,
              icon: Icons.auto_awesome_rounded,
              title: 'المساعد الذكي (AI Assistant)',
              subtitle: 'ربط محرك Gemini وإدارة حدود الطلبات',
              color: Colors.purpleAccent,
              onTap: () => _openAISettings(context),
            ),
            _buildCategoryTile(
              context,
              icon: Icons.account_balance_wallet_rounded,
              title: 'المالية والقسائم الشرائية',
              subtitle: 'المحافظ، الكوبونات الحصرية، وأكواد الشحن',
              color: Colors.teal,
              onTap: () => _openFinancialSettings(context),
            ),
            _buildCategoryTile(
              context,
              icon: Icons.shield_moon_rounded,
              title: 'الأمان والنسخ الاحتياطي',
              subtitle: 'وضع الصيانة، التشفير، والشهادات الآمنة',
              color: Colors.orangeAccent,
              onTap: () => _openSecuritySettings(context),
            ),
            _buildCategoryTile(
              context,
              icon: Icons.palette_rounded,
              title: 'الهوية البصرية والمظهر',
              subtitle: 'تخصيص الثيم والألوان والتجربة البصرية',
              color: Colors.pinkAccent,
              onTap: () => _openAppearanceSettings(context),
            ),
            _buildCategoryTile(
              context,
              icon: Icons.cloud_done_rounded,
              title: 'خدمات التخزين (Cloudinary)',
              subtitle: 'إعدادات رفع الوسائط والفيديوهات المشفرة',
              color: Colors.cyan,
              onTap: () => _openCloudinarySettings(context),
            ),
            
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Divider(thickness: 0.5),
            ),
            
            _buildLogoutTile(context),
            const SizedBox(height: 50),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryTile(BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: isDark ? 0.2 : 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.02)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [color, color.withValues(alpha: 0.7)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4))],
                  ),
                  child: Icon(icon, color: Colors.white, size: 26),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                      const SizedBox(height: 4),
                      Text(subtitle, style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : Colors.grey[600], height: 1.4)),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color.withValues(alpha: 0.5)),
              ],
            ),
          ),
        ),
      ),
    ).animate().fadeIn(duration: 400.ms).slideX(begin: 0.05, curve: Curves.easeOut);
  }

  Widget _buildLogoutTile(BuildContext context) {
    return InkWell(
      onTap: () => _showLogoutDialog(context),
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.red.withValues(alpha: 0.1)),
        ),
        child: const Row(
          children: [
            Icon(Icons.logout_rounded, color: Colors.redAccent),
            SizedBox(width: 16),
            Text('تسجيل الخروج الآمن', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w900, fontSize: 15)),
            Spacer(),
            Icon(Icons.power_settings_new_rounded, color: Colors.redAccent, size: 20),
          ],
        ),
      ),
    );
  }

  void _openGeneralSettings(BuildContext context) {
    _showSettingsBottomSheet(
      context,
      title: 'الإعدادات العامة',
      children: [
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: _supabase.from('settings').stream(primaryKey: ['id']).eq('id', 'general'),
          builder: (context, snapshot) {
            final data = snapshot.hasData && snapshot.data!.isNotEmpty 
                ? snapshot.data!.first['data'] as Map<String, dynamic>? ?? {}
                : {};
            return Column(
              children: [
                _buildEditTile(
                  'اسم المنصة',
                  data['platformName'] ?? 'نقطة بداية',
                  Icons.title,
                  () => _showSingleInputFieldDialog(
                    'general',
                    'platformName',
                    'اسم المنصة',
                    data['platformName'] ?? 'نقطة بداية',
                  ),
                ),
                _buildImageEditTile(
                  'شعار المنصة',
                  data['logoUrl'],
                  () => _uploadPlatformLogo(),
                ),
                _buildDropdownTile(
                  'لغة المنصة',
                  data['language'] ?? 'ar',
                  ['ar', 'en', 'fr'],
                  ['العربية', 'English', 'Français'],
                  (value) => _updateSetting('general', 'language', value),
                ),
                _buildEditTile(
                  'نسبة المنصة (%)',
                  '${data['platformFeePercent'] ?? 10}%',
                  Icons.percent,
                  () => _showNumberInputDialog(
                    'general',
                    'platformFeePercent',
                    'نسبة المنصة',
                    (data['platformFeePercent'] ?? 10).toDouble(),
                    min: 0,
                    max: 100,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  void _openAISettings(BuildContext context) {
    _showSettingsBottomSheet(
      context,
      title: 'الذكاء الاصطناعي',
      children: [
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: _supabase.from('settings').stream(primaryKey: ['id']).eq('id', 'ai'),
          builder: (context, snapshot) {
            final data = snapshot.hasData && snapshot.data!.isNotEmpty 
                ? snapshot.data!.first['data'] as Map<String, dynamic>? ?? {}
                : {};
            return Column(
              children: [
                _buildSwitchTile(
                  'تفعيل المساعد الذكي',
                  data['enabled'] ?? true,
                  (v) => _updateSetting('ai', 'enabled', v),
                ),
                _buildEditTile(
                  'الحد اليومي للطلبات',
                  '${data['dailyLimit'] ?? 50} طلب',
                  Icons.timer_outlined,
                  () => _showNumberInputDialog(
                    'ai',
                    'dailyLimit',
                    'الحد اليومي للطلبات',
                    (data['dailyLimit'] ?? 50).toDouble(),
                    min: 10,
                    max: 1000,
                    isInteger: true,
                  ),
                ),
                _buildDropdownTile(
                  'مستوى المساعد',
                  data['model'] ?? 'gemini-pro',
                  ['gemini-pro', 'gemini-1.5-flash', 'gemini-1.5-pro'],
                  ['مستقر (Gemini Pro)', 'سريع (Gemini 1.5 Flash)', 'فائق الذكاء (Gemini 1.5 Pro)'],
                  (value) => _updateSetting('ai', 'model', value),
                ),
                _buildSecureEditTile(
                  'مفتاح Gemini API',
                  data['apiKey']?.isNotEmpty == true ? '••••••••' : 'غير مضبوط',
                  Icons.api,
                  () => _showApiKeyDialog('ai', 'apiKey', 'مفتاح Gemini API'),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  void _openFinancialSettings(BuildContext context) {
    _showSettingsBottomSheet(
      context,
      title: 'المالية والقسائم',
      children: [
        _buildNavigationTile('إدارة الكوبونات', Icons.local_offer, () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const CouponManagementScreen()));
        }),
        _buildNavigationTile('حسابات الدفع (فودافون كاش)', Icons.wallet, () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminPaymentSetupScreen()));
        }),
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: _supabase.from('settings').stream(primaryKey: ['id']).eq('id', 'financial'),
          builder: (context, snapshot) {
            final data = snapshot.hasData && snapshot.data!.isNotEmpty 
                ? snapshot.data!.first['data'] as Map<String, dynamic>? ?? {}
                : {};
            return Column(
              children: [
                _buildEditTile(
                  'الحد الأدنى للسحب',
                  '${data['minWithdrawal'] ?? 500} ج.م',
                  Icons.money_off,
                  () => _showNumberInputDialog(
                    'financial',
                    'minWithdrawal',
                    'الحد الأدنى للسحب',
                    (data['minWithdrawal'] ?? 500).toDouble(),
                    min: 100,
                    max: 10000,
                  ),
                ),
                _buildEditTile(
                  'رسوم السحب',
                  '${data['withdrawalFee'] ?? 0} ج.م',
                  Icons.add_to_home_screen,
                  () => _showNumberInputDialog(
                    'financial',
                    'withdrawalFee',
                    'رسوم السحب',
                    (data['withdrawalFee'] ?? 0).toDouble(),
                    min: 0,
                    max: 100,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  void _openSecuritySettings(BuildContext context) {
    _showSettingsBottomSheet(
      context,
      title: 'الأمان والصيانة',
      children: [
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: _supabase.from('settings').stream(primaryKey: ['id']).eq('id', 'security'),
          builder: (context, snapshot) {
            final data = snapshot.hasData && snapshot.data!.isNotEmpty 
                ? snapshot.data!.first['data'] as Map<String, dynamic>? ?? {}
                : {};
            return Column(
              children: [
                _buildSwitchTile(
                  'وضع الصيانة',
                  data['maintenanceMode'] ?? false,
                  (v) => _updateSetting('security', 'maintenanceMode', v),
                  activeColor: Colors.red,
                ),
                _buildSwitchTile(
                  'تفعيل التسجيل الجديد',
                  data['allowNewRegistrations'] ?? true,
                  (v) => _updateSetting('security', 'allowNewRegistrations', v),
                ),
                _buildNavigationTile('إصدار شهادة يدوياً', Icons.workspace_premium, () async {
                  await _showCertificateGenerationDialog(context);
                }),
                _buildNavigationTile('إنشاء نسخة احتياطية (Backup)', Icons.backup, () async {
                  await _createBackup();
                }),
                _buildNavigationTile('استعادة نسخة احتياطية', Icons.restore, () async {
                  await _restoreBackup();
                }),
              ],
            );
          },
        ),
      ],
    );
  }

  void _openAppearanceSettings(BuildContext context) {
    final isDark = ref.watch(themeProvider) == ThemeMode.dark;
    _showSettingsBottomSheet(
      context,
      title: 'المظهر واللمسات',
      children: [
        _buildSwitchTile('الوضع المظلم (Dark Mode)', isDark, (v) {
          ref.read(themeProvider.notifier).toggleTheme();
        }),
        _buildColorPickerTile('اللون الأساسي للمنصة', AppTheme.primaryColor, () async {
          final newColor = await _showColorPickerDialog(context);
          if (newColor != null) {
            await _updatePrimaryColor(newColor);
          }
        }),
      ],
    );
  }

  void _openCloudinarySettings(BuildContext context) {
    _showSettingsBottomSheet(
      context,
      title: 'إعدادات Cloudinary ☁️',
      children: [
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: _supabase.from('settings').stream(primaryKey: ['id']).eq('id', 'cloudinary'),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            
            final data = snapshot.hasData && snapshot.data!.isNotEmpty 
                ? snapshot.data!.first['data'] as Map<String, dynamic>? ?? {}
                : {};
            return Column(
              children: [
                _buildSecureEditTile(
                  'اسم السحابة (Cloud Name)',
                  data['cloudName'] ?? 'غير محدد',
                  Icons.cloud,
                  () => _showSingleInputFieldDialog(
                    'cloudinary',
                    'cloudName',
                    'اسم السحابة',
                    data['cloudName'] ?? '',
                  ),
                ),
                _buildSecureEditTile(
                  'مفتاح الرفع (Upload Preset)',
                  data['uploadPreset'] ?? 'غير محدد',
                  Icons.key,
                  () => _showSingleInputFieldDialog(
                    'cloudinary',
                    'uploadPreset',
                    'مفتاح الرفع',
                    data['uploadPreset'] ?? '',
                  ),
                ),
                _buildSecureEditTile(
                  'مفتاح API',
                  data['apiKey']?.isNotEmpty == true ? '••••••••' : 'غير مضبوط',
                  Icons.vpn_key,
                  () => _showApiKeyDialog('cloudinary', 'apiKey', 'مفتاح API'),
                ),
                _buildSecureEditTile(
                  'السر API (API Secret)',
                  data['apiSecret']?.isNotEmpty == true ? '••••••••' : 'غير مضبوط',
                  Icons.lock,
                  () => _showApiKeyDialog('cloudinary', 'apiSecret', 'السر API'),
                ),
                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Card(
                    color: Colors.orange,
                    child: Padding(
                      padding: EdgeInsets.all(12.0),
                      child: Text(
                        '⚠️ تنبيه: هذه البيانات ضرورية لعملية رفع الفيديوهات والملفات الكبيرة بنجاح. يرجى التأكد من صحة البيانات.',
                        style: TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  void _showSettingsBottomSheet(BuildContext context, {
    required String title,
    required List<Widget> children,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: DraggableScrollableSheet(
          initialChildSize: 0.75,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (context, scrollController) => Container(
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(40),
                topRight: Radius.circular(40),
              ),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 40, offset: const Offset(0, -10))],
            ),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 50,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 25),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
                        child: const Icon(Icons.tune_rounded, color: AppTheme.primaryColor, size: 22),
                      ),
                      const SizedBox(width: 14),
                      Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded, color: Colors.grey),
                        style: IconButton.styleFrom(backgroundColor: Colors.grey.withValues(alpha: 0.1)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    physics: const BouncingScrollPhysics(),
                    children: [
                      ...children,
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEditTile(String title, String value, IconData icon, VoidCallback onTap) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.03)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        leading: Icon(icon, color: AppTheme.primaryColor, size: 22),
        title: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey)),
        subtitle: Text(value, style: const TextStyle(fontWeight: FontWeight.w900, color: AppTheme.primaryColor, fontSize: 15)),
        trailing: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
          child: const Icon(Icons.edit_rounded, size: 16, color: AppTheme.primaryColor),
        ),
        onTap: onTap,
      ),
    );
  }

  Widget _buildSecureEditTile(String title, String value, IconData icon, VoidCallback onTap) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.green.withValues(alpha: 0.1)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        leading: Icon(icon, color: Colors.green, size: 22),
        title: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey)),
        subtitle: Text(value, style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.green, fontSize: 14)),
        trailing: const Icon(Icons.vpn_key_rounded, size: 18, color: Colors.green),
        onTap: onTap,
      ),
    );
  }

  Widget _buildImageEditTile(String title, String? currentUrl, VoidCallback onTap) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.03)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            image: currentUrl != null && currentUrl.isNotEmpty ? DecorationImage(image: NetworkImage(currentUrl), fit: BoxFit.cover) : null,
            color: Colors.grey.withValues(alpha: 0.1),
          ),
          child: currentUrl == null || currentUrl.isEmpty ? const Icon(Icons.image_rounded, color: Colors.grey) : null,
        ),
        title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
        subtitle: const Text('انقر لتحديث شعار المنصة', style: TextStyle(fontSize: 11, color: Colors.grey)),
        trailing: const Icon(Icons.cloud_upload_rounded, color: Colors.blueAccent),
        onTap: onTap,
      ),
    );
  }

  Widget _buildDropdownTile(String title, String currentValue, List<String> values, List<String> labels, Function(String) onChanged) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(20),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        leading: const Icon(Icons.language_rounded, color: AppTheme.primaryColor),
        title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        trailing: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: currentValue,
            dropdownColor: isDark ? AppTheme.surfaceDark : Colors.white,
            borderRadius: BorderRadius.circular(16),
            items: List.generate(values.length, (index) {
              return DropdownMenuItem(value: values[index], child: Text(labels[index], style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)));
            }),
            onChanged: (value) {
              if (value != null) onChanged(value);
              Navigator.pop(context);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSwitchTile(String title, bool value, Function(bool) onChanged, {Color? activeColor}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: value ? (activeColor ?? AppTheme.primaryColor).withValues(alpha: 0.05) : (isDark ? Colors.white10 : Colors.grey.shade50),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: value ? (activeColor ?? AppTheme.primaryColor).withValues(alpha: 0.2) : Colors.transparent),
      ),
      child: SwitchListTile(
        secondary: Icon(Icons.power_settings_new_rounded, color: value ? (activeColor ?? AppTheme.primaryColor) : Colors.grey),
        title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        value: value,
        activeColor: activeColor ?? AppTheme.primaryColor,
        onChanged: (v) {
          onChanged(v);
          Navigator.pop(context);
        },
      ),
    );
  }

  Widget _buildColorPickerTile(String title, Color currentColor, VoidCallback onTap) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(20),
      ),
      child: ListTile(
        leading: Container(
          width: 25,
          height: 25,
          decoration: BoxDecoration(color: currentColor, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
        ),
        title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        trailing: const Icon(Icons.colorize_rounded, color: Colors.purpleAccent),
        onTap: onTap,
      ),
    );
  }

  Widget _buildNavigationTile(String title, IconData icon, VoidCallback onTap) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(20),
      ),
      child: ListTile(
        leading: Icon(icon, color: AppTheme.primaryColor),
        title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey),
        onTap: () {
          Navigator.pop(context);
          onTap();
        },
      ),
    );
  }

  Future<void> _updateSetting(String id, String field, dynamic value) async {
    setState(() => _isLoading = true);
    try {
      final res = await _supabase.from('settings').select('data').eq('id', id).maybeSingle();
      Map<String, dynamic> currentData = res != null 
          ? (res['data'] as Map<String, dynamic>? ?? {})
          : {};
          
      currentData[field] = value;
      
      await _supabase.from('settings').upsert({
        'id': id,
        'data': currentData
      });
      
      if (mounted) {
        showSuccessSnackBar(context, 'تم تحديث الإعداد بنجاح ✅');
      }
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, 'خطأ في تحديث الإعداد: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildAdminProfileHeader(BuildContext context, bool isDark) {
    final user = ref.watch(userModelProvider).valueOrNull;
    if (user == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark ? [AppTheme.surfaceDark, AppTheme.backgroundDark] : [AppTheme.primaryColor, const Color(0xFF1E3A8A)],
          begin: Alignment.topLeft, end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: _pickAndUploadAdminAvatar,
            child: Stack(
              children: [
                Container(
                  width: 80, height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    image: user.photoUrl != null ? DecorationImage(image: NetworkImage(user.photoUrl!), fit: BoxFit.cover) : null,
                  ),
                  child: user.photoUrl == null ? const Icon(Icons.person, color: Colors.white, size: 40) : null,
                ),
                Positioned(
                  bottom: 0, right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: const Icon(Icons.camera_alt, size: 12, color: AppTheme.primaryColor),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user.name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                const Text('مدير النظام الأعلى 🛡️', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () => _showEditNameDialog(user.name),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.edit, color: Colors.white, size: 10),
                        SizedBox(width: 4),
                        Text('تعديل الاسم', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAndUploadAdminAvatar() async {
    final user = ref.read(userModelProvider).valueOrNull;
    if (user == null) return;

    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
      if (image == null) return;

      setState(() => _isLoading = true);
      
      final bytes = await image.readAsBytes();
      final ext = image.name.split('.').last;
      final path = 'avatars/admins/${user.uid}_${DateTime.now().millisecondsSinceEpoch}.$ext';
      
      final uploadedUrl = await StorageService().uploadData(bytes, path);
      
      if (uploadedUrl != null) {
        // مسح الصورة القديمة
        if (user.photoUrl != null) {
          await StorageService().deleteFile(user.photoUrl);
        }
        
        await _supabase.from('profiles').update({'photo_url': uploadedUrl}).eq('id', user.uid);
        ref.invalidate(userModelProvider);
        if (mounted) showSuccessSnackBar(context, 'تم تحديث صورتك الشخصية بنجاح! ✨');
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل تحديث الصورة: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showEditNameDialog(String currentName) async {
    final controller = TextEditingController(text: currentName);
    final user = ref.read(userModelProvider).valueOrNull;
    if (user == null) return;

    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تعديل اسم الأدمن', style: TextStyle(fontWeight: FontWeight.bold)),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(labelText: 'الاسم الجديد'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () async {
                final newName = controller.text.trim();
                if (newName.isNotEmpty) {
                  await _supabase.from('profiles').update({'name': newName}).eq('id', user.uid);
                  ref.invalidate(userModelProvider);
                  if (context.mounted) {
                    Navigator.pop(context);
                    showSuccessSnackBar(context, 'تم تحديث الاسم بنجاح ✅');
                  }
                }
              },
              child: const Text('حفظ التعديل'),
            ),
          ],
        ),
      ),
    );
  }
  Future<void> _uploadPlatformLogo() async {
    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
      if (image == null) return;

      setState(() => _isLoading = true);
      
      final bytes = await image.readAsBytes();
      final ext = image.name.split('.').last;
      final path = 'platform/logo/${DateTime.now().millisecondsSinceEpoch}.$ext';
      
      await _supabase.storage.from('platform').uploadBinary(path, bytes);
      final logoUrl = _supabase.storage.from('platform').getPublicUrl(path);
      
      await _updateSetting('general', 'logoUrl', logoUrl);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل رفع الشعار: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updatePrimaryColor(Color color) async {
    setState(() => _isLoading = true);
    try {
      await _updateSetting('appearance', 'primaryColor', color.value);
      if (mounted) {
        showSuccessSnackBar(context, 'تم تغيير اللون الأساسي بنجاح 🎨');
      }
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, 'خطأ في تغيير اللون: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _createBackup() async {
    setState(() => _isLoading = true);
    try {
      final backupService = BackupService();
      final backupUrl = await backupService.createBackup();
      
      if (mounted) {
        showSuccessSnackBar(context, 'تم إنشاء النسخة الاحتياطية بنجاح 📦');
        await showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('تم إنشاء النسخة الاحتياطية'),
            content: Text('يمكنك تحميل النسخة من: $backupUrl'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('حسناً')),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, 'فشل إنشاء النسخة الاحتياطية: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _restoreBackup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تحذير!'),
        content: const Text('استعادة النسخة الاحتياطية ستستبدل جميع البيانات الحالية. هل أنت متأكد؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('استعادة')),
        ],
      ),
    );
    
    if (confirmed != true) return;
    
    setState(() => _isLoading = true);
    try {
      final backupService = BackupService();
      await backupService.restoreBackup();
      
      if (mounted) {
        showSuccessSnackBar(context, 'تم استعادة النسخة الاحتياطية بنجاح 🔄');
      }
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, 'فشل استعادة النسخة: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showCertificateGenerationDialog(BuildContext context) async {
    final studentIdController = TextEditingController();
    final courseIdController = TextEditingController();
    
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إصدار شهادة'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: studentIdController,
              decoration: const InputDecoration(labelText: 'معرف الطالب'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: courseIdController,
              decoration: const InputDecoration(labelText: 'معرف الكورس'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              final certificateService = CertificateService();
              await certificateService.generateCertificate(
                studentId: studentIdController.text,
                courseId: courseIdController.text,
              );
              if (mounted) {
                Navigator.pop(ctx);
                showSuccessSnackBar(context, 'تم إصدار الشهادة بنجاح 🎓');
              }
            },
            child: const Text('إصدار'),
          ),
        ],
      ),
    );
  }

  Future<void> _showSingleInputFieldDialog(String collection, String field, String label, String initialValue) async {
    final controller = TextEditingController(text: initialValue);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تعديل $label'),
        content: TextField(controller: controller, decoration: InputDecoration(hintText: label)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              await _updateSetting(collection, field, controller.text.trim());
              if (mounted) Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> _showNumberInputDialog(String collection, String field, String label, double initialValue, {
    double min = 0,
    double max = double.infinity,
    bool isInteger = false,
  }) async {
    final controller = TextEditingController(text: initialValue.toString());
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تعديل $label'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(hintText: label),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              double? parsed = double.tryParse(controller.text);
              double newValue = parsed ?? min;
              if (newValue < min) newValue = min;
              if (newValue > max) newValue = max;
              if (isInteger) newValue = newValue.roundToDouble();
              
              await _updateSetting(collection, field, newValue);
              if (mounted) Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> _showApiKeyDialog(String collection, String field, String label) async {
    final controller = TextEditingController();
    bool isObscured = true;
    
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('تعديل $label'),
          content: TextField(
            controller: controller,
            obscureText: isObscured,
            decoration: InputDecoration(
              hintText: label,
              suffixIcon: IconButton(
                icon: Icon(isObscured ? Icons.visibility : Icons.visibility_off),
                onPressed: () {
                  setDialogState(() {
                    isObscured = !isObscured;
                  });
                },
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () async {
                await _updateSetting(collection, field, controller.text.trim());
                if (mounted) Navigator.pop(ctx);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  Future<Color?> _showColorPickerDialog(BuildContext context) async {
    return await showDialog<Color>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('اختر اللون الأساسي'),
        content: SizedBox(
          width: 300,
          height: 300,
          child: ColorPickerWidget(
            initialColor: AppTheme.primaryColor,
            onColorSelected: (color) => Navigator.pop(ctx, color),
          ),
        ),
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text('هل أنت متأكد من رغبتك في تسجيل الخروج من لوحة التحكم؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('خروج')),
        ],
      ),
    );
    
    if (confirm == true) {
      setState(() => _isLoading = true);
      try {
        await Supabase.instance.client.auth.signOut();
        if (mounted) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => const LoginScreen()),
            (route) => false,
          );
        }
      } catch (e) {
        if (mounted) {
          showErrorSnackBar(context, 'خطأ في تسجيل الخروج: $e');
          setState(() => _isLoading = false);
        }
      }
    }
  }
}

class ColorPickerWidget extends StatelessWidget {
  final Color initialColor;
  final Function(Color) onColorSelected;

  const ColorPickerWidget({
    super.key,
    required this.initialColor,
    required this.onColorSelected,
  });

  static const List<Color> suggestedColors = [
    Color(0xFF6366F1), // Indigo
    Color(0xFF3B82F6), // Blue
    Color(0xFF10B981), // Emerald
    Color(0xFFF59E0B), // Amber
    Color(0xFFEF4444), // Red
    Color(0xFF8B5CF6), // Purple
    Color(0xFFEC4899), // Pink
    Color(0xFF06B6D4), // Cyan
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: GridView.count(
            crossAxisCount: 4,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            children: suggestedColors.map((color) {
              return InkWell(
                onTap: () => onColorSelected(color),
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: initialColor == color ? Colors.white : Colors.transparent,
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
      ],
    );
  }
}
