import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart' as intl;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import '../screens/coupon_management_screen.dart';
import '../screens/admin_payment_setup_screen.dart';
import 'package:one_pixel/core/services/financial_service.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

class AdminFinancialsTab extends StatelessWidget {
  const AdminFinancialsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    final List<Map<String, dynamic>> tabsData = [
      {'label': 'الخزينة 🏦', 'view': const _FinancialStatsView()},
      {'label': 'شحن يدوي 💳', 'view': _ManualRechargeView()},
      {'label': 'السحب 💸', 'view': const _WithdrawalRequestsView()},
      {'label': 'أكواد شحن ⚡', 'view': const _RechargeCodesView()},
      {'label': 'السجلات 📜', 'view': _FinancialLogsView()},
    ];

    return DefaultTabController(
      length: tabsData.length,
      child: Directionality(
        textDirection: ui.TextDirection.rtl,
        child: Scaffold(
          backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF1F5F9),
          appBar: AppBar(
            backgroundColor: isDark ? AppTheme.backgroundDark : Colors.white,
            elevation: 0,
            toolbarHeight: 80,
            centerTitle: true,
            title: const Text('الميزانية والمدفوعات 💎', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(60),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark ? AppTheme.surfaceDark : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: TabBar(
                  isScrollable: true,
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
                  labelPadding: const EdgeInsets.symmetric(horizontal: 8),
                  labelColor: Colors.white,
                  unselectedLabelColor: isDark ? Colors.white38 : Colors.grey.shade500,
                  labelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, fontFamily: 'Cairo'),
                  tabs: tabsData.map((tab) => Tab(text: tab['label'] as String)).toList(),
                ),
              ),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => Navigator.push(
              context, 
              MaterialPageRoute(builder: (_) => const AdminPaymentSetupScreen())
            ),
            backgroundColor: AppTheme.primaryColor,
            icon: const Icon(Icons.hub_rounded, color: Colors.white),
            label: const Text('إعدادات الربط البنكي', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final bool isWide = constraints.maxWidth > 1000;
              final double contentWidth = isWide ? 1200 : constraints.maxWidth;
              
              return Center(
                child: SizedBox(
                  width: contentWidth,
                  child: TabBarView(
                    physics: const BouncingScrollPhysics(),
                    children: tabsData.map<Widget>((tab) => tab['view']).toList(),
                  ),
                ),
              );
            }
          ),
        ),
      ),
    );
  }
}

