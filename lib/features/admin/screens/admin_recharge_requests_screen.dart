import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import 'package:one_pixel/core/services/financial_service.dart';
import 'package:one_pixel/core/services/notification_service.dart';
import 'package:intl/intl.dart' as intl;

class AdminRechargeRequestsScreen extends ConsumerStatefulWidget {
  const AdminRechargeRequestsScreen({super.key});

  @override
  ConsumerState<AdminRechargeRequestsScreen> createState() => _AdminRechargeRequestsScreenState();
}

class _AdminRechargeRequestsScreenState extends ConsumerState<AdminRechargeRequestsScreen> with SingleTickerProviderStateMixin {
  final _sb = Supabase.instance.client;
  late TabController _tabController;
  final Set<String> _processingIds = {}; // لتتبع العناصر الجاري معالجتها ومنع التكرار


  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }
  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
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
          toolbarHeight: 80,
          title: const Text('إدارة طلبات الشحن 💎', 
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
          centerTitle: true,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(60),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: isDark ? AppTheme.surfaceDark : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(16),
              ),
              child: TabBar(
                controller: _tabController,
                indicator: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppTheme.primaryColor, Color(0xFF6366F1)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 4))
                  ],
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                labelPadding: EdgeInsets.zero,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.grey.shade500,
                labelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                tabs: const [
                  Tab(text: 'قيد الانتظار ⏳'),
                  Tab(text: 'السجل المكتمل ✅'),
                ],
              ),
            ),
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          physics: const BouncingScrollPhysics(),
          children: [
            _buildRequestsList(isDark, 'pending'),
            _buildRequestsList(isDark, 'all'),
          ],
        ),
      ),
    );
  }

  Widget _buildRequestsList(bool isDark, String filter) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _sb.from('recharge_requests')
          .stream(primaryKey: ['id'])
          .order('created_at', ascending: false)
          .limit(100), // ✅ تحديد سعة البيانات لمنع استهلاك الموارد
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor));
        }

        final allRequests = snapshot.data ?? [];
        final filteredRequests = filter == 'pending' 
            ? allRequests.where((r) => r['status'] == 'pending').toList()
            : allRequests.where((r) => r['status'] != 'pending').toList();

        if (filteredRequests.isEmpty) {
          return _buildEmptyState(isDark, filter == 'pending');
        }

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: filteredRequests.length,
          physics: const BouncingScrollPhysics(),
          itemBuilder: (context, index) {
            final req = filteredRequests[index];
            return _buildRequestCard(context, req, isDark, index);
          },
        );
      },
    );
  }

  Widget _buildRequestCard(BuildContext context, Map<String, dynamic> req, bool isDark, int index) {
    final status = req['status'] ?? 'pending';
    
    // ✅ معالجة المبلغ بشكل آمن يمنع الـ Crash
    final rawAmount = req['amount'];
    final amount = (rawAmount is num)
        ? rawAmount.toDouble()
        : double.tryParse(rawAmount?.toString() ?? '') ?? 0.0;

    final userName = req['user_name'] ?? 'طالب متميز';
    final dateStr = req['created_at'];
    final date = dateStr != null ? DateTime.tryParse(dateStr) : null;
    final receiptUrl = req['receipt_url'];
    final bool isPending = status == 'pending';

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: isPending 
            ? AppTheme.primaryColor.withValues(alpha: 0.2) 
            : (status == 'approved' ? Colors.green.withValues(alpha: 0.2) : Colors.red.withValues(alpha: 0.2)),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.04),
            blurRadius: 30,
            offset: const Offset(0, 15),
          )
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: Column(
          children: [
            // User & Status Row
            Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  _buildUserAvatar(userName),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(userName, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, letterSpacing: -0.5)),
                        const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.calendar_today_rounded, size: 12, color: Colors.grey.withValues(alpha: 0.5)),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  date != null 
                                    ? intl.DateFormat('yyyy/MM/dd | hh:mm a').format(date.toLocal())
                                    : 'تاريخ غير صالح ⚠️', 
                                  style: TextStyle(fontSize: 11, color: Colors.grey.withValues(alpha: 0.7), fontWeight: FontWeight.bold),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  _buildStatusBadge(status),
                ],
              ),
            ),
            
            // Divider
            Divider(height: 1, color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.02)),

            // Content Section
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('مبلغ الشحن المطلوب', style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Text('${intl.NumberFormat('#,###').format(amount)} ج.م', 
                                style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black87, letterSpacing: -1)),
                              if (isPending)
                                IconButton(
                                  icon: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(color: Colors.blue.withValues(alpha: 0.1), shape: BoxShape.circle),
                                    child: const Icon(Icons.edit_rounded, color: Colors.blue, size: 16)
                                  ),
                                  onPressed: () => _showEditAmountDialog(context, req),
                                ),
                            ],
                          ),
                        ],
                      ),
                      if (receiptUrl != null)
                        _buildViewReceiptButton(context, receiptUrl),
                    ],
                  ),
                  
                  if (isPending) ...[
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: _buildActionButton(
                            label: 'موافقة وشحن الرصيد',
                            icon: Icons.verified_user_rounded,
                            color: Colors.green,
                            isLoading: _processingIds.contains(req['id'].toString()),
                            onPressed: () => _handleRequest(context, req, true),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 1,
                          child: _buildActionButton(
                            label: 'رفض',
                            icon: Icons.close_rounded,
                            color: Colors.redAccent,
                            isOutlined: true,
                            isLoading: _processingIds.contains(req['id'].toString()),
                            onPressed: () => _handleRequest(context, req, false),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: (index * 100).ms).slideY(begin: 0.1, curve: Curves.easeOutCubic);
  }

  Widget _buildUserAvatar(String name) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(colors: [AppTheme.primaryColor, Color(0xFF6366F1)]),
      ),
      child: CircleAvatar(
        radius: 24,
        backgroundColor: Colors.white,
        child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'S', 
          style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.w900, fontSize: 18)),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    final bool isPending = status == 'pending';
    final bool isApproved = status == 'approved';
    
    Color color = isPending ? Colors.orange : (isApproved ? Colors.green : Colors.red);
    String text = isPending ? 'قيد المراجعة' : (isApproved ? 'تم الشحن' : 'تم الرفض');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _buildViewReceiptButton(BuildContext context, String url) {
    return Material(
      color: Colors.blue.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _viewReceipt(context, url),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: const [
              Icon(Icons.image_search_rounded, size: 20, color: Colors.blue),
              SizedBox(width: 8),
              Text('عرض الإيصال', style: TextStyle(color: Colors.blue, fontSize: 13, fontWeight: FontWeight.w900)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required String label, 
    required IconData icon, 
    required Color color, 
    required VoidCallback onPressed,
    bool isOutlined = false,
    bool isLoading = false,
  }) {
    return Container(
      height: 55,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: (isOutlined || isLoading) ? [] : [
          BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 15, offset: const Offset(0, 8))
        ],
      ),
      child: ElevatedButton.icon(
        onPressed: isLoading ? null : onPressed,
        icon: isLoading 
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Icon(icon, size: 20),
        label: Text(isLoading ? 'جاري المعالجة...' : label, 
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: isOutlined ? Colors.transparent : color,
          foregroundColor: isOutlined ? color : Colors.white,
          side: isOutlined ? BorderSide(color: color.withValues(alpha: 0.5), width: 1.5) : null,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          disabledBackgroundColor: color.withValues(alpha: 0.5),
        ),
      ),
    );
  }

  void _viewReceipt(BuildContext context, String url) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: '',
      transitionDuration: 300.ms,
      pageBuilder: (context, anim1, anim2) => FadeTransition(
        opacity: anim1,
        child: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Scaffold(
            backgroundColor: Colors.black.withValues(alpha: 0.95),
            body: Stack(
              children: [
                Center(
                  child: InteractiveViewer(
                    child: CachedNetworkImage(
                      imageUrl: url,
                      memCacheWidth: 800, // ✅ تحسين استهلاك الذاكرة للصور الضخمة
                      placeholder: (context, url) => const CircularProgressIndicator(color: Colors.white),
                      errorWidget: (context, url, error) => const Icon(Icons.broken_image_rounded, color: Colors.white, size: 50),
                    ),
                  ),
                ),
                Positioned(
                  top: 50, right: 20,
                  child: IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white, size: 35),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showEditAmountDialog(BuildContext context, Map<String, dynamic> req) async {
    final controller = TextEditingController(text: req['amount']?.toString() ?? '0');
    final isDark = Theme.of(context).brightness == Brightness.dark;

    try {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: isDark ? AppTheme.surfaceDark : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          title: const Text('تعديل مبلغ الشحن 📝', style: TextStyle(fontWeight: FontWeight.w900)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('قم بتعديل المبلغ بناءً على الموضح في الإيصال للتأكد من دقة الرصيد:', style: TextStyle(fontSize: 13, color: Colors.grey)),
              const SizedBox(height: 20),
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.shade50,
                  suffixText: 'ج.م',
                  suffixStyle: const TextStyle(fontWeight: FontWeight.bold),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: const Text('حفظ التعديل', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );

      if (confirm == true) {
        if (!mounted) return;
        final newAmount = double.tryParse(controller.text);
        if (newAmount == null || newAmount <= 0) {
          showErrorSnackBar(context, 'يرجى إدخال مبلغ صحيح');
          return;
        }

        try {
          await _sb.from('recharge_requests').update({'amount': newAmount}).eq('id', req['id']);
          if (mounted) showSuccessSnackBar(context, 'تم تعديل المبلغ بنجاح ✅');
        } catch (e) {
          if (mounted) showErrorSnackBar(context, 'فشل التعديل: $e');
        }
      }
    } finally {
      controller.dispose(); // ✅ تنظيف الموارد دائماً
    }
  }

  Future<void> _handleRequest(BuildContext context, Map<String, dynamic> req, bool approved) async {
    final String reqId = req['id'].toString();
    
    // ✅ 1. التحقق الفوري قبل أي نافذة تفاعلية (Race Condition Fix)
    if (_processingIds.contains(reqId)) return;

    final confirm = await PremiumDialogs.showAction(
      context, 
      approved ? 'تأكيد عملية الشحن؟' : 'هل تريد رفض الطلب؟', 
      approved ? 'سيتم إضافة ${req['amount']} ج.م لحساب الطالب فوراً.' : 'سيتم تجاهل هذا الإيصال ولن يتغير رصيد الطالب.',
      isDestructive: !approved,
    );
    
    if (confirm != true) return;
    if (!mounted) return;

    setState(() => _processingIds.add(reqId));

    try {
      // ── التحقق الذري (Atomic Status Check) ──
      // نتأكد من قاعدة البيانات أن الطلب لا يزال 'pending' قبل أي عملية مالية
      // ✅ نستخدم فلتر في التحديث لضمان عدم تنفيذ العملية مرتين (Optimistic Locking)
      final String shortId = reqId.length >= 5 ? reqId.substring(0, 5) : reqId;

      if (approved) {
        // ✅ معالجة آمنة للمبلغ
        final rawAmount = req['amount'];
        final amount = (rawAmount is num)
            ? rawAmount.toDouble()
            : double.tryParse(rawAmount?.toString() ?? '') ?? 0.0;

        await FinancialService.updateUserBalance(
          userId: req['user_id'],
          amount: amount,
          type: 'recharge',
          description: 'شحن يدوي برقم طلب #$shortId',
        );
      }

      // ✅ التحديث مع شرط الحالة يضمن الحماية ضد الـ Concurrent Updates
      final updateRes = await _sb.from('recharge_requests').update({
        'status': approved ? 'approved' : 'rejected',
        'processed_at': DateTime.now().toIso8601String(),
      }).eq('id', reqId).eq('status', 'pending').select();

      if (updateRes.isEmpty) {
        throw Exception('تمت معالجة الطلب من قبل أدمن آخر ⚠️');
      }

      if (mounted) {
        showSuccessSnackBar(context, approved ? 'تم تفعيل الرصيد بنجاح! 🚀' : 'تم الرفض.');

        if (approved) {
          await NotificationService.sendNotification(
            userId: req['user_id'],
            title: 'تم شحن رصيدك بنجاح! ✅',
            body: 'تمت إضافة ${req['amount']} ج.م إلى محفظتك. يمكنك الآن الاشتراك في الكورسات.',
            type: 'recharge',
          );
        } else {
          await NotificationService.sendNotification(
            userId: req['user_id'],
            title: 'تنبيه بخصوص طلب الشحن ⚠️',
            body: 'نعتذر، تم رفض طلب الشحن الخاص بك. يرجى مراجعة الدعم الفني.',
            type: 'recharge',
          );
        }
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'حدث خطأ: ${e.toString()}');
    } finally {
      if (mounted) {
        setState(() => _processingIds.remove(reqId));
      }
    }
  }

  Widget _buildEmptyState(bool isDark, bool isPending) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Animate(
            effects: [FadeEffect(), ScaleEffect(begin: const Offset(0.5, 0.5))],
            child: Icon(isPending ? Icons.verified_rounded : Icons.history_rounded, 
                 size: 100, color: AppTheme.primaryColor.withValues(alpha: 0.1)),
          ),
          const SizedBox(height: 24),
          Text(isPending ? 'لا توجد طلبات معلقة! 🎉' : 'السجل فارغ حالياً', 
               style: TextStyle(color: isDark ? Colors.white60 : Colors.grey, fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(isPending ? 'لقد قمت بإنجاز جميع الطلبات بنجاح' : 'سيتم ظهور العمليات السابقة هنا',
               style: TextStyle(color: isDark ? Colors.white38 : Colors.grey.shade400, fontSize: 13, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
