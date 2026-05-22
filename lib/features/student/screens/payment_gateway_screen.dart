import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/services/paymob_service.dart';
import '../../auth/providers/auth_provider.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

enum PaymentError {
  authenticationFailed,
  orderCreationFailed,
  paymentKeyFailed,
  networkError,
  userCancelled,
  unknown
}

class PaymentGatewayScreen extends ConsumerStatefulWidget {
  final double amount;
  final String method;
  final String? courseId;
  final String? courseName;
  final Function(bool success) onComplete;

  const PaymentGatewayScreen({
    super.key, 
    required this.amount, 
    required this.method, 
    this.courseId,
    this.courseName,
    required this.onComplete
  });

  @override
  ConsumerState<PaymentGatewayScreen> createState() => _PaymentGatewayScreenState();
}

class _PaymentGatewayScreenState extends ConsumerState<PaymentGatewayScreen> with WidgetsBindingObserver {
  bool _isProcessing = false;
  int? _currentOrderId;
  // ✅ Correct: Using provider instead of manual instantiation
  PaymobService get _paymobService => ref.read(paymobServiceProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _currentOrderId != null) {
      _verifyPaymentStatus();
    }
  }

  bool _isCompleted = false;

  Future<void> _verifyPaymentStatus() async {
    if (_isCompleted) return;
    try {
      final isPaid = await _paymobService.verifyPaymentStatus(_currentOrderId!);
      if (isPaid && mounted) {
        setState(() => _isCompleted = true);
        
        // ✅ تفعيل الكورس تلقائياً عند نجاح الدفع (بديل n8n)
        if (widget.courseId != null && widget.courseId != 'topup') {
          await ref.read(authControllerProvider.notifier).enrollInCourse(widget.courseId!, isPaid: true);
        }

        if (mounted) {
          widget.onComplete(true);
          Navigator.pop(context);
          showSuccessSnackBar(context, 'تم الدفع وتفعيل الكورس بنجاح! 🎉');
        }
      }
    } catch (e) {
      debugPrint('LifeCycle Verify Error: $e');
    }
  }

  Future<void> _startPayment() async {
    setState(() => _isProcessing = true);

    int retryCount = 0;
    const maxRetries = 2;

    while (retryCount <= maxRetries) {
      try {
        final userModel = ref.read(userModelProvider).value;
        if (userModel == null) throw PaymentError.unknown;

        final bool isCard = widget.method == 'البطاقة البنكية';
        final bool isFawry = widget.method == 'فوري' || widget.method == 'Fawry';
        final bool isWallet = !isCard && !isFawry;

        // استدعاء السيرفر الآمن لجلب كود فوري أو لينك الدفع الجاهز
        final paymentData = await _paymobService.processPayment(
          amount: widget.amount,
          courseId: widget.courseId ?? 'topup',
          userId: userModel.uid,
          courseName: widget.courseName,
          userEmail: userModel.email,
          userName: userModel.name,
          userPhone: (userModel.phone?.isEmpty ?? true) ? '01000000000' : userModel.phone!,
          isWallet: isWallet,
          isFawry: isFawry,
        );

        if (paymentData == null) {
          throw PaymentError.orderCreationFailed;
        }

        if (isFawry) {
          final fawryCode = paymentData['refCode'];
          if (fawryCode == null || fawryCode.toString().isEmpty) {
            throw 'حدث خطأ أثناء جلب كود فوري. يرجى المحاولة مرة أخرى.';
          }
          
          if (mounted) {
            _showFawryReferenceDialog(fawryCode.toString());
          }
        } else {
            final String paymentUrl = paymentData['url'] ?? '';

            if (paymentUrl.isEmpty) throw PaymentError.paymentKeyFailed;

            final Uri uri = Uri.parse(paymentUrl);
            if (await canLaunchUrl(uri)) {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
              _showSuccessPrompt();
            } else {
              throw PaymentError.networkError;
            }
        }
        break; 

      } catch (e) {
        if (retryCount == maxRetries) {
          _handlePaymentError(e);
          break;
        }
        retryCount++;
        await Future.delayed(Duration(seconds: retryCount * 2));
      }
    }

    if (mounted) setState(() => _isProcessing = false);
  }

  void _handlePaymentError(dynamic e) {
    String message = 'حدث خطأ غير متوقع';
    if (e is PaymentError) {
      switch (e) {
        case PaymentError.authenticationFailed:
          message = 'فشل المصادقة مع بوابة الدفع (تأكد من الـ API Key)';
          break;
        case PaymentError.orderCreationFailed:
          message = 'فشل إنشاء الطلب، يرجى المحاولة مرة أخرى';
          break;
        case PaymentError.networkError:
          message = 'خطأ في الاتصال بالإنترنت أو فتح البوابة';
          break;
        case PaymentError.paymentKeyFailed:
          message = 'فشل في جلب مفتاح الدفع (تأكد من معرفات التكامل IDs)';
          break;
        default:
          message = 'حدث خطأ أثناء معالجة الدفع';
      }
    } else if (e is String) {
      message = e;
    } else {
      message = e.toString();
    }
    showErrorSnackBar(context, message);
  }

  void _showFawryReferenceDialog(String refCode) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: isDark ? AppTheme.surfaceDark : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: isDark ? BorderSide(color: Colors.white.withValues(alpha: 0.1)) : BorderSide.none),
          title: Text('كود الدفع عبر فوري 🟠', style: TextStyle(fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('يرجى التوجه لأي منفذ فوري واطلب الدفع لخدمة "مدفوعات فوري" باستخدام الكود التالي:'),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.orange),
                ),
                child: Column(
                  children: [
                    SelectableText(
                      refCode,
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Colors.orange, letterSpacing: 4),
                    ),
                    const SizedBox(height: 8),
                    ElevatedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: refCode));
                        showSuccessSnackBar(context, 'تم نسخ كود الدفع');
                      },
                      icon: const Icon(Icons.copy, size: 18, color: Colors.white),
                      label: const Text('نسخ الكود', style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, elevation: 0),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text('سيتم تفعيل الرصيد تلقائياً بمجرد إتمام الدفع.', style: TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context);
                widget.onComplete(false); 
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              child: const Text('تم الحفظ، سأقوم بالدفع', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _showSuccessPrompt() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: isDark ? AppTheme.surfaceDark : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: isDark ? const BorderSide(color: Colors.white10) : BorderSide.none),
          title: Text('جاري الانتقال للدفع 💳', style: TextStyle(color: isDark ? Colors.white : Colors.black87)),
          content: const Text('تم فتح بوابة الدفع في متصفحك. يرجى إتمام العملية والعودة للتطبيق.\nسيتم تفعيل الكورس تلقائياً عند النجاح.'),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
              child: const Text('متابعة العملية', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF1F5F9),
        appBar: AppBar(
          title: const Text('بوابة الدفع الآمنة 🔒'),
          elevation: 0,
          backgroundColor: isDark ? AppTheme.backgroundDark : Colors.white,
          foregroundColor: isDark ? Colors.white : Colors.black,
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildPaymentCard(isDark),
                const SizedBox(height: 48),
                _buildSecurityBadges(isDark),
                const SizedBox(height: 48),
                _buildActionButtons(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentCard(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark ? [AppTheme.surfaceDark, AppTheme.backgroundDark] : [Colors.white, Colors.grey.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 20)],
        border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.1)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              widget.method == 'البطاقة البنكية' ? Icons.credit_card_rounded : Icons.account_balance_wallet_rounded,
              size: 50,
              color: AppTheme.primaryColor,
            ),
          ).animate().scale(duration: 600.ms, curve: Curves.easeOutBack),
          const SizedBox(height: 24),
          Text(
            widget.courseName != null ? 'إجمالي الاشتراك في: ${widget.courseName}' : 'مبلغ الدفع المطلوب',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Text(
            '${widget.amount} ج.م',
            style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, letterSpacing: 1),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.verified_rounded, color: Colors.green, size: 16),
                const SizedBox(width: 8),
                Text(
                  'وسيلة الدفع: ${widget.method}',
                  style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn().slideY(begin: 0.1);
  }

  Widget _buildSecurityBadges(bool isDark) {
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 20,
          runSpacing: 12,
          children: [
            _securityBadge(Icons.lock_rounded, 'تشفير SSL آمن'),
            _securityBadge(Icons.shield_rounded, 'حماية Paymob'),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          '🔒 جميع المعاملات تخضع لمعايير الأمان العالمية المعتمدة من البنك المركزي المصري',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade500, fontSize: 10),
        ),
      ],
    );
  }

  Widget _securityBadge(IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
      ],
    );
  }

  Widget _buildActionButtons() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 60,
          child: ElevatedButton(
            onPressed: _isProcessing ? null : _startPayment,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              elevation: 8,
              shadowColor: AppTheme.primaryColor.withValues(alpha: 0.4),
            ),
            child: _isProcessing
                ? const CircularProgressIndicator(color: Colors.white)
                : const Text('تأكيد والانتقال لصفحة الدفع 🚀', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
          ),
        ).animate().fadeIn(delay: 400.ms).slideY(begin: 0.2),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء العملية والعودة', style: TextStyle(color: Colors.grey)),
        ),
      ],
    );
  }
}
