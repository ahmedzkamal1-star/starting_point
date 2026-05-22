import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';

class AdminExamsTab extends ConsumerWidget {
  const AdminExamsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF1F5F9),
        appBar: AppBar(
          title: const Text('لوحة الشرف والنتائج 📊', style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: isDark ? AppTheme.surfaceDark : Colors.white,
          elevation: 0,
          centerTitle: true,
        ),
        body: StreamBuilder<List<Map<String, dynamic>>>(
          stream: Supabase.instance.client
              .from('profiles')
              .stream(primaryKey: ['id'])
              .eq('role', 'student')
              .order('points', ascending: false)
              .limit(100),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            
            final students = snapshot.data ?? [];
            if (students.isEmpty) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.leaderboard_outlined, size: 64, color: Colors.grey.withValues(alpha: 0.3)),
                    const SizedBox(height: 16),
                    const Text('لا تتوفر نتائج اختبارات حالياً', style: TextStyle(color: Colors.grey, fontSize: 16)),
                  ],
                ),
              );
            }

            return LayoutBuilder(
              builder: (context, constraints) {
                final bool isWide = constraints.maxWidth > 800;
                
                if (isWide) {
                  return _buildRanksTable(context, students, isDark);
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(20),
                  physics: const BouncingScrollPhysics(),
                  itemCount: students.length,
                  itemBuilder: (context, index) {
                    final data = students[index];
                    return _renderStudentRankCard(context, data, index);
                  },
                );
              }
            );
          },
        ),
      ),
    );
  }

  Widget _buildRanksTable(BuildContext context, List<Map<String, dynamic>> docs, bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: isDark ? AppTheme.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 20)],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(AppTheme.primaryColor.withValues(alpha: 0.05)),
            columns: const [
              DataColumn(label: Text('الترتيب', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('اسم الطالب', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('رقم الهاتف', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('الرصيد / النقاط', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('المستوى', style: TextStyle(fontWeight: FontWeight.bold))),
            ],
            rows: docs.asMap().entries.map((entry) {
              final index = entry.key;
              final data = entry.value;
              final points = (double.tryParse('${data['points']}') ?? 0.0).toInt();
              final bool isTop3 = index < 3;
              
              return DataRow(cells: [
                DataCell(
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: isTop3 ? Colors.amber.withValues(alpha: 0.2) : Colors.grey.withValues(alpha: 0.1),
                    child: Text('${index + 1}', style: TextStyle(fontSize: 10, color: isTop3 ? Colors.amber[800] : Colors.grey[700], fontWeight: FontWeight.bold)),
                  ),
                ),
                DataCell(Text(data['name'] ?? 'مجهول', style: const TextStyle(fontWeight: FontWeight.w600))),
                DataCell(Text(data['phone'] ?? '-')),
                DataCell(Text('$points 🌟', style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold))),
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                    child: Text(points > 500 ? 'عبقري' : 'مجتهد', style: const TextStyle(color: Colors.green, fontSize: 10, fontWeight: FontWeight.bold)),
                  ),
                ),
              ]);
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _renderStudentRankCard(BuildContext context, Map<String, dynamic> data, int index) {
    final points = (double.tryParse('${data['points']}') ?? 0.0).toInt();
    final name = data['name'] ?? 'طالب مجهول';
    final bool isTop3 = index < 3;
    final Color rankColor = isTop3 
        ? (index == 0 ? Colors.amber : (index == 1 ? Colors.blueGrey[300]! : Colors.brown[300]!)) 
        : Colors.grey;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: rankColor.withValues(alpha: 0.05), blurRadius: 10)],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: rankColor.withValues(alpha: 0.1),
          child: isTop3 
            ? Icon(Icons.workspace_premium_rounded, color: rankColor, size: 20) 
            : Text('${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        ),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        subtitle: Text('هاتف: ${data['phone'] ?? 'غير مسجل'}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.orange.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '$points نقطة 🌟',
            style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ),
      ),
    ).animate().fadeIn(delay: (index * 50).ms).slideX(begin: 0.05);
  }
}
