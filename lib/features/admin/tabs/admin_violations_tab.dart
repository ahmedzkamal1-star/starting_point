import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';

class AdminViolationsTab extends StatelessWidget {
  const AdminViolationsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    final List<Map<String, dynamic>> tabs = [
      {'label': 'شكاوى الطلاب 💬', 'view': const _UserReportsView()},
      {'label': 'محاولات الاختراق 🛡️', 'view': const _SecurityAlertsView()},
    ];

    return DefaultTabController(
      length: tabs.length,
      child: Directionality(
        textDirection: ui.TextDirection.rtl,
        child: Scaffold(
          backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF1F5F9),
          appBar: AppBar(
            backgroundColor: isDark ? AppTheme.backgroundDark : Colors.white,
            elevation: 0,
            title: const Text('مركز الأمان والرقابة 🚨', style: TextStyle(fontWeight: FontWeight.bold)),
            bottom: TabBar(
              indicatorColor: Colors.redAccent,
              indicatorWeight: 3,
              labelColor: Colors.redAccent,
              unselectedLabelColor: Colors.grey,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              tabs: tabs.map((t) => Tab(text: t['label'])).toList(),
            ),
          ),
          body: TabBarView(
            physics: const BouncingScrollPhysics(),
            children: tabs.map<Widget>((t) => t['view']).toList(),
          ),
        ),
      ),
    );
  }
}

class _UserReportsView extends StatelessWidget {
  const _UserReportsView();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client
          .from('reports')
          .stream(primaryKey: ['id'])
          .order('timestamp', ascending: false),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle_outline_rounded, size: 60, color: Colors.green.withValues(alpha: 0.3)),
                const SizedBox(height: 16),
                const Text('مركز الشكاوى نظيف حالياً ✅', style: TextStyle(color: Colors.grey, fontSize: 16)),
              ],
            ),
          );
        }

        final docs = snapshot.data!;

        return LayoutBuilder(
          builder: (context, constraints) {
            final bool isWide = constraints.maxWidth > 900;
            
            if (isWide) {
              return _buildReportsTable(context, docs);
            }

            return ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: docs.length,
              itemBuilder: (context, index) {
                final data = docs[index];
                return _renderReportCard(context, data['id']?.toString() ?? '', data, index);
              },
            );
          }
        );
      },
    );
  }

  Widget _buildReportsTable(BuildContext context, List<Map<String, dynamic>> docs) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: isDark ? AppTheme.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 20)],
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(Colors.red.withValues(alpha: 0.05)),
            columns: const [
              DataColumn(label: Text('التاريخ', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('المرسل', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('ضد محتوى', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('السبب', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('إجراءات', style: TextStyle(fontWeight: FontWeight.bold))),
            ],
            rows: docs.map((data) {
              final id = data['id']?.toString() ?? '';
              return DataRow(cells: [
                DataCell(Text(_formatDate(data['timestamp']?.toString()), style: const TextStyle(fontSize: 12))),
                DataCell(Text(data['sender_name'] ?? data['senderName'] ?? 'مجهول')),
                DataCell(Text(data['target_name'] ?? data['targetName'] ?? 'كورس/درس')),
                DataCell(SizedBox(width: 200, child: Text(data['reason'] ?? '-', overflow: TextOverflow.ellipsis))),
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.check_circle_rounded, color: Colors.green, size: 20),
                        onPressed: () => Supabase.instance.client.from('reports').delete().eq('id', id),
                        tooltip: 'إغلاق البلاغ',
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_forever_rounded, color: Colors.red, size: 20),
                        onPressed: () => _closeReport(context, id, data['target_name'] ?? data['targetName']),
                        tooltip: 'إغلاق وحذف البلاغ',
                      ),
                    ],
                  ),
                ),
              ]);
            }).toList(),
          ),
        ),
      ),
    );
  }

  Future<void> _closeReport(BuildContext context, String id, String? targetName) async {
    final confirm = await PremiumDialogs.showAction(context, 'إغلاق البلاغ؟', 'سيتم مسح هذا البلاغ من القائمة.');
    if (confirm == true) {
      await Supabase.instance.client.from('reports').delete().eq('id', id);
    }
  }

  Widget _renderReportCard(BuildContext context, String id, Map<String, dynamic> data, int index) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateStr = _formatDate(data['timestamp']?.toString());
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white10 : Colors.orange.withValues(alpha: 0.1)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10)],
      ),
      child: ExpansionTile(
        shape: const RoundedRectangleBorder(side: BorderSide.none),
        leading: CircleAvatar(backgroundColor: Colors.orange.withValues(alpha: 0.1), child: const Icon(Icons.warning_amber_rounded, color: Colors.orange)),
        title: Text('بلاغ ضد: ${data['target_name'] ?? data['targetName'] ?? 'محتوى'}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Text('المرسل: ${data['sender_name'] ?? data['senderName'] ?? 'مجهول'} • $dateStr', style: const TextStyle(fontSize: 11, color: Colors.grey)),
        children: [
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  width: double.infinity,
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.03), borderRadius: BorderRadius.circular(16)),
                  child: Text('الرسالة: ${data['reason'] ?? 'لا توجد تفاصيل'}', style: const TextStyle(fontSize: 13, height: 1.5)),
                ),
                const SizedBox(height: 24),
                _renderReportActions(context, id, data),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: (index * 50).ms).slideX(begin: 0.05);
  }

  Widget _renderReportActions(BuildContext context, String id, Map<String, dynamic> data) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _actionBtn(Icons.delete_sweep_rounded, 'حذف', Colors.red, () => _closeReport(context, id, data['target_name'] ?? data['targetName'])),
        _actionBtn(Icons.check_circle_rounded, 'إغلاق', Colors.green, () => Supabase.instance.client.from('reports').delete().eq('id', id)),
      ],
    );
  }

  Widget _actionBtn(IconData icon, String label, Color color, VoidCallback onTap) {
    return Column(
      children: [
        IconButton.filled(
          style: IconButton.styleFrom(backgroundColor: color.withValues(alpha: 0.1), foregroundColor: color),
          icon: Icon(icon, size: 20),
          onPressed: onTap,
        ),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold)),
      ],
    );
  }

  String _formatDate(String? ts) {
    if (ts == null) return 'غير محدد';
    final dt = DateTime.tryParse(ts);
    if (dt == null) return 'غير محدد';
    return DateFormat('HH:mm | dd/MM').format(dt.toLocal());
  }
}