class _FinancialStatsView extends StatelessWidget {
  const _FinancialStatsView();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return FutureBuilder<dynamic>(
      future: Supabase.instance.client.rpc('get_financial_stats'),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final data = snapshot.data as Map<String, dynamic>? ?? {};
        final double overallTotal = (data['overallTotal'] as num?)?.toDouble() ?? 0.0;
        final double platformProfit = (data['platformProfit'] as num?)?.toDouble() ?? 0.0;
        final double teacherEarnings = (data['teacherEarnings'] as num?)?.toDouble() ?? 0.0;
        final int transactionCount = (data['transactionCount'] as num?)?.toInt() ?? 0;
        final double totalStudentBalances = (data['totalStudentBalances'] as num?)?.toDouble() ?? 0.0;
        
        // جلب أحدث 50 عملية فقط وعمل Mock للـ Snapshot القديم وفلترة العمليات المجانية (0 ج.م) من الخزينة
        final List<Map<String, dynamic>> recentTransactions = 
            List<Map<String, dynamic>>.from(data['recentTransactions'] ?? [])
            .where((tx) => (double.tryParse('${tx['total_amount'] ?? tx['amount']}') ?? 0.0) > 0)
            .toList();
        final mockSnapshot = AsyncSnapshot<List<Map<String, dynamic>>>.withData(ConnectionState.done, recentTransactions);

            return LayoutBuilder(
              builder: (context, constraints) {
                final bool isWide = constraints.maxWidth > 900;
                
                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10, vertical: isWide ? 32 : 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildMainBalanceCard(platformProfit, isDark, context),
                            const SizedBox(height: 32),
                            
                            _buildFintechChartSection(recentTransactions, isDark),
                            const SizedBox(height: 32),

                            _buildStatsGrid(platformProfit, teacherEarnings, overallTotal, transactionCount, totalStudentBalances, context, isWide),
                            const SizedBox(height: 40),
                            
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                                        child: const Icon(Icons.receipt_long_rounded, color: AppTheme.primaryColor, size: 18),
                                      ),
                                      const SizedBox(width: 12),
                                      const Flexible(
                                        child: Text('أحدث العمليات المالية', 
                                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: -0.5),
                                          overflow: TextOverflow.ellipsis),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(onPressed: () {}, child: const Text('عرض الكل', style: TextStyle(fontWeight: FontWeight.bold))),
                              ],
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),
                    if (isWide)
                      _buildWebReportsTable(mockSnapshot, isDark)
                    else
                      _buildReportsSliver(mockSnapshot),
                    const SliverToBoxAdapter(child: SizedBox(height: 100)),
                  ],
                );
              }
            );
      },
    );
  }

  Widget _buildMainBalanceCard(double balance, bool isDark, BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(35),
        gradient: LinearGradient(
          colors: isDark 
            ? [AppTheme.primaryColor, const Color(0xFF4F46E5)]
            : [AppTheme.surfaceDark, AppTheme.backgroundDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withValues(alpha: isDark ? 0.3 : 0.2),
            blurRadius: 40,
            offset: const Offset(0, 20),
          )
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20, top: -20,
            child: Icon(Icons.account_balance_rounded, size: 150, color: Colors.white.withValues(alpha: 0.05)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('إجمالي أرباح المنصة', style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                    child: const Row(
                      children: [
                        Icon(Icons.trending_up_rounded, color: Colors.greenAccent, size: 14),
                        SizedBox(width: 6),
                        Text('+12.5%', style: TextStyle(color: Colors.greenAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '${intl.NumberFormat('#,###').format(balance)} ج.م',
                style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900, letterSpacing: -1),
              ),
              const SizedBox(height: 32),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _buildQuickAction(Icons.file_download_outlined, 'تصدير التقرير', Colors.white, () {}),
                  _buildQuickAction(Icons.history_rounded, 'السجل التاريخي', Colors.white.withValues(alpha: 0.7), () {}),
                ],
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 800.ms).slideY(begin: 0.1, end: 0);
  }

  Widget _buildQuickAction(IconData icon, String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildFintechChartSection(List<Map<String, dynamic>> reports, bool isDark) {
    final Map<String, double> dailyData = {};
    for (int i = 6; i >= 0; i--) {
      final date = DateTime.now().subtract(Duration(days: i));
      final dateStr = intl.DateFormat('MM/dd').format(date);
      dailyData[dateStr] = 0;
    }

    for (var report in reports) {
      final date = DateTime.tryParse(report['created_at'] ?? '') ?? DateTime.now();
      final dateStr = intl.DateFormat('MM/dd').format(date);
      if (dailyData.containsKey(dateStr)) {
        dailyData[dateStr] = (dailyData[dateStr] ?? 0) + (double.tryParse(report['platform_profit']?.toString() ?? '0') ?? 0);
      }
    }

    final List<FlSpot> spots = [];
    int index = 0;
    dailyData.forEach((key, value) {
      spots.add(FlSpot(index.toDouble(), value));
      index++;
    });

    return Container(
      height: 300,
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(35),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05), blurRadius: 40, offset: const Offset(0, 10)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('مؤشر نمو الأرباح (أسبوعي)', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          const SizedBox(height: 32),
          Expanded(
            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: false),
                titlesData: FlTitlesData(
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final dates = dailyData.keys.toList();
                        if (value.toInt() < dates.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text(dates[value.toInt()], style: TextStyle(color: Colors.grey.withValues(alpha: 0.5), fontSize: 10, fontWeight: FontWeight.bold)),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    gradient: const LinearGradient(colors: [AppTheme.primaryColor, Color(0xFF818CF8)]),
                    barWidth: 5,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        colors: [AppTheme.primaryColor.withValues(alpha: 0.2), AppTheme.primaryColor.withValues(alpha: 0)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 200.ms).scale(begin: const Offset(0.95, 0.95));
  }

  Widget _buildWebReportsTable(AsyncSnapshot<List<Map<String, dynamic>>> snapshot, bool isDark) {
    if (!snapshot.hasData || snapshot.data!.isEmpty) {
      return const SliverFillRemaining(child: Center(child: Text('لا توجد مبيعات مسجلة حالياً')));
    }

    final docs = snapshot.data!;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      sliver: SliverToBoxAdapter(
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? AppTheme.surfaceDark : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
          ),
          child: DataTable(
            columnSpacing: 24,
            headingRowHeight: 60,
            dataRowHeight: 65,
            columns: const [
              DataColumn(label: Text('التاريخ', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('الطالب', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('الكورس', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('إجمالي البيع', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('ربح المعلم', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('ربح المنصة', style: TextStyle(fontWeight: FontWeight.bold))),
            ],
            rows: docs.map((doc) {
              final total = (double.tryParse('${doc['total_amount']}') ?? 0.0);
              final tShare = (double.tryParse('${doc['teacher_earnings']}') ?? 0.0);
              final pShare = (double.tryParse('${doc['platform_profit']}') ?? 0.0);
              final timestamp = doc['created_at'];

              return DataRow(
                cells: [
                  DataCell(Text(timestamp != null ? intl.DateFormat('yyyy/MM/dd HH:mm').format(DateTime.tryParse(timestamp) ?? DateTime.now()) : '---', style: const TextStyle(fontSize: 12))),
                  DataCell(Text(doc['student_name'] ?? 'مستخدم')),
                  DataCell(Text(doc['course_name'] ?? 'كورس')),
                  DataCell(Text('${total.toStringAsFixed(0)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold))),
                  DataCell(Text('${tShare.toStringAsFixed(1)} ج.م', style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold))),
                  DataCell(Text('${pShare.toStringAsFixed(1)} ج.م', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold))),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildStatsGrid(double platformEarnings, double teacherNet, double totalRev, int transactionCount, double totalBalances, BuildContext context, bool isWide) {
    final List<Map<String, dynamic>> cards = [
      {'title': 'خزينة المنصة', 'value': '${intl.NumberFormat('#,###').format(platformEarnings)} ج.م', 'color': const Color(0xFF10B981), 'icon': Icons.account_balance_rounded, 'desc': 'صافي أرباح المنصة'},
      {'title': 'أرصدة الطلاب', 'value': '${intl.NumberFormat('#,###').format(totalBalances)} ج.م', 'color': const Color(0xFF3B82F6), 'icon': Icons.account_balance_wallet_rounded, 'desc': 'إجمالي السيولة في المحافظ'},
      {'title': 'أرباح المعلمين', 'value': '${intl.NumberFormat('#,###').format(teacherNet)} ج.م', 'color': const Color(0xFF6366F1), 'icon': Icons.payments_rounded, 'desc': 'مستحقات المعلمين الإجمالية'},
      {'title': 'عمليات ناجحة', 'value': '$transactionCount', 'color': const Color(0xFFF59E0B), 'icon': Icons.check_circle_rounded, 'desc': 'إجمالي مبيعات الكورسات'},
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: cards.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: isWide ? 4 : 2,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: isWide ? 1.4 : 1.3, // ✅ Increased for mobile safety
      ),
      itemBuilder: (context, index) => _renderFinancialCard(
        context,
        cards[index]['title']!,
        cards[index]['value']!,
        cards[index]['color'] as Color,
        cards[index]['icon'] as IconData,
        cards[index]['desc']!,
      ),
    ).animate().fadeIn().slideY(begin: 0.1);
  }

  Widget _renderFinancialCard(BuildContext context, String title, String val, Color color, IconData icon, String desc) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(12), // Reduced to fix overflow
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark 
            ? [color.withValues(alpha: 0.2), color.withValues(alpha: 0.05)]
            : [color.withValues(alpha: 0.12), color.withValues(alpha: 0.02)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.2), width: 1.5),
        boxShadow: [BoxShadow(color: color.withValues(alpha: isDark ? 0.15 : 0.04), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)), child: Icon(icon, color: color, size: 22)),
              Icon(Icons.arrow_outward_rounded, color: Colors.grey.withValues(alpha: 0.3), size: 16),
            ],
          ),
          const Spacer(),
          FittedBox(fit: BoxFit.scaleDown, child: Text(val, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black87, letterSpacing: -1))),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(title, style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : Colors.black54, fontWeight: FontWeight.w900, letterSpacing: -0.2))),
        ],
      ),
    );
  }

  Widget _buildReportsSliver(AsyncSnapshot<List<Map<String, dynamic>>> snapshot) {
    if (!snapshot.hasData || snapshot.data!.isEmpty) {
      return const SliverFillRemaining(child: Center(child: Text('لا توجد عمليات مسجلة حالياً')));
    }
    final docs = snapshot.data!;
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final data = docs[index];
            final total = (double.tryParse('${data['total_amount']}') ?? 0.0);
            final tShare = (double.tryParse('${data['teacher_earnings']}') ?? 0.0);
            final pShare = (double.tryParse('${data['platform_profit']}') ?? 0.0);
            final isDark = Theme.of(context).brightness == Brightness.dark;
            return Container(
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(color: isDark ? AppTheme.surfaceDark.withValues(alpha: 0.3) : Colors.white, borderRadius: BorderRadius.circular(28), border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.02)), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 20, offset: const Offset(0, 8))]),
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  leading: Container(width: 52, height: 52, decoration: BoxDecoration(gradient: LinearGradient(colors: [Colors.green.withValues(alpha: 0.2), Colors.green.withValues(alpha: 0.05)]), borderRadius: BorderRadius.circular(18)), child: const Icon(Icons.account_balance_wallet_outlined, color: Colors.green, size: 24)),
                  title: Text('${data['student_name'] ?? 'مستخدم'}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: -0.3)),
                  subtitle: Row(children: [const Icon(Icons.circle, color: Colors.green, size: 6), const SizedBox(width: 6), Text('عملية ناجحة', style: TextStyle(fontSize: 10, color: Colors.green.withValues(alpha: 0.7), fontWeight: FontWeight.bold))]),
                  trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [Text('+ ${total.toStringAsFixed(0)} ج.م', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppTheme.primaryColor)), Text(data['course_name'] ?? 'كورس', style: TextStyle(fontSize: 9, color: Colors.grey.withValues(alpha: 0.5)))]),
                  children: [
                    Container(padding: const EdgeInsets.all(24), margin: const EdgeInsets.fromLTRB(20, 0, 20, 20), decoration: BoxDecoration(color: isDark ? Colors.black.withValues(alpha: 0.2) : Colors.grey.shade50, borderRadius: BorderRadius.circular(20)), child: Column(children: [_buildPriceRow('إجمالي سعر الكورس', total, Colors.grey), const SizedBox(height: 12), _buildPriceRow('صافي ربح المعلم (${data['teacher_name']})', tShare, Colors.blueAccent), const SizedBox(height: 12), _buildPriceRow('صافي عمولة المنصة', pShare, Colors.greenAccent)]))
                  ],
                ),
              ),
            );
          },
          childCount: docs.length,
        ),
      ),
    );
  }

  Widget _buildPriceRow(String label, double amount, Color color) {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)), Text('${amount.toStringAsFixed(1)} ج.م', style: TextStyle(fontWeight: FontWeight.bold, color: color))]);
  }
}

