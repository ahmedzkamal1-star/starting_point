import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/models/user_model.dart';
import '../theme/app_theme.dart';

// ✅ مزود لبيانات الأمان مع جلب فوري (REST) لتجنب التعليق على المزامنة الحية
final securitySettingsProvider = StreamProvider<Map<String, dynamic>?>((ref) async* {
  Map<String, dynamic>? currentSettings;
  try {
    currentSettings = await Supabase.instance.client
        .from('settings')
        .select()
        .eq('id', 'security')
        .maybeSingle()
        .timeout(const Duration(seconds: 4));
  } catch (e) {
    debugPrint('Initial settings fetch error: $e');
  }
  
  yield currentSettings; // يفك التعليق فوراً

  try {
    yield* Supabase.instance.client
        .from('settings')
        .stream(primaryKey: ['id'])
        .eq('id', 'security')
        .map((list) {
      if (list.isNotEmpty) return list.first;
      return currentSettings;
    });
  } catch (e) {
    debugPrint('Settings stream error: $e');
  }
});

// ✅ مراقب حي (Live Stream) لملف المستخدم لمعرفة حالة التجميد والموافقة فورياً
final liveUserProfileProvider = StreamProvider<Map<String, dynamic>?>((ref) {
  final uid = Supabase.instance.client.auth.currentUser?.id;
  if (uid == null) return Stream.value(null);
  return Supabase.instance.client
      .from('profiles')
      .stream(primaryKey: ['id'])
      .eq('id', uid)
      .map((list) => list.isNotEmpty ? list.first : null);
});

class UserStatusGuard extends ConsumerWidget {
  final Widget child;
  const UserStatusGuard({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(userModelProvider);
    final liveProfileAsync = ref.watch(liveUserProfileProvider);

    return userAsync.when(
      data: (user) {
        if (user == null) return child; 

        // 1. حسابات الإدمن مستثناة من القيود
        if (user.role == UserRole.admin) return child;

        // 2. التحقق من وضع الصيانة باستخدام المزود الجديد
        final settingsAsync = ref.watch(securitySettingsProvider);
        
        return settingsAsync.when(
          loading: () => const Scaffold(backgroundColor: Color(0xFF0F172A), body: Center(child: CircularProgressIndicator())),
          error: (_, __) => child, // تجاوز في حال الخطأ
          data: (data) {
            final isMaintenance = data?['maintenance_mode'] ?? data?['maintenanceMode'] ?? false;
            
            if (isMaintenance) {
              return LockScreenWidget(
                icon: Icons.engineering_rounded,
                title: 'المنصة تحت الصيانة 🛠️',
                message: 'نقوم الآن بإجراء بعض التحسينات لنمنحك تجربة أفضل. نراك قريباً جداً!',
                showLogout: true,
                ref: ref,
              );
            }

            // استخدام البيانات الحية إذا كانت متوفرة لتفادي اللاج
            final liveData = liveProfileAsync.valueOrNull;
            final isApproved = liveData != null ? (liveData['is_approved'] == true) : user.isApproved;
            final isFrozen = liveData != null ? (liveData['is_frozen'] == true) : user.isFrozen;

            // 3. التحقق من الموافقة للمعلمين فقط (الطلاب والأدمن يدخلون دائماً)
            if (user.role == UserRole.teacher && !isApproved) {
              return LockScreenWidget(
                icon: Icons.hourglass_top_rounded,
                title: 'حسابك قيد المراجعة ⏳',
                message: 'جارٍ مراجعة بياناتك من قبل الإدارة. سيتم إدخالك تلقائياً فور الموافقة.',
                showLogout: true,
                ref: ref,
              );
            }

            // 4. التحقق من التجميد
            if (isFrozen) {
              return LockScreenWidget(
                icon: Icons.ac_unit_rounded,
                title: 'تم تجميد الحساب ❄️',
                message: 'عذراً، تم تجميد حسابك مؤقتاً. يرجى التواصل مع الدعم الفني للاستفسار.',
                showLogout: true,
                showSupport: true,
                ref: ref,
              );
            }

            return child;
          },
        );
      },
      loading: () => const Scaffold(backgroundColor: Color(0xFF0F172A), body: Center(child: CircularProgressIndicator())),
      error: (_, __) => child,
    );
  }
}

/// تم فصل شاشة القفل لتحسين الأداء ولتكون أكثر استقلالية
class LockScreenWidget extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final bool showLogout;
  final bool showSupport;
  final WidgetRef ref;

  const LockScreenWidget({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.ref,
    this.showLogout = false,
    this.showSupport = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea( // إضافة SafeArea لمنع التداخل مع الكاميرا
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 80, color: AppTheme.primaryColor),
                const SizedBox(height: 24),
                Text(
                  title,
                  style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 16, height: 1.5),
                ),
                const SizedBox(height: 32),
                if (showSupport)
                  ElevatedButton.icon(
                    onPressed: () {
                      // Navigate to support or open WhatsApp
                    },
                    icon: const Icon(Icons.support_agent),
                    label: const Text('تواصل مع الدعم الفني'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                  ),
                if (showLogout)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: OutlinedButton.icon(
                      onPressed: () => ref.read(authControllerProvider.notifier).logout(),
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      label: const Text('تسجيل الخروج من هذا الحساب'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                        side: const BorderSide(color: Colors.redAccent),
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
