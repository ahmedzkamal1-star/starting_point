import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/services/security_service.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import '../../auth/providers/auth_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SecuritySettingsScreen extends ConsumerStatefulWidget {
  const SecuritySettingsScreen({super.key});

  @override
  ConsumerState<SecuritySettingsScreen> createState() => _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState extends ConsumerState<SecuritySettingsScreen> {
  bool _isSecure = true;
  String _deviceId = 'جاري التحميل...';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSecurityInfo();
  }

  Future<void> _loadSecurityInfo() async {
    final secure = await SecurityService.isDeviceSecure();
    final id = await SecurityService.getDeviceId();
    if (mounted) {
      setState(() {
        _isSecure = secure;
        _deviceId = id;
        _isLoading = false;
      });
    }
  }

  Future<void> _resetPassword() async {
    final email = Supabase.instance.client.auth.currentUser?.email;
    if (email == null) {
      showErrorSnackBar(context, 'لم يتم العثور على بريد إلكتروني مرتبط بهذا الحساب 🛑');
      return;
    }

    // تأكيد قبل الإرسال لضمان تجربة مستخدم أفضل
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('إعادة تعيين كلمة المرور 🔐'),
          content: Text('هل تريد إرسال رابط إعادة تعيين كلمة المرور إلى البريد الإلكتروني التالي؟\n\n$email'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
              child: const Text('إرسال الآن', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;

    try {
      await ref.read(authControllerProvider.notifier).resetPassword(email);
      if (mounted) {
        showSuccessSnackBar(context, 'تم إرسال رابط إعادة تعيين كلمة المرور بنجاح! تفقد بريدك الإلكتروني 📧');
      }
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, 'حدث خطأ أثناء الإرسال. يرجى المحاولة لاحقاً.');
      }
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
          title: const Text('الأمان والحماية 🛡️'),
          elevation: 0,
        ),
        body: _isLoading 
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSecurityStatusCard(isDark),
                  const SizedBox(height: 32),
                  _buildSectionTitle('إدارة الحساب'),
                  const SizedBox(height: 16),
                  () {
                    final user = Supabase.instance.client.auth.currentUser;
                    final identities = user?.identities ?? [];
                    final isGoogle = identities.any((id) => id.provider == 'google') || 
                                     user?.appMetadata['provider'] == 'google';
                    
                    if (isGoogle) {
                      return Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: Colors.blue.withValues(alpha: 0.1)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white, 
                                shape: BoxShape.circle, 
                                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 5)]
                              ),
                              child: const Icon(Icons.account_circle_rounded, color: Colors.blue, size: 24),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'حساب مرتبك بجوجل 🔗', 
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.blue)
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'أنت مسجل دخول عبر جوجل، لذا يتم إدارة كلمة المرور والأمان مباشرة من إعدادات حسابك في جوجل.',
                                    style: TextStyle(fontSize: 11, color: isDark ? Colors.white70 : Colors.black87),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    } else {
                      return _buildSecurityOption(
                        title: 'تغيير كلمة المرور',
                        subtitle: 'سيتم إرسال رابط التغيير لبريدك الإلكتروني',
                        icon: Icons.lock_reset_rounded,
                        color: Colors.orange,
                        onTap: _resetPassword,
                        isDark: isDark,
                      );
                    }
                  }(),
                  const SizedBox(height: 16),
                  _buildSectionTitle('بيانات الجهاز'),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('معرف الجهاز الحالي:', style: TextStyle(fontSize: 12, color: Colors.grey)),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: SelectableText(
                            _deviceId,
                            textAlign: TextAlign.left, // Device IDs are usually English
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Icon(Icons.info_outline_rounded, size: 16, color: AppTheme.primaryColor),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'هذا المعرف يستخدم لربط حسابك بجهازك الحالي لضمان الأمان.',
                                style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : Colors.black54),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                  Center(
                    child: Text(
                      'جميع البيانات محمية بتقنيات التشفير الحديثة 🔒',
                      style: TextStyle(color: Colors.grey, fontSize: 11),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // ✅ [SECURITY] Test button only for admins
                  if (ref.read(userModelProvider).valueOrNull?.role == 'admin')
                    Center(
                      child: TextButton(
                        onPressed: () async {
                          final supabase = Supabase.instance.client;
                          try {
                            await supabase.functions.invoke('admin-telegram-bot', body: {
                              'type': 'cheat_attempt',
                              'student_name': 'تجربة (موبايل)',
                              'cheat_type': 'تجربة نظام التنبيهات',
                              'violation_count': 1
                            });
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('✅ تم إرسال تنبيه تجريبي لتليجرام')),
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('❌ فشل الإرسال. يرجى المحاولة لاحقاً.')),
                              );
                            }
                          }
                        },
                        child: Text(
                          '🚨 تجربة نظام التنبيهات (للأدمن فقط)',
                          style: TextStyle(color: Colors.red.withOpacity(0.5), fontSize: 12),
                        ),
                      ),
                    ),
                ],
              ),
            ),
      ),
    );
  }

  Widget _buildSecurityStatusCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: _isSecure 
            ? [Colors.green.shade700, Colors.green.shade400]
            : [Colors.red.shade700, Colors.red.shade400],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: (_isSecure ? Colors.green : Colors.red).withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _isSecure ? Icons.verified_user_rounded : Icons.gpp_bad_rounded,
              color: Colors.white,
              size: 40,
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isSecure ? 'جهازك محمي تماماً' : 'تنبيه أمني!',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                ),
                Text(
                  _isSecure ? 'نظام الحماية الذكي يعمل بفعالية' : 'تم اكتشاف تهديدات أمنية على هذا الجهاز',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().scale(delay: 200.ms);
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
    );
  }

  Widget _buildSecurityOption({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 24),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 11)),
      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
      tileColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }
}