class _WithdrawalRequestsView extends StatefulWidget {
  const _WithdrawalRequestsView();

  @override
  State<_WithdrawalRequestsView> createState() => _WithdrawalRequestsViewState();
}

class _WithdrawalRequestsViewState extends State<_WithdrawalRequestsView> {
  bool _isProcessing = false;

  Widget _buildRequestsGrid(BuildContext context, List<Map<String, dynamic>> requests) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isWide = constraints.maxWidth > 700;
        return GridView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: requests.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: isWide ? (constraints.maxWidth > 1100 ? 3 : 2) : 1, 
            crossAxisSpacing: 20, 
            mainAxisSpacing: 20, 
            childAspectRatio: isWide ? 1.5 : 1.3 // ✅ Taller cards for mobile to fit buttons
          ),
          itemBuilder: (context, index) {
            final doc = requests[index];
            return _renderWithdrawalCard(context, doc['id'].toString(), doc);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client.from('payout_requests').stream(primaryKey: ['id']).eq('status', 'pending'),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          // Fallback to FutureBuilder if WebSockets time out or fail due to network
          return FutureBuilder<List<Map<String, dynamic>>>(
            future: Supabase.instance.client.from('payout_requests').select().eq('status', 'pending').then((res) => List<Map<String, dynamic>>.from(res)),
            builder: (context, futSnapshot) {
              if (futSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final data = futSnapshot.data ?? [];
              if (data.isEmpty) {
                return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.check_circle_outline_rounded, size: 80, color: Colors.green.withValues(alpha: 0.3)), const SizedBox(height: 16), const Text('جميع طلبات السحب مكتملة ✅', style: TextStyle(color: Colors.grey, fontSize: 16))]));
              }
              return _buildRequestsGrid(context, data);
            },
          );
        }

        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        if (snapshot.data!.isEmpty) {
          return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.check_circle_outline_rounded, size: 80, color: Colors.green.withValues(alpha: 0.3)), const SizedBox(height: 16), const Text('جميع طلبات السحب مكتملة ✅', style: TextStyle(color: Colors.grey, fontSize: 16))]));
        }

        return _buildRequestsGrid(context, snapshot.data!);
      },
    );
  }

  Widget _renderWithdrawalCard(BuildContext context, String docId, Map<String, dynamic> data) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: isDark ? AppTheme.surfaceDark : Colors.white, borderRadius: BorderRadius.circular(32), boxShadow: [BoxShadow(color: Colors.orange.withValues(alpha: isDark ? 0.3 : 0.05), blurRadius: 30, offset: const Offset(0, 15))], border: Border.all(color: Colors.orange.withValues(alpha: 0.1))),
      child: Column(
        children: [
          Row(
            children: [
              Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(gradient: LinearGradient(colors: [Colors.orange, Colors.orange.shade800]), borderRadius: BorderRadius.circular(18)), child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 24)),
              const SizedBox(width: 18),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(data['teacher_name'] ?? 'دكتور غير معروف', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)), const SizedBox(height: 4), Text('طلب سحب أرباح تراكمية', style: TextStyle(fontSize: 11, color: Colors.grey[500], fontWeight: FontWeight.bold))])),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('${data['amount']} ج.م', style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.w900, fontSize: 20, letterSpacing: -1)), const Text('مبلغ مستحق', style: TextStyle(fontSize: 9, color: Colors.orange, fontWeight: FontWeight.bold))]),
            ],
          ),
          const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Divider(height: 1, thickness: 0.5)),
          Row(
            children: [
              Expanded(child: OutlinedButton(onPressed: _isProcessing ? null : () => _handleWithdrawal(context, docId, false), style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), side: BorderSide(color: Colors.red.withValues(alpha: 0.3)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), child: const Text('رفض الطلب ✖', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w900, fontSize: 13)))),
              const SizedBox(width: 14),
              Expanded(child: ElevatedButton(onPressed: _isProcessing ? null : () => _handleWithdrawal(context, docId, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white, elevation: 10, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), padding: const EdgeInsets.symmetric(vertical: 14)), child: const Text('تأكيد التحويل الآن ✅', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13)))),
            ],
          ),
        ],
      ),
    ).animate().slideY(begin: 0.1, curve: Curves.easeOutCubic).fadeIn();
  }

  void _handleWithdrawal(BuildContext context, String docId, bool approve) async {
    setState(() => _isProcessing = true);
    
    try {
      if (approve) {
        // ✅ [SECURITY] استخدام الـ RPC الذري الجديد لضمان المعالجة في خطوة واحدة
        final response = await Supabase.instance.client.rpc('approve_payout_v1', params: {
          'p_request_id': docId,
        });

        final result = response as Map<String, dynamic>;
        if (result['success'] == true) {
          if (mounted) showSuccessSnackBar(context, result['message'] ?? 'تمت العملية بنجاح! 💸');
        } else {
          if (mounted) showErrorSnackBar(context, result['message'] ?? 'فشلت العملية');
        }
      } else {
        // الرفض لا يحتاج عملية ذرية مالية، فقط تحديث الحالة
        await Supabase.instance.client.from('payout_requests').update({'status': 'rejected'}).eq('id', docId);
        if (mounted) showSuccessSnackBar(context, 'تم رفض الطلب ⚠️');
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'خطأ تقني: $e');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }
}

