import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';

import 'package:one_pixel/core/theme/app_design_system.dart';
import 'package:one_pixel/core/widgets/app_design_components.dart';
import 'package:one_pixel/features/auth/providers/auth_provider.dart';
import 'package:one_pixel/features/auth/models/user_model.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/features/student/screens/payment_gateway_screen.dart';
import 'package:one_pixel/core/services/financial_service.dart';
import 'package:one_pixel/core/services/storage_service.dart';
import 'package:one_pixel/core/services/local_db_service.dart';
import 'package:one_pixel/core/theme/app_theme.dart';

// Provider لجلب إعدادات التطبيق (لربط حالة الأزرار)
final appSettingsProvider = StreamProvider.autoDispose<Map<String, dynamic>>((ref) {
  return Supabase.instance.client
      .from('settings')
      .stream(primaryKey: ['id'])
      .eq('id', 'payment_methods')
      .map((data) => data.isNotEmpty ? data.first['data'] : {});
});

final userTransactionsProvider = StreamProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, userId) {
  return FinancialService.watchTransactions(userId);
});

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  final _codeController = TextEditingController();
  bool _isLoading = false;
  bool _isUploadingReceipt = false;
  
  // متغيرات لتخزين البيانات القادمة من الأدمن
  String vodafoneCashNumber = '010XXXXXXXX';
  String instaPayAddress = '';
  String _paymentInstructions = '';

  @override
  void initState() {
    super.initState();
    _loadPaymentSettings();
  }

  Future<void> _loadPaymentSettings() async {
    try {
      final res = await Supabase.instance.client
          .from('settings')
          .select('data')
          .eq('id', 'payment_methods')
          .maybeSingle();

      if (res != null && res['data'] != null) {
        final data = res['data'] as Map<String, dynamic>;
        if (mounted) {
          setState(() {
            vodafoneCashNumber = data['vodafone_cash']?.toString() ?? '010XXXXXXXX';
            instaPayAddress = data['instapay']?.toString() ?? '';
            _paymentInstructions = data['payment_instructions']?.toString() ?? '';
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading settings: $e');
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userModelProvider).value;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          title: const Text('المحفظة الذكية 📁', style: TextStyle(fontWeight: FontWeight.bold)),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: RefreshIndicator(
          onRefresh: () async => ref.invalidate(userModelProvider),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildBalanceCard(context, user),
                const SizedBox(height: 32),
                _buildSectionHeader('شحن الرصيد ⚡'),
                const SizedBox(height: 16),
                _buildRedeemSection(),
                const SizedBox(height: 32),
                _buildSectionHeader('طرق دفع أخرى 💳'),
                const SizedBox(height: 16),
                _buildPaymentMethods(isDark),
                const SizedBox(height: 32),
                _buildSectionHeader('سجل المعاملات 📜'),
                const SizedBox(height: 16),
                _buildTransactionHistory(user),
                const SizedBox(height: 50),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBalanceCard(BuildContext context, UserModel? user) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primaryColor, Colors.indigo.shade700],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(color: AppTheme.primaryColor.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 10)),
        ],
      ),
      child: Column(
        children: [
          const Text('الرصيد المتاح', style: TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('${user?.balance ?? 0.0}', style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w900)),
              const SizedBox(width: 8),
              const Text('ج.م', style: TextStyle(color: Colors.white70, fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(12)),
            child: const Text('آمن ومحمي 🔒', style: TextStyle(color: Colors.white60, fontSize: 10)),
          ),
        ],
      ),
    ).animate().fadeIn().scale();
  }

  Widget _buildRedeemSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark ? Colors.white.withOpacity(0.05) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          if (Theme.of(context).brightness == Brightness.light)
            BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10),
        ],
      ),
      child: Column(
        children: [
          TextField(
            controller: _codeController,
            decoration: InputDecoration(
              hintText: 'أدخل كود الشحن',
              prefixIcon: const Icon(Icons.qr_code_rounded, color: AppTheme.primaryColor),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              filled: true,
              fillColor: Theme.of(context).brightness == Brightness.dark ? Colors.white10 : Colors.grey.shade50,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _redeemCode,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _isLoading 
                ? const CircularProgressIndicator(color: Colors.white) 
                : const Text('شحن الكود الآن', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentMethods(bool isDark) {
    return ref.watch(appSettingsProvider).when(
      data: (settings) {
        final bool isVodafoneEnabled = settings['vodafone_enabled'] == true;
        final bool isPaymobEnabled = settings['paymob_enabled'] == true;
        final bool isInstaPayEnabled = settings['instapay_enabled'] == true;

        return Column(
          children: [
            if (isVodafoneEnabled)
              _buildPaymentTile(
                'تحويل فودافون كاش',
                'إيداع يدوي عبر رقم المحفظة',
                Icons.phonelink_ring_rounded,
                Colors.red,
                () => _showManualRecharge('Vodafone Cash'),
                isDark,
              ),
            if (isPaymobEnabled) ...[
              _buildPaymentTile(
                'بطاقة بنكية (Visa/Mastercard)',
                'شحن آمن وفوري عبر Paymob',
                Icons.credit_card_rounded,
                Colors.blue,
                () => _showAmountDialog('Card'),
                isDark,
              ),
              _buildPaymentTile(
                'محفظة إلكترونية (آلي)',
                'شحن تلقائي عبر أي محفظة كاش',
                Icons.account_balance_wallet_rounded,
                Colors.orange,
                () => _showAmountDialog('Wallet'),
                isDark,
              ),
              _buildPaymentTile(
                'فوري (Fawry Pay)',
                'الدفع عبر منافذ فوري',
                Icons.bolt_rounded,
                Colors.amber.shade700,
                () => _showAmountDialog('Fawry'),
                isDark,
              ),
            ],
            if (isInstaPayEnabled)
              _buildPaymentTile(
                'تحويل InstaPay',
                'إيداع يدوي عبر التطبيق',
                Icons.account_balance_rounded,
                Colors.teal,
                () => _showManualRecharge('InstaPay'),
                isDark,
              ),
            _buildPaymentTile(
              'إرسال إيصال يدوي 📄',
              _isUploadingReceipt ? 'جاري الرفع...' : 'صور الإيصال وأرسله للمراجعة',
              Icons.cloud_upload_rounded,
              AppTheme.primaryColor,
              _isUploadingReceipt ? () {} : _pickAndSubmitReceipt,
              isDark,
            ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => const Center(child: Text('خطأ في تحميل وسائل الدفع')),
    );
  }

  Widget _buildPaymentTile(String title, String subtitle, IconData icon, Color color, VoidCallback onTap, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.02) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade100),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: color, size: 22),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Text(subtitle, style: TextStyle(fontSize: 11, color: Colors.grey[500])),
        trailing: const Icon(Icons.chevron_left_rounded, size: 20),
      ),
    );
  }

  Widget _buildTransactionHistory(UserModel? user) {
    if (user == null) return const SizedBox.shrink();
    
    final transactionsAsync = ref.watch(userTransactionsProvider(user.uid));

    return transactionsAsync.when(
      loading: () => const Center(child: Padding(
        padding: EdgeInsets.all(20),
        child: CircularProgressIndicator(),
      )),
      error: (e, _) => Center(child: Text('فشل تحميل السجل: $e')),
      data: (transactions) {
        if (transactions.isEmpty) return _buildEmptyHistory();

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: transactions.length,
          itemBuilder: (context, index) => _buildTxItem(transactions[index]),
        );
      },
    );
  }

  Widget _buildTxItem(Map<String, dynamic> tx) {
    final isRecharge = tx['type'] == 'recharge';
    final color = isRecharge ? Colors.green : Colors.red;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark ? Colors.white.withOpacity(0.02) : Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(isRecharge ? Icons.add_circle_outline_rounded : Icons.shopping_cart_outlined, color: color),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tx['description'] ?? (isRecharge ? 'شحن رصيد' : 'شراء محتوى'), style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(_formatDate(tx['timestamp']), style: TextStyle(fontSize: 10, color: Colors.grey[500])),
              ],
            ),
          ),
          Text('${isRecharge ? '+' : '-'}${tx['amount']} ج.م', style: TextStyle(color: color, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold));
  }

  Widget _buildEmptyHistory() {
    return Center(
      child: Column(
        children: [
          Icon(Icons.history_rounded, size: 40, color: Colors.grey.withOpacity(0.3)),
          const SizedBox(height: 8),
          const Text('لا توجد معاملات بعد', style: TextStyle(color: Colors.grey, fontSize: 12)),
        ],
      ),
    );
  }

  Future<void> _redeemCode() async {
    final user = ref.read(userModelProvider).valueOrNull;
    if (user == null) return;

    final code = _codeController.text.trim().toUpperCase();
    if (code.isEmpty) return;

    setState(() => _isLoading = true);
    try {
      final result = await FinancialService.redeemCode(userId: user.uid, code: code);

      if (!mounted) return;

      if (result['success'] == true) {
        PremiumDialogs.showSuccess(context, 'تم شحن ${result['amount']} ج.م بنجاح! 🎉');
        _codeController.clear();
        ref.invalidate(userModelProvider);
      } else {
        showErrorSnackBar(context, result['message'] ?? 'الكود غير صالح');
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'خطأ في الاتصال');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showManualRecharge(String method) {
    final number = method == 'Vodafone Cash' ? vodafoneCashNumber : instaPayAddress;
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          title: Text(method),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('يرجى التحويل إلى الحساب التالي:'),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.grey.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SelectableText(number, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    IconButton(icon: const Icon(Icons.copy), onPressed: () => Clipboard.setData(ClipboardData(text: number))),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text('بعد التحويل، قم برفع صورة الإيصال ليتم تفعيل رصيدك.', style: TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق'))],
        ),
      ),
    );
  }

  void _showAmountDialog(String method) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          title: const Text('أدخل المبلغ'),
          content: TextField(controller: controller, keyboardType: TextInputType.number, decoration: const InputDecoration(suffixText: 'ج.م')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () {
                final amount = double.tryParse(controller.text);
                if (amount != null && amount > 0) {
                  Navigator.pop(context);
                  _navigateToGateway(amount, method);
                }
              },
              child: const Text('متابعة'),
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToGateway(double amount, String method) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PaymentGatewayScreen(
          amount: amount,
          method: method,
          onComplete: (success) {
            if (success) ref.invalidate(userModelProvider);
          },
        ),
      ),
    );
  }

  Future<void> _pickAndSubmitReceipt() async {
    final amountController = TextEditingController();
    final txIdController = TextEditingController();
    
    final Map<String, dynamic>? data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('تفاصيل التحويل 💰', style: TextStyle(fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('يرجى إدخال المبلغ ورقم العملية (Transaction ID) بدقة لمنع تكرار الإيصالات:', style: TextStyle(fontSize: 13, color: Colors.grey)),
                const SizedBox(height: 20),
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                  decoration: InputDecoration(
                    labelText: 'المبلغ المحول',
                    suffixText: 'ج.م',
                    filled: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: txIdController,
                  keyboardType: TextInputType.text,
                  decoration: InputDecoration(
                    labelText: 'رقم العملية (إلزامي)',
                    filled: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () {
                final val = double.tryParse(amountController.text);
                final txId = txIdController.text.trim();
                if (val != null && val > 0 && txId.isNotEmpty) {
                  Navigator.pop(context, {'amount': val, 'txId': txId});
                } else {
                  showErrorSnackBar(context, 'يرجى إدخال مبلغ صحيح ورقم العملية');
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              child: const Text('متابعة لاختيار الصورة', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );

    if (data == null) return;
    final amount = data['amount'] as double;
    final txId = data['txId'] as String;

    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    
    if (image != null) {
      setState(() => _isUploadingReceipt = true);
      try {
        final bytes = await image.readAsBytes();
        final fileName = 'receipt_${DateTime.now().millisecondsSinceEpoch}.jpg';
        final url = await StorageService().uploadData(bytes, 'financial/receipts/$fileName');
        
        if (url != null && mounted) {
          final user = ref.read(userModelProvider).valueOrNull;
          if (user != null) {
            await FinancialService.submitRechargeRequest(
              userId: user.uid,
              userName: user.name,
              amount: amount,
              receiptUrl: url,
              transactionId: txId,
            );
            if (mounted) PremiumDialogs.showSuccess(context, 'تم إرسال الإيصال بنجاح! 🎉 رقم العملية: $txId');
          }
        }
      } catch (e) {
        if (mounted) showErrorSnackBar(context, 'فشل الرفع');
      } finally {
        if (mounted) setState(() => _isUploadingReceipt = false);
      }
    }
  }

  String _formatDate(String? timestamp) {
    if (timestamp == null) return '';
    final date = DateTime.parse(timestamp).toLocal();
    return '${date.day}/${date.month} - ${date.hour}:${date.minute}';
  }
}