class _SecurityAlertsView extends StatelessWidget {
  const _SecurityAlertsView();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client
          .from('violations')
          .stream(primaryKey: ['id'])
          .order('timestamp', ascending: false),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.verified_user_rounded, size: 60, color: Colors.blue.withValues(alpha: 0.3)),
                const SizedBox(height: 16),
                const Text('النظام مؤمن بالكامل 🛡️', style: TextStyle(color: Colors.grey, fontSize: 16)),
              ],
            ),
          );
        }

        final docs = snapshot.data!;

        return LayoutBuilder(
          builder: (context, constraints) {
            final bool isWide = constraints.maxWidth > 900;
            
            if (isWide) {
              return _buildAlertsTable(context, docs);
            }

            return ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: docs.length,
              itemBuilder: (context, index) {
                final data = docs[index];
                return _renderViolationCard(context, data['id']?.toString() ?? '', data, index);
              },
            );
          }
        );
      },
    );
  }

  Widget _buildAlertsTable(BuildContext context, List<Map<String, dynamic>> docs) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: isDark ? AppTheme.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 20)],
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(Colors.red.withValues(alpha: 0.05)),
            columns: const [
              DataColumn(label: Text('الوقت', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('المستخدم', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('نوع المخالفة', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('البريد الإلكتروني', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('إجراء سريع', style: TextStyle(fontWeight: FontWeight.bold))),
            ],
            rows: docs.map((data) {
              final id = data['id']?.toString() ?? '';
              final dt = DateTime.tryParse(data['timestamp']?.toString() ?? '') ?? DateTime.now();
              return DataRow(cells: [
                DataCell(Text(DateFormat('MM/dd HH:mm').format(dt.toLocal()), style: const TextStyle(fontSize: 12))),
                DataCell(Text(data['user_name'] ?? data['userName'] ?? 'مجهول', style: const TextStyle(fontWeight: FontWeight.bold))),
                DataCell(Text(data['type'] ?? 'غير معروف', style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold))),
                DataCell(Text(data['user_email'] ?? data['userEmail'] ?? '-')),
                DataCell(
                  ElevatedButton(
                    onPressed: () => _handleFreeze(context, id, data),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white, elevation: 0),
                    child: const Text('تجميد', style: TextStyle(fontSize: 10)),
                  ),
                ),
              ]);
            }).toList(),
          ),
        ),
      ),
    );
  }

  Future<void> _handleFreeze(BuildContext context, String id, Map<String, dynamic> data) async {
    final userName = data['user_name'] ?? data['userName'] ?? 'المستخدم';
    final userEmail = data['user_email'] ?? data['userEmail'];
    
    final confirm = await PremiumDialogs.showAction(context, 'تجميد الحساب؟', 'سيتم حظر المستخدم "$userName" من تسجيل الدخول.');
    if (confirm == true) {
       if (userEmail != null && userEmail.toString().isNotEmpty) {
           await Supabase.instance.client.from('profiles').update({'is_approved': false, 'is_frozen': true}).eq('email', userEmail);
       }
       await Supabase.instance.client.from('violations').delete().eq('id', id);
    }
  }

  Widget _renderViolationCard(BuildContext context, String id, Map<String, dynamic> data, int index) {
    final dt = DateTime.tryParse(data['timestamp']?.toString() ?? '') ?? DateTime.now();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.red.withValues(alpha: 0.1)),
      ),
      child: ListTile(
        leading: const Icon(Icons.security_update_warning_rounded, color: Colors.red, size: 28),
        title: Text(data['user_name'] ?? data['userName'] ?? 'مستخدم مجهول', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        subtitle: Text('محاولة ${data['type'] ?? 'تصوير'} • ${DateFormat('MM/dd HH:mm').format(dt.toLocal())}', style: const TextStyle(fontSize: 11, color: Colors.redAccent)),
        trailing: ElevatedButton(
          onPressed: () => _handleFreeze(context, id, data),
          style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          child: const Text('تجميد', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
        ),
      ),
    ).animate().shake(delay: (index * 100).ms);
  }
}