class _VouchersView extends StatelessWidget {
  const _VouchersView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(padding: const EdgeInsets.all(30), decoration: BoxDecoration(color: Colors.amber.withValues(alpha: 0.1), shape: BoxShape.circle), child: const Icon(Icons.confirmation_num_rounded, size: 80, color: Colors.amber)),
          const SizedBox(height: 24),
          const Text('نظام الكوبونات 🎟️', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const Text('تحكم في الخصومات والمكافآت لطلابك', style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 40),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: ElevatedButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CouponManagementScreen())),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 60),
                backgroundColor: AppTheme.primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              icon: const Icon(Icons.settings_suggest_rounded, color: Colors.white),
              label: const Text('إدارة الكوبونات', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    ).animate().fadeIn();
  }
}

class _RechargeCodesView extends StatefulWidget {
  const _RechargeCodesView();

  @override
  State<_RechargeCodesView> createState() => _RechargeCodesViewState();
}

class _RechargeCodesViewState extends State<_RechargeCodesView> {
  final TextEditingController _amountController = TextEditingController();
  bool _isGenerating = false;

  String _generateSecureCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = math.Random.secure(); // ✅ [SECURITY] Cryptographically secure
    String code = '1PX-'; // ✅ Rebranded to One Pixel
    for (int i = 0; i < 8; i++) code += chars[random.nextInt(chars.length)];
    code += '-${(random.nextInt(900) + 100)}';
    return code;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? AppTheme.surfaceDark : Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.1)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('مُمنشئ أكواد الشحن ⚡', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _amountController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'المبلغ لإضافته للمحفظة',
                      prefixIcon: const Icon(Icons.monetization_on_rounded, color: AppTheme.primaryColor),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                      filled: true,
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      onPressed: _isGenerating ? null : _createCode,
                      style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                      child: _isGenerating ? const CircularProgressIndicator(color: Colors.white) : const Text('توليد كود شحن 🔥', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        _buildCodesList(),
      ],
    );
  }

  Widget _buildCodesList() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client.from('charge_codes').stream(primaryKey: ['id']).order('created_at', ascending: false).limit(50),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return SliverFillRemaining(child: Center(child: Text('خطأ في تحميل البيانات: ${snapshot.error}', style: const TextStyle(color: Colors.red))));
        }
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const SliverFillRemaining(child: Center(child: Text('لا توجد أكواد حالياً')));
        }
        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final data = snapshot.data![index];
                // Use 'code' if it exists, otherwise use 'id' as string
                final String code = (data['code'] ?? data['id'] ?? '---').toString();
                final bool isUsed = data['is_used'] ?? false;
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: isDark ? AppTheme.surfaceDark : Theme.of(context).cardColor, 
                    borderRadius: BorderRadius.circular(20), 
                    border: Border.all(color: isUsed ? (isDark ? Colors.white10 : Colors.grey.withValues(alpha: 0.1)) : Colors.green.withValues(alpha: 0.2))
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isUsed ? Colors.grey.withValues(alpha: 0.1) : Colors.green.withValues(alpha: 0.1), 
                      child: Icon(isUsed ? Icons.check : Icons.bolt, color: isUsed ? Colors.grey : Colors.green)
                    ),
                    title: SelectableText(code, style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2, fontSize: 13)),
                    subtitle: Text('القيمة: ${data['amount']} ج.م', style: const TextStyle(fontSize: 11)),
                    trailing: isUsed ? const Text('مستخدم', style: TextStyle(color: Colors.grey, fontSize: 10)) : IconButton(icon: const Icon(Icons.share_rounded, color: Colors.blue, size: 20), onPressed: () => _shareViaWhatsApp(code, double.tryParse('${data['amount']}') ?? 0.0)),
                  ),
                );
              },
              childCount: snapshot.data!.length,
            ),
          ),
        );
      },
    );
  }


  void _createCode() async {
    final amountText = _amountController.text.trim();
    if (amountText.isEmpty) return;
    final amount = double.tryParse(amountText);
    if (amount == null || amount <= 0) return;

    setState(() => _isGenerating = true);
    try {
      // ✅ [SECURITY] توليد الكود على السيرفر مباشرة لضمان الأمان وعدم التلاعب
      final response = await Supabase.instance.client.rpc('generate_charge_code_v1', params: {
        'p_amount': amount,
      });

      final result = response as Map<String, dynamic>;

      if (result['success'] == true) {
        _amountController.clear();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('تم إنشاء الكود بنجاح: ${result['code']} ✅'), backgroundColor: Colors.green),
          );
        }
      } else {
        throw result['message'] ?? 'فشل توليد الكود';
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل إنشاء الكود: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }


  void _shareViaWhatsApp(String code, double amount) async {
    final text = '💳 كود شحن محفظة:\n\nالكود: *$code*\nالقيمة: *$amount ج.م*\n✨ استمتع برحلتك التعليمية!';
    final url = 'whatsapp://send?text=${Uri.encodeComponent(text)}';
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    } else {
      await launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
    }
  }
}

