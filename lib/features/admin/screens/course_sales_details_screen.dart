import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart' as intl;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import '../../courses/models/course_model.dart';

class CourseSalesDetailsScreen extends StatefulWidget {
  final CourseModel course;
  final bool isTeacherView;
  const CourseSalesDetailsScreen({super.key, required this.course, this.isTeacherView = false});

  @override
  State<CourseSalesDetailsScreen> createState() => _CourseSalesDetailsScreenState();
}

class _CourseSalesDetailsScreenState extends State<CourseSalesDetailsScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _sales = [];
  double _totalRevenue = 0;
  double _adminProfit = 0;
  double _teacherNet = 0;
  int _paidCount = 0;
  int _freeCount = 0;

  @override
  void initState() {
    super.initState();
    _fetchSalesData();
  }

  Future<void> _fetchSalesData() async {
    try {
      // ✅ [SECURITY] Column-level access control: teachers only see their own data
      final columns = widget.isTeacherView 
          ? 'amount, teacher_net, student_name, timestamp' 
          : 'amount, platform_fee, teacher_net, student_name, timestamp';

      final response = await Supabase.instance.client
          .from('transactions')
          .select(columns)
          .eq('item_id', widget.course.id)
          .order('timestamp', ascending: false)
          .limit(100); // ✅ [SECURITY] Pagination: prevent mass data fetching

      final List<Map<String, dynamic>> data = List<Map<String, dynamic>>.from(response);
      
      double total = 0;
      double admin = 0;
      double teacher = 0;
      int paid = 0;
      int free = 0;

      for (var sale in data) {
        final amt = (sale['amount'] ?? 0).toDouble();
        total += amt;
        admin += (sale['platform_fee'] ?? 0).toDouble();
        teacher += (sale['teacher_net'] ?? 0).toDouble();
        if (amt > 0) {
          paid++;
        } else {
          free++;
        }
      }

      if (mounted) {
        setState(() {
          _sales = data;
          _totalRevenue = total;
          _adminProfit = admin;
          _teacherNet = teacher;
          _paidCount = paid;
          _freeCount = free;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          // ✅ [SECURITY] Hide technical error details from UI
          const SnackBar(content: Text('حدث خطأ أثناء تحميل البيانات. يرجى المحاولة لاحقاً.')),
        );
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
          title: const Text('التفاصيل والتقارير المالية 📊', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          elevation: 0,
          backgroundColor: Colors.transparent,
          foregroundColor: isDark ? Colors.white : Colors.black87,
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor))
            : RefreshIndicator(
                color: AppTheme.primaryColor,
                onRefresh: _fetchSalesData,
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildCourseHeader(isDark),
                            const SizedBox(height: 24),
                            _buildSummaryGrid(isDark),
                            const SizedBox(height: 32),
                            const Text('سجل المشتركين والعمليات 👥', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                            const SizedBox(height: 4),
                            Text(
                              'توضيح كامل للطلاب المشتركين بالدفع أو الكورسات المجانية/الكوبونات',
                              style: TextStyle(fontSize: 12, color: isDark ? Colors.white38 : Colors.grey.shade600),
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),
                    _sales.isEmpty
                        ? const SliverFillRemaining(child: Center(child: Text('لا توجد اشتراكات أو مبيعات لهذا الكورس بعد.')))
                        : SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) => _buildSaleTile(_sales[index], isDark)
                                  .animate()
                                  .fadeIn(delay: (index * 50).ms, duration: 300.ms)
                                  .slideY(begin: 0.1, end: 0),
                              childCount: _sales.length,
                            ),
                          ),
                    const SliverPadding(padding: EdgeInsets.only(bottom: 60)),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildCourseHeader(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark 
            ? [AppTheme.surfaceDark, AppTheme.backgroundDark]
            : [AppTheme.primaryColor.withValues(alpha: 0.05), Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.15), width: 1.5),
        boxShadow: [
          BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.05), blurRadius: 30, offset: const Offset(0, 15)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 80, height: 80,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 15)],
              image: widget.course.coverImageUrl != null 
                  ? DecorationImage(image: NetworkImage(widget.course.coverImageUrl!), fit: BoxFit.cover)
                  : null,
              color: Colors.grey.withValues(alpha: 0.1),
            ),
            child: widget.course.coverImageUrl == null ? const Icon(Icons.book, size: 32) : null,
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                  child: const Text('كورس نشط 🟢', style: TextStyle(color: AppTheme.primaryColor, fontSize: 10, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 8),
                Text(widget.course.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: -0.5)),
                Text('المعلم: ${widget.course.teacherName ?? "غير محدد"}', style: TextStyle(fontSize: 12, color: isDark ? Colors.white38 : Colors.grey.shade600, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryGrid(bool isDark) {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.15,
      children: [
        _buildStatCard('إجمالي الطلاب', '${_sales.length}', Icons.people_alt, Colors.blue, isDark),
        _buildStatCard('الاشتراكات المدفوعة', '$_paidCount', Icons.monetization_on_rounded, Colors.green, isDark),
        _buildStatCard('الاشتراكات المجانية', '$_freeCount', Icons.card_giftcard_rounded, Colors.teal, isDark),
        _buildStatCard(
          widget.isTeacherView ? 'صافي أرباحك' : 'صافي ربح المدرس', 
          '${_teacherNet.toInt()} ج.م', 
          Icons.person, 
          Colors.orange, 
          isDark
        ),
        if (!widget.isTeacherView)
          _buildStatCard('إجمالي الدخل', '${_totalRevenue.toInt()} ج.م', Icons.payments, Colors.indigo, isDark),
        if (!widget.isTeacherView)
          _buildStatCard('أرباح الإدارة', '${_adminProfit.toInt()} ج.م', Icons.admin_panel_settings, Colors.purple, isDark),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark 
            ? [color.withValues(alpha: 0.15), color.withValues(alpha: 0.02)]
            : [color.withValues(alpha: 0.08), Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withValues(alpha: 0.2), width: 1.5),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.05), blurRadius: 20, offset: const Offset(0, 10)),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            bottom: -15, left: -15,
            child: Icon(icon, size: 70, color: color.withValues(alpha: 0.04)),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const Spacer(),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value, 
                    style: TextStyle(
                      fontWeight: FontWeight.w900, 
                      fontSize: 22, 
                      color: isDark ? Colors.white : Colors.black87,
                      letterSpacing: -0.5
                    )
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label, 
                  style: TextStyle(
                    fontSize: 11, 
                    color: isDark ? Colors.white38 : Colors.grey.shade600, 
                    fontWeight: FontWeight.bold
                  )
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaleTile(Map<String, dynamic> sale, bool isDark) {
    final date = DateTime.parse(sale['timestamp']).toLocal();
    final formattedDate = intl.DateFormat('yyyy/MM/dd - hh:mm a').format(date);
    final amount = (sale['amount'] ?? 0).toDouble();
    final bool isFree = amount == 0;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.02) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
        boxShadow: [
          if (!isDark) BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: Container(
          width: 48, height: 48,
          decoration: BoxDecoration(
            color: isFree ? Colors.blue.withValues(alpha: 0.1) : AppTheme.primaryColor.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            isFree ? Icons.card_giftcard_rounded : Icons.person_rounded, 
            color: isFree ? Colors.blue : AppTheme.primaryColor, 
            size: 24
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                sale['student_name'] ?? 'طالب مجهول', 
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: -0.3),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isFree) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
                ),
                child: const Text('انضمام مجاني', style: TextStyle(color: Colors.blue, fontSize: 9, fontWeight: FontWeight.bold)),
              ),
            ]
          ],
        ),
        subtitle: Row(
          children: [
            const Icon(Icons.access_time_rounded, size: 12, color: Colors.grey),
            const SizedBox(width: 4),
            Text(formattedDate, style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold)),
          ],
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isFree ? Colors.blue.withValues(alpha: 0.1) : Colors.green.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            isFree ? '0 ج.م 🎁' : '+${amount.toInt()} ج.م', 
            style: TextStyle(
              fontWeight: FontWeight.w900, 
              fontSize: 13, 
              color: isFree ? Colors.blue : Colors.green
            )
          ),
        ),
      ),
    );
  }
}
