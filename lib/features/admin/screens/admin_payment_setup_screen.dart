import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/services/financial_service.dart';
 
class AdminPaymentSetupScreen extends StatefulWidget {
  const AdminPaymentSetupScreen({super.key});
 
  @override
  State<AdminPaymentSetupScreen> createState() =>
      _AdminPaymentSetupScreenState();
}
 
class _AdminPaymentSetupScreenState extends State<AdminPaymentSetupScreen> {
  bool _isLoading = false;
  bool _isSaving = false;
  bool _hasChanges = false;
  
  final _formKey = GlobalKey<FormState>();
  final _vodafoneController = TextEditingController();
  final _instapayController = TextEditingController();
  final _fawryController = TextEditingController();
  final _bankController = TextEditingController();
  final _instructionsController = TextEditingController();
  final _platformFeeController = TextEditingController();
 
  final _paymobSecretKeyController = TextEditingController();
  final _paymobApiKeyController = TextEditingController();
  final _paymobHmacController = TextEditingController();
  final _paymobCardIntegrationController = TextEditingController();
  final _paymobWalletIntegrationController = TextEditingController();
  final _paymobKioskIntegrationController = TextEditingController();
  final _paymobIframeController = TextEditingController();
 
  final Map<String, bool> _methodEnabled = {
    'vodafone': true,
    'instapay': true,
    'fawry': false,
    'bank': false,
    'paymob': true,
  };

  Future<bool> _showUnsavedDialog() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: isDark ? AppTheme.surfaceDark : Colors.white,
          title: const Text('تنبيه: تغييرات غير محفوظة'),
          content: const Text('لديك بيانات لم يتم حفظها بعد، هل تريد الخروج وفقدان التغييرات؟'),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: isDark ? const BorderSide(color: Colors.white10) : BorderSide.none,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('بقاء'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('خروج ومسح التغييرات', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    ) ?? false;
  }
 
  @override
  void initState() {
    super.initState();
    _loadCurrentMethods();
  }
 
  @override
  void dispose() {
    _vodafoneController.dispose();
    _instapayController.dispose();
    _fawryController.dispose();
    _bankController.dispose();
    _instructionsController.dispose();
    _platformFeeController.dispose();
    _paymobSecretKeyController.dispose();
    _paymobApiKeyController.dispose();
    _paymobHmacController.dispose();
    _paymobCardIntegrationController.dispose();
    _paymobWalletIntegrationController.dispose();
    _paymobKioskIntegrationController.dispose();
    _paymobIframeController.dispose();
    super.dispose();
  }
 
