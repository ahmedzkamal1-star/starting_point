import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:share_plus/share_plus.dart';
import 'package:one_pixel/core/providers/theme_provider.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/services/ai_service.dart';
import '../../auth/login_screen.dart';
import 'package:one_pixel/core/services/backup_service.dart';
import 'package:one_pixel/core/services/announcement_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../screens/admin_targeting_screen.dart';

class AdminSystemTab extends ConsumerStatefulWidget {
  const AdminSystemTab({super.key});

  @override
  ConsumerState<AdminSystemTab> createState() => _AdminSystemTabState();
}

class _AdminSystemTabState extends ConsumerState<AdminSystemTab> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final BackupService _backupService = BackupService();
  final AnnouncementService _announcementService = AnnouncementService();
  // final AiService _aiService = AiService(); // No longer needed as methods are static

  
  bool _isLoading = false;
  String? _geminiStatus;
  String? _cloudinaryStatus;

  @override
  void initState() {
    super.initState();
    _checkServicesStatus();
  }

  Future<void> _checkServicesStatus() async {
    try {
      final aiDoc = await _supabase.from('settings').select('data').eq('id', 'ai').maybeSingle();
      final aiData = aiDoc != null ? (aiDoc['data'] as Map<String, dynamic>? ?? {}) : {};
      final apiKey = aiData['apiKey'] as String?;
      final provider = aiData['provider'] ?? 'gemini';
      
      final cloudinaryDoc = await _supabase.from('settings').select('data').eq('id', 'cloudinary').maybeSingle();
      final cloudinaryData = cloudinaryDoc != null ? (cloudinaryDoc['data'] as Map<String, dynamic>? ?? {}) : {};
      final cloudName = cloudinaryData['cloudName'] as String?;
      final uploadPreset = cloudinaryData['uploadPreset'] as String?;
      
      if (mounted) {
        setState(() {
          _geminiStatus = apiKey != null && apiKey.isNotEmpty ? '✅ $provider نشط' : '⚠️ غير مكتمل';
          _cloudinaryStatus = (cloudName != null && cloudName.isNotEmpty && uploadPreset != null && uploadPreset.isNotEmpty) 
              ? '✅ جاهز' : '⚠️ يحتاج إعداد';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _geminiStatus = '❌ خطأ';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF1F5F9),
        appBar: AppBar(
          backgroundColor: isDark ? AppTheme.backgroundDark : Colors.white,
          elevation: 0,
          title: const Text('نواة إدارة النظام ⚙️', style: TextStyle(fontWeight: FontWeight.bold)),
          actions: [
            if (_isLoading)
              const Center(child: Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))),
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _checkServicesStatus,
              tooltip: 'تحديث حالة الخدمات',
            ),
          ],
        ),
        body: StreamBuilder<List<Map<String, dynamic>>>(
          stream: _supabase.from('settings').stream(primaryKey: ['id']),
          builder: (context, snapshot) {
            final docs = snapshot.data ?? [];
            
            Map<String, dynamic> aiSettings = {};
            Map<String, dynamic> generalSettings = {};
            Map<String, dynamic> securitySettings = {};
            Map<String, dynamic> cloudSettings = {};
            
            for (var doc in docs) {
              if (doc['id'] == 'ai') aiSettings = doc['data'] as Map<String, dynamic>? ?? {};
              if (doc['id'] == 'general') generalSettings = doc['data'] as Map<String, dynamic>? ?? {};
              if (doc['id'] == 'security') securitySettings = doc['data'] as Map<String, dynamic>? ?? {};
              if (doc['id'] == 'cloudinary') cloudSettings = doc['data'] as Map<String, dynamic>? ?? {};
            }

            final isMaintenance = securitySettings['maintenanceMode'] ?? false;
            final platformFee = generalSettings['platformFeePercent'] ?? 10.0;
            
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 24),
              child: Column(
                children: [
                  _buildPremiumHeader(context, isMaintenance).animate().fadeIn().slideY(begin: 0.1),
                  const SizedBox(height: 32),
                  
                  // 1. قسم الذكاء الاصطناعي والميديا
                  _buildControlSection(
                    context,
                    'أدوات الذكاء الاصطناعي والميديا 🧠',
                    [
                      _premiumSettingTile(
                        context, 
                        Icons.psychology_rounded, 
                        'محرك الذكاء الاصطناعي', 
                        _geminiStatus ?? 'جاري التحقق...', 
                        Colors.blue, 
                        () => _showApiConfig(context, aiSettings),
                      ),
                      _premiumSettingTile(
                        context, 
                        Icons.wifi_protected_setup, 
                        'اختبار الاتصال', 
                        'فحص محرك Gemini', 
                        Colors.green, 
                        () => _testAiConnection(context),
                      ),
                      _premiumSettingTile(
                        context, 
                        Icons.cloud_circle, 
                        'اتصال الميديا', 
                        _cloudinaryStatus ?? 'غير مضبوط', 
                        Colors.orange, 
                        () => _showCloudinaryConfig(context, cloudSettings),
                      ),
                    ],
                  ),

                  const SizedBox(height: 32),

                  // 2. قسم بوابات الدفع (Paymob)
                  _buildControlSection(
                    context,
                    'إعدادات الدفع الإلكتروني (Paymob) 💳',
                    [
                      _premiumSettingTile(
                        context, 
                        Icons.payments_rounded, 
                        'إعدادات Paymob', 
                        'API Keys & IDs', 
                        Colors.green, 
                        () => _showPaymobConfig(context, docs.firstWhere((d) => d['id'] == 'payment_methods', orElse: () => {'data': {}})['data'] ?? {}),
                      ),
                    ],
                  ),

                  const SizedBox(height: 32),

                  // 3. قسم السياسات العامة والعمليات
                  _buildControlSection(
                    context,
                    'السياسات والنسب الإدارية 💰',
                    [
                      _premiumSettingTile(
                        context, 
                        Icons.percent_rounded, 
                        'عمولة المنصة', 
                        '$platformFee%', 
                        Colors.indigo, 
                        () => _showEditDialog(context, 'general', 'platformFeePercent', 'نسبة العمولة', platformFee.toString(), isNumber: true),
                      ),
                      _premiumSettingTile(
                        context, 
                        Icons.construction_rounded, 
                        'وضع الصيانة', 
                        isMaintenance ? 'نشط 🚧' : 'متوقف ✅', 
                        isMaintenance ? Colors.red : Colors.grey, 
                        () => _updateSetting('security', 'maintenanceMode', !isMaintenance),
                      ),
                      _premiumSettingTile(
                        context, 
                        Icons.campaign_rounded, 
                        'إعلان عام', 
                        'إشعار عاجل', 
                        Colors.deepPurple, 
                        () => _showAnnouncementDialog(context),
                      ),
                    ],
                  ),

                  const SizedBox(height: 32),

                  // 3. قسم النظام والنسخ الاحتياطي
                  _buildControlSection(
                    context,
                    'أدوات استقرار النظام 🛡️',
                    [
                      _premiumSettingTile(
                        context, 
                        Icons.backup_rounded, 
                        'نسخة احتياطية', 
                        'تأمين البيانات', 
                        Colors.teal, 
                        () => _runBackup(context),
                      ),
                      _premiumSettingTile(
                        context, 
                        Icons.settings_backup_restore_rounded, 
                        'استعادة النسخة', 
                        'تحذير: إجراء حساس', 
                        Colors.redAccent, 
                        () => _restoreBackup(context),
                      ),
                      _premiumSettingTile(
                        context, 
                        Icons.power_settings_new_rounded, 
                        'تسجيل الخروج', 
                        'خروج آمن', 
                        Colors.blueGrey, 
                        () => _logout(context),
                      ),
                    ],
                  ),

                  const SizedBox(height: 32),
                  
                  // 4. قسم المظهر
                   _buildControlSection(
                    context,
                    'التفضيلات والشكل 🧭',
                    [
                      _premiumSettingTile(
                        context, 
                        Icons.dark_mode_rounded, 
                        'المظهر العام', 
                        ref.watch(themeProvider) == ThemeMode.dark ? 'الوضع الليلي 🌙' : 'وضع النهار ☀️', 
                        Colors.amber, 
                        () => ref.read(themeProvider.notifier).toggleTheme(),
                      ),
                    ],
                  ),

                  const SizedBox(height: 60),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPremiumHeader(BuildContext context, bool isMaintenance) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.02) : AppTheme.primaryColor,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          if (!isDark) BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.3), blurRadius: 30, offset: const Offset(0, 15)),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            left: -20, top: -20,
            child: Icon(Icons.settings_suggest_rounded, size: 120, color: Colors.white.withValues(alpha: 0.05)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.terminal_rounded, size: 14, color: Colors.white70),
                        const SizedBox(width: 8),
                        Text('CORE_V2.5.0', style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                      ],
                    ),
                  ),
                  _buildPulseIndicator(isMaintenance, isDark),
                ],
              ),
              const SizedBox(height: 24),
              const Text('مركز القيادة والتحكم 🛡️', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
              const SizedBox(height: 8),
              Text(
                isMaintenance ? 'النظام في وضع الصيانة الاستثنائي' : 'أهلاً بك أيها المدير! جميع المحركات تعمل بكفاءة قصوى 🚀', 
                style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13, height: 1.4)
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPulseIndicator(bool isMaintenance, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: (isMaintenance ? Colors.red : Colors.green).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: (isMaintenance ? Colors.red : Colors.greenAccent).withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8, height: 8, 
            decoration: BoxDecoration(color: isMaintenance ? Colors.red : Colors.greenAccent, shape: BoxShape.circle)
          ).animate(onPlay: (c) => c.repeat(reverse: true)).scale(duration: 800.ms, begin: const Offset(0.8, 0.8), end: const Offset(1.3, 1.3)).fade(begin: 0.5, end: 1.0),
          const SizedBox(width: 10),
          Text(isMaintenance ? 'صيانة نشطة' : 'نظام مستقر', style: TextStyle(color: isMaintenance ? Colors.red : Colors.greenAccent, fontSize: 11, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _buildControlSection(BuildContext context, String title, List<Widget> children) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
            child: Row(
              children: [
                Container(width: 4, height: 18, decoration: BoxDecoration(color: AppTheme.primaryColor, borderRadius: BorderRadius.circular(2))),
                const SizedBox(width: 12),
                Text(
                  title, 
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black87)
                ),
              ],
            ),
          ),
          GridView.count(
            crossAxisCount: _isWide(context) ? 3 : 1,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 16,
            mainAxisSpacing: 12,
            childAspectRatio: _isWide(context) ? 2.8 : 3.8,
            children: children,
          ),
        ],
      ),
    );
  }

  bool _isWide(BuildContext context) => MediaQuery.of(context).size.width > 1000;

  Widget _premiumSettingTile(
    BuildContext context, 
    IconData icon, 
    String title, 
    String subtitle, 
    Color color, 
    VoidCallback onTap,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isError = subtitle.contains('⚠️') || subtitle.contains('❌');
    final bool isSuccess = subtitle.contains('✅');

    return Container(
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.02) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          if (!isDark) BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 15, offset: const Offset(0, 8)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1), 
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: color.withValues(alpha: 0.1)),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: -0.3))
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (isSuccess || isError)
                            Container(
                              width: 6, height: 6,
                              decoration: BoxDecoration(
                                color: isSuccess ? Colors.greenAccent : (isError ? Colors.orange : Colors.grey),
                                shape: BoxShape.circle,
                                boxShadow: [BoxShadow(color: (isSuccess ? Colors.green : Colors.orange).withValues(alpha: 0.4), blurRadius: 6, spreadRadius: 1)],
                              ),
                            ).animate(onPlay: (c) => c.repeat(reverse: true)).fade(duration: 1.seconds),
                          if (isSuccess || isError) const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              subtitle, 
                              style: TextStyle(
                                fontSize: 11, 
                                color: isDark ? Colors.white38 : Colors.grey.shade500, 
                                fontWeight: FontWeight.bold
                              ), 
                              maxLines: 1, 
                              overflow: TextOverflow.ellipsis
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded, size: 20, color: isDark ? Colors.white10 : Colors.grey.shade200),
              ],
            ),
          ),
        ),
      ),
    ).animate().fadeIn(duration: 400.ms).scale(begin: const Offset(0.98, 0.98));
  }

  Future<void> _updateSetting(String docId, String key, dynamic value) async {
    setState(() => _isLoading = true);
    try {
      final res = await _supabase.from('settings').select('data').eq('id', docId).maybeSingle();
      Map<String, dynamic> currentData = res != null ? (res['data'] as Map<String, dynamic>? ?? {}) : {};
      currentData[key] = value;
      
      await _supabase.from('settings').upsert({
        'id': docId,
        'data': currentData
      });
      
      if (mounted) {
        showSuccessSnackBar(context, 'تم الحفظ بنجاح ✅');
        _checkServicesStatus();
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'خطأ: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _testAiConnection(BuildContext context) async {
    setState(() => _isLoading = true);
    try {
      final response = await AiService.getResponse('مرحباً');
      if (mounted) showSuccessSnackBar(context, '✅ تم الاتصال: $response');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, '❌ فشل الاتصال: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showCloudinaryConfig(BuildContext context, Map<String, dynamic> cloudSettings) {
    final nameController = TextEditingController(text: cloudSettings['cloudName'] ?? '');
    final presetController = TextEditingController(text: cloudSettings['uploadPreset'] ?? '');

    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إعدادات Cloudinary ☁️'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Cloud Name')),
              const SizedBox(height: 12),
              TextField(controller: presetController, decoration: const InputDecoration(labelText: 'Upload Preset')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () async {
                final cloudData = {
                  ...cloudSettings,
                  'cloudName': nameController.text.trim(),
                  'uploadPreset': presetController.text.trim(),
                };
                await _supabase.from('settings').upsert({'id': 'cloudinary', 'data': cloudData});
                await _checkServicesStatus();
                if (mounted) Navigator.pop(context);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  void _showApiConfig(BuildContext context, Map<String, dynamic> aiSettings) {
    final controller = TextEditingController(text: aiSettings['apiKey'] ?? '');
    String selectedProvider = aiSettings['provider'] ?? 'gemini';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) => Directionality(
          textDirection: ui.TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إعدادات الذكاء الاصطناعي 🧠'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedProvider,
                  items: const [
                    DropdownMenuItem(value: 'gemini', child: Text('Google Gemini')),
                    DropdownMenuItem(value: 'groq', child: Text('Groq / Llama 3')),
                  ],
                  onChanged: (val) => setStateDialog(() => selectedProvider = val!),
                ),
                TextField(controller: controller, decoration: const InputDecoration(labelText: 'API Key'), obscureText: true),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
              ElevatedButton(
                onPressed: () async {
                  final newData = {
                    ...aiSettings,
                    'apiKey': controller.text.trim(),
                    'provider': selectedProvider,
                  };
                  await _supabase.from('settings').upsert({'id': 'ai', 'data': newData});
                  await _checkServicesStatus();
                  if (mounted) Navigator.pop(context);
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEditDialog(BuildContext context, String doc, String key, String label, String current, {bool isNumber = false}) {
    final controller = TextEditingController(text: current);
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          title: Text('تعديل $label'),
          content: TextField(controller: controller, keyboardType: isNumber ? TextInputType.number : TextInputType.text),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () async {
              await _updateSetting(doc, key, isNumber ? (double.tryParse(controller.text) ?? 0.0) : controller.text);
              if (mounted) Navigator.pop(context);
            }, child: const Text('تحديث')),
          ],
        ),
      ),
    );
  }

  void _showAnnouncementDialog(BuildContext context) {
    final titleController = TextEditingController();
    final messageController = TextEditingController();
    String selectedType = 'announcement'; // Default is Important / announcement

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) => Directionality(
          textDirection: ui.TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إرسال إعلان عام 📢'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: selectedType,
                    decoration: const InputDecoration(labelText: 'نوع الإعلان / التصنيف'),
                    items: const [
                      DropdownMenuItem(value: 'announcement', child: Text('هام 🚨 (إعلان عام)')),
                      DropdownMenuItem(value: 'lesson', child: Text('دروس 📚 (تنبيه أكاديمي)')),
                      DropdownMenuItem(value: 'payment', child: Text('مكافآت ✨ (فعالية أو هدية)')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setStateDialog(() => selectedType = val);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(controller: titleController, decoration: const InputDecoration(labelText: 'العنوان')),
                  const SizedBox(height: 12),
                  TextField(controller: messageController, decoration: const InputDecoration(labelText: 'المحتوى'), maxLines: 3),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
              ElevatedButton(onPressed: () async {
                final title = titleController.text.trim();
                final msg = messageController.text.trim();
                if (title.isEmpty || msg.isEmpty) {
                  showErrorSnackBar(context, 'يرجى ملء جميع الحقول');
                  return;
                }
                await _announcementService.sendAnnouncement(
                  title: title, 
                  message: msg,
                  type: selectedType,
                );
                if (mounted) {
                  showSuccessSnackBar(context, 'تم الإرسال 📢');
                  Navigator.pop(context);
                }
              }, child: const Text('إرسال')),
            ],
          ),
        ),
      ),
    );
  }

  void _showPaymobConfig(BuildContext context, Map<String, dynamic> allPaymentSettings) {
    final Map<String, dynamic> paymob = allPaymentSettings['paymob'] as Map<String, dynamic>? ?? {};
    
    final secretKeyCtrl = TextEditingController(text: paymob['secret_key'] ?? '');
    final apiKeyCtrl = TextEditingController(text: paymob['api_key'] ?? '');
    final hmacCtrl = TextEditingController(text: paymob['hmac'] ?? '');
    final cardIdCtrl = TextEditingController(text: paymob['card_integration_id'] ?? '');
    final walletIdCtrl = TextEditingController(text: paymob['wallet_integration_id'] ?? '');
    final kioskIdCtrl = TextEditingController(text: paymob['fawry_integration_id'] ?? '');
    final iframeIdCtrl = TextEditingController(text: paymob['iframe_id'] ?? '');

    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إعدادات Paymob المتقدمة 💳'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: secretKeyCtrl, decoration: const InputDecoration(labelText: 'Secret Key (V2)'), obscureText: true),
                TextField(controller: apiKeyCtrl, decoration: const InputDecoration(labelText: 'API Key (V1)'), obscureText: true),
                TextField(controller: hmacCtrl, decoration: const InputDecoration(labelText: 'HMAC Secret'), obscureText: true),
                const SizedBox(height: 16),
                const Text('أرقام التكامل (Integration IDs)', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.blue)),
                TextField(controller: cardIdCtrl, decoration: const InputDecoration(labelText: 'بطاقة (Card ID)'), keyboardType: TextInputType.number),
                TextField(controller: walletIdCtrl, decoration: const InputDecoration(labelText: 'محفظة (Wallet ID)'), keyboardType: TextInputType.number),
                TextField(controller: kioskIdCtrl, decoration: const InputDecoration(labelText: 'كشك (Kiosk ID)'), keyboardType: TextInputType.number),
                TextField(controller: iframeIdCtrl, decoration: const InputDecoration(labelText: 'IFrame ID'), keyboardType: TextInputType.number),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () async {
                final newPaymobData = {
                  'secret_key': secretKeyCtrl.text.trim(),
                  'api_key': apiKeyCtrl.text.trim(),
                  'hmac': hmacCtrl.text.trim(),
                  'card_integration_id': cardIdCtrl.text.trim(),
                  'wallet_integration_id': walletIdCtrl.text.trim(),
                  'fawry_integration_id': kioskIdCtrl.text.trim(),
                  'iframe_id': iframeIdCtrl.text.trim(),
                };

                final updatedAllSettings = {
                  ...allPaymentSettings,
                  'paymob': newPaymobData,
                };

                await _supabase.from('settings').upsert({
                  'id': 'payment_methods', 
                  'data': updatedAllSettings
                });

                if (mounted) {
                  showSuccessSnackBar(context, 'تم تحديث إعدادات Paymob بنجاح ✅');
                  Navigator.pop(context);
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _runBackup(BuildContext context) async {
    setState(() => _isLoading = true);
    try {
      final backupUrl = await _backupService.createBackup();
      if (mounted) {
        showSuccessSnackBar(context, 'تم النسخ بنجاح 📦');
        await Share.share(backupUrl);
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل النسخ: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _restoreBackup(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تحذير!'),
        content: const Text('سيتم حذف البيانات الحالية. هل أنت متأكد؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('استعادة')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _isLoading = true);
    try {
      await _backupService.restoreBackup();
      if (mounted) showSuccessSnackBar(context, 'تمت الاستعادة بنجاح 🔄');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل الاستعادة: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _logout(BuildContext context) async {
    // استخدم AuthController المركزي لتسجيل الخروج بأمان
    try {
      await ref.read(authControllerProvider.notifier).logout();
      // بعد الخروج، أعد توجيه المستخدم إلى شاشة الدخول مع مسح سجل التنقل
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'خطأ أثناء تسجيل الخروج: $e');
    }
  }
}