class _ManualRechargeView extends ConsumerStatefulWidget {
  const _ManualRechargeView();

  @override
  ConsumerState<_ManualRechargeView> createState() => _ManualRechargeViewState();
}

class _ManualRechargeViewState extends ConsumerState<_ManualRechargeView> {
  final _sb = Supabase.instance.client;
  final Set<String> _processingIds = {};

  Widget _buildRequestsList(List<Map<String, dynamic>> pending, bool isDark) {
    if (pending.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline_rounded, size: 80, color: Colors.green.withValues(alpha: 0.2)),
            const SizedBox(height: 16),
            const Text('لا توجد طلبات شحن معلقة حالياً ✅', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: pending.length,
      itemBuilder: (context, index) {
        final req = pending[index];
        return _buildRequestCard(req, isDark);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _sb.from('recharge_requests')
          .stream(primaryKey: ['id'])
          .order('created_at', ascending: false)
          .limit(100),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          // Fallback to FutureBuilder for manual fetch if Realtime fails/times out due to network
          return FutureBuilder<List<Map<String, dynamic>>>(
            future: _sb.from('recharge_requests').select().order('created_at', ascending: false).limit(100).then((res) => List<Map<String, dynamic>>.from(res)),
            builder: (context, futSnapshot) {
              if (futSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final data = futSnapshot.data ?? [];
              final pending = data.where((r) => r['status'] == 'pending').toList();
              return _buildRequestsList(pending, isDark);
            },
          );
        }

        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        
        final pending = snapshot.data!.where((r) => r['status'] == 'pending').toList();
        if (pending.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle_outline_rounded, size: 80, color: Colors.green.withValues(alpha: 0.2)),
                const SizedBox(height: 16),
                const Text('لا توجد طلبات شحن معلقة حالياً ✅', style: TextStyle(color: Colors.grey)),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: pending.length,
          itemBuilder: (context, index) {
            final req = pending[index];
            return _buildRequestCard(req, isDark);
          },
        );
      },
    );
  }

  Widget _buildRequestCard(Map<String, dynamic> req, bool isDark) {
    final id = req['id'].toString();
    final amount = (req['amount'] as num?)?.toDouble() ?? 0.0;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.1)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1), child: const Icon(Icons.person_outline, color: AppTheme.primaryColor)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(req['user_name'] ?? 'طالب', style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text(intl.DateFormat('yyyy/MM/dd hh:mm a').format(DateTime.parse(req['created_at'])), style: const TextStyle(fontSize: 10, color: Colors.grey)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('$amount ج.م', style: const TextStyle(fontWeight: FontWeight.w900, color: AppTheme.primaryColor, fontSize: 18)),
                  InkWell(
                    onTap: () => _showEditAmountDialog(req),
                    child: const Text('تعديل المبلغ؟', style: TextStyle(color: Colors.blue, fontSize: 10, decoration: TextDecoration.underline)),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              if (req['receipt_url'] != null)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _viewReceipt(req['receipt_url']),
                    icon: const Icon(Icons.image_search_rounded, size: 18),
                    label: const Text('معاينة الإيصال'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.withValues(alpha: 0.1), foregroundColor: Colors.blue, elevation: 0),
                  ),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _processingIds.contains(id) ? null : () => _handleRequest(req, true),
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text('موافقة'),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white, elevation: 0),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _processingIds.contains(id) ? null : () => _handleRequest(req, false),
                icon: const Icon(Icons.cancel_outlined, color: Colors.red),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showEditAmountDialog(Map<String, dynamic> req) {
    final controller = TextEditingController(text: req['amount']?.toString());
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تعديل مبلغ الشحن'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'المبلغ الجديد', suffixText: 'ج.م'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () async {
                final newAmount = double.tryParse(controller.text);
                if (newAmount != null && newAmount > 0) {
                  await _sb.from('recharge_requests').update({'amount': newAmount}).eq('id', req['id']);
                  if (mounted) {
                    Navigator.pop(context);
                    showSuccessSnackBar(context, 'تم تعديل المبلغ بنجاح');
                  }
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  void _viewReceipt(String url) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          children: [
            InteractiveViewer(child: CachedNetworkImage(imageUrl: url)),
            Positioned(top: 10, right: 10, child: IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.pop(context))),
          ],
        ),
      ),
    );
  }

  Future<void> _handleRequest(Map<String, dynamic> req, bool approved) async {
    final id = req['id'].toString();
    setState(() => _processingIds.add(id));
    
    try {
      if (approved) {
        // ✅ [SECURITY] استخدام الـ RPC الذري الجديد لضمان المعالجة في خطوة واحدة
        final response = await _sb.rpc('approve_recharge_v1', params: {
          'p_request_id': req['id'],
        });

        final result = response as Map<String, dynamic>;
        if (result['success'] == true) {
          if (mounted) showSuccessSnackBar(context, result['message'] ?? 'تم الشحن بنجاح');
        } else {
          if (mounted) showErrorSnackBar(context, result['message'] ?? 'فشلت العملية');
        }
      } else {
        // الرفض لا يحتاج عملية مالية ذرية
        await _sb.from('recharge_requests').update({
          'status': 'rejected',
          'processed_at': DateTime.now().toIso8601String(),
        }).eq('id', req['id']);
        if (mounted) showSuccessSnackBar(context, 'تم الرفض');
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'خطأ: $e');
    } finally {
      if (mounted) setState(() => _processingIds.remove(id));
    }
  }
}