  Future<void> _loadCurrentMethods() async {
    setState(() => _isLoading = true);
    try {
      final res = await Supabase.instance.client
          .from('settings')
          .select('data')
          .eq('id', 'payment_methods')
          .maybeSingle();
 
      if (res != null && res['data'] != null && mounted) {
        final data = res['data'] as Map<String, dynamic>;
        _vodafoneController.text = data['vodafone_cash'] ?? '';
        _instapayController.text = data['instapay'] ?? '';
        _fawryController.text = data['fawry_code'] ?? '';
        _bankController.text = data['bank_account'] ?? '';
        _instructionsController.text = data['payment_instructions'] ?? '';
        
        final paymob = data['paymob'] as Map<String, dynamic>? ?? {};
        _paymobSecretKeyController.text = paymob['secret_key'] ?? '';
        _paymobApiKeyController.text = paymob['api_key'] ?? '';
        _paymobHmacController.text = paymob['hmac'] ?? '';
        _paymobCardIntegrationController.text = paymob['card_integration_id']?.toString() ?? '';
        _paymobWalletIntegrationController.text = paymob['wallet_integration_id']?.toString() ?? '';
        _paymobKioskIntegrationController.text = paymob['fawry_integration_id']?.toString() ?? '';
        _paymobIframeController.text = paymob['iframe_id']?.toString() ?? '';
 
        _methodEnabled['vodafone'] = data['vodafone_enabled'] ?? true;
        _methodEnabled['instapay'] = data['instapay_enabled'] ?? true;
        _methodEnabled['fawry'] = data['fawry_enabled'] ?? false;
        _methodEnabled['bank'] = data['bank_enabled'] ?? false;
        _methodEnabled['paymob'] = data['paymob_enabled'] ?? true;
      }
      
      // Removed hardcoded fallback keys for security

      final generalRes = await Supabase.instance.client
          .from('settings')
          .select('data')
          .eq('id', 'general')
          .maybeSingle();
 
      if (generalRes != null && generalRes['data'] != null && mounted) {
        final gData = generalRes['data'] as Map<String, dynamic>;
        _platformFeeController.text = (gData['platformFeePercent'] ?? 10.0).toString();
      } else {
        _platformFeeController.text = '10.0';
      }
 
      setState(() => _hasChanges = false);
    } catch (e) {
      debugPrint('Error loading payment methods: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
 
  Future<void> _saveMethods() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
 
    setState(() => _isSaving = true);
    try {
      final Map<String, dynamic> settingsData = {
        'vodafone_cash': _vodafoneController.text.trim(),
        'vodafone_enabled': _methodEnabled['vodafone'],
        'instapay': _instapayController.text.trim(),
        'instapay_enabled': _methodEnabled['instapay'],
        'fawry_code': _fawryController.text.trim(),
        'fawry_enabled': _methodEnabled['fawry'],
        'bank_account': _bankController.text.trim(),
        'bank_enabled': _methodEnabled['bank'],
        'paymob_enabled': _methodEnabled['paymob'],
        'paymob': {
          'secret_key': _paymobSecretKeyController.text.trim(),
          'api_key': _paymobApiKeyController.text.trim(),
          'hmac': _paymobHmacController.text.trim(),
          'card_integration_id': _paymobCardIntegrationController.text.trim(),
          'wallet_integration_id': _paymobWalletIntegrationController.text.trim(),
          'fawry_integration_id': _paymobKioskIntegrationController.text.trim(),
          'iframe_id': _paymobIframeController.text.trim(),
        },
        'payment_instructions': _instructionsController.text.trim(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
 
      await Supabase.instance.client.from('settings').upsert({
        'id': 'payment_methods',
        'data': settingsData,
      });
 
      final double fee = double.tryParse(_platformFeeController.text) ?? 10.0;
      await Supabase.instance.client.from('settings').upsert({
        'id': 'general',
        'data': {'platformFeePercent': fee},
      });
 
      if (mounted) {
        setState(() => _hasChanges = false);
        _showSuccessToast();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('فشل الحفظ: ${e.toString()}'),
          backgroundColor: Colors.redAccent,
        ));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
 
  void _showSuccessToast() {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: const Row(
        children: [
          Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
          SizedBox(width: 10),
          Text('تم حفظ الإعدادات بنجاح ✅',
              style: TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
      backgroundColor: Colors.green.shade600,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.all(16),
    ));
  }
 
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
 
    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF0F4FF),
        appBar: AppBar(
          backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF0F4FF),
          elevation: 0,
          title: const Text('إعدادات الدفع والميزانية 💳', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          centerTitle: true,
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    _buildPlatformFeeCard(isDark),
                    const SizedBox(height: 20),
                    _buildSectionHeader('وسائل الدفع المتاحة للطلاب 🏦', isDark),
                    const SizedBox(height: 12),
                    _buildPaymentMethodCard(
                      isDark: isDark,
                      methodKey: 'vodafone',
                      controller: _vodafoneController,
                      label: 'فودافون كاش',
                      hint: 'رقم المحفظة',
                      icon: Icons.phone_android_rounded,
                      color: Colors.red,
                      delay: 100,
                    ),
                    const SizedBox(height: 14),
                    _buildPaymentMethodCard(
                      isDark: isDark,
                      methodKey: 'instapay',
                      controller: _instapayController,
                      label: 'إنستا باي',
                      hint: 'Address / Username',
                      icon: Icons.account_balance_rounded,
                      color: Colors.teal,
                      delay: 200,
                    ),
                    const SizedBox(height: 24),
                    _buildPaymobSection(isDark),
                    const SizedBox(height: 20),
                    _buildInstructionsCard(isDark),
                    const SizedBox(height: 32),
                    _buildSaveButton(isDark),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildPlatformFeeCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.purple.shade900, Colors.deepPurple.shade700],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: Colors.purple.withValues(alpha: 0.3), blurRadius: 15, offset: const Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.percent_rounded, color: Colors.white, size: 24),
              SizedBox(width: 12),
              Text('عمولة المنصة من المبيعات', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _platformFeeController,
                  keyboardType: TextInputType.number,
                  onChanged: (_) {
                    if (!_hasChanges) setState(() => _hasChanges = true);
                  },
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24),
                  decoration: InputDecoration(
                    suffixText: '%',
                    suffixStyle: const TextStyle(color: Colors.white70, fontSize: 18),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.1),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              const Expanded(
                flex: 2,
                child: Text(
                  'سيتم خصم هذه النسبة من كل عملية بيع لصالح المنصة، والباقي للمدرس.',
                  style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.4),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, bool isDark) {
    return Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: isDark ? Colors.white : Colors.black87));
  }
 
  Widget _buildPaymentMethodCard({
    required bool isDark,
    required String methodKey,
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required Color color,
    required int delay,
  }) {
    final isEnabled = _methodEnabled[methodKey] ?? false;
 
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isEnabled ? color.withValues(alpha: 0.2) : Colors.transparent),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 12),
              Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold))),
              Switch.adaptive(value: isEnabled, onChanged: (v) => setState(() => _methodEnabled[methodKey] = v), activeColor: color),
            ],
          ),
          if (isEnabled) ...[
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              onChanged: (_) {
                if (!_hasChanges) setState(() => _hasChanges = true);
              },
              decoration: InputDecoration(hintText: hint, filled: true, fillColor: color.withValues(alpha: 0.05), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPaymobSection(bool isDark) {
    final isEnabled = _methodEnabled['paymob'] ?? false;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.02) : Colors.white, 
        borderRadius: BorderRadius.circular(24),
        border: isEnabled ? Border.all(color: Colors.blue.withValues(alpha: 0.3)) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.payment_rounded, color: Colors.blue, size: 20),
                  SizedBox(width: 10),
                  Text('بوابة Paymob (الدفع المباشر)', style: TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              Switch.adaptive(
                value: isEnabled, 
                onChanged: (v) => setState(() => _methodEnabled['paymob'] = v),
                activeColor: Colors.blue,
              ),
            ],
          ),
          if (isEnabled) ...[
            const SizedBox(height: 20),
            _buildPaymobField(_paymobSecretKeyController, 'Secret Key (V2)', isDark, true),
            const SizedBox(height: 12),
            _buildPaymobField(_paymobApiKeyController, 'API Key (V1)', isDark, true),
            const SizedBox(height: 12),
            _buildPaymobField(_paymobHmacController, 'HMAC Secret Key', isDark, true),
            const SizedBox(height: 24),
            const Text('أرقام التكامل (Integration IDs)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _buildPaymobField(_paymobCardIntegrationController, 'بطاقة (Card)', isDark, false)),
                const SizedBox(width: 12),
                Expanded(child: _buildPaymobField(_paymobWalletIntegrationController, 'محفظة (Wallet)', isDark, false)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _buildPaymobField(_paymobKioskIntegrationController, 'كشك (Kiosk)', isDark, false)),
                const SizedBox(width: 12),
                Expanded(child: _buildPaymobField(_paymobIframeController, 'IFrame ID', isDark, false)),
              ],
            ),
          ],
        ],
      ),
    );
  }
 
  Widget _buildPaymobField(TextEditingController controller, String label, bool isDark, bool isSecret) {
    return TextField(
      controller: controller,
      obscureText: isSecret,
      onChanged: (_) {
        if (!_hasChanges) setState(() => _hasChanges = true);
      },
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
      decoration: InputDecoration(
        labelText: label, 
        labelStyle: const TextStyle(fontSize: 11),
        filled: true,
        fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.shade50,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }

  Widget _buildInstructionsCard(bool isDark) {
    return TextField(
      controller: _instructionsController,
      maxLines: 2,
      onChanged: (_) {
        if (!_hasChanges) setState(() => _hasChanges = true);
      },
      decoration: InputDecoration(labelText: 'تعليمات الدفع للطلاب', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
    );
  }

  Widget _buildSaveButton(bool isDark) {
    return ElevatedButton(
      onPressed: _isSaving ? null : _saveMethods,
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(double.infinity, 64), 
        backgroundColor: AppTheme.primaryColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        elevation: 8,
        shadowColor: AppTheme.primaryColor.withValues(alpha: 0.4),
      ),
      child: _isSaving ? const CircularProgressIndicator(color: Colors.white) : const Text('حفظ جميع الإعدادات ✅', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
    );
  }
}