class _FinancialLogsView extends StatelessWidget {
  const _FinancialLogsView();

  Widget _buildLogsList(List<Map<String, dynamic>> logs, bool isDark) {
    // فلترة العمليات المجانية (0 ج.م) من السجلات المالية للخزينة لضمان دقة التقارير
    final List<Map<String, dynamic>> paidTx = logs
        .where((tx) => (double.tryParse('${tx['amount']}') ?? 0.0) > 0)
        .toList();

    if (paidTx.isEmpty) return const Center(child: Text('لا توجد سجلات مالية حالياً'));

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: paidTx.length,
      itemBuilder: (context, index) {
        final tx = paidTx[index];
        final isRecharge = tx['type'] == 'recharge';
        
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? AppTheme.surfaceDark : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: (isRecharge ? Colors.green : Colors.red).withValues(alpha: 0.1), shape: BoxShape.circle),
                child: Icon(isRecharge ? Icons.add_rounded : Icons.remove_rounded, color: isRecharge ? Colors.green : Colors.red),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tx['description'] ?? 'عملية مالية', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    Text(intl.DateFormat('yyyy/MM/dd HH:mm').format(DateTime.parse(tx['timestamp'])), style: const TextStyle(fontSize: 10, color: Colors.grey)),
                  ],
                ),
              ),
              Text('${isRecharge ? '+' : '-'}${tx['amount']} ج.م', style: TextStyle(fontWeight: FontWeight.w900, color: isRecharge ? Colors.green : Colors.red)),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client.from('transactions').stream(primaryKey: ['id']).order('timestamp', ascending: false).limit(100),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          // Fallback to FutureBuilder for manual fetch if Realtime fails/times out due to network
          return FutureBuilder<List<Map<String, dynamic>>>(
            future: Supabase.instance.client.from('transactions').select().order('timestamp', ascending: false).limit(100).then((res) => List<Map<String, dynamic>>.from(res)),
            builder: (context, futSnapshot) {
              if (futSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final data = futSnapshot.data ?? [];
              return _buildLogsList(data, isDark);
            },
          );
        }

        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        return _buildLogsList(snapshot.data!, isDark);
      },
    );
  }
}
