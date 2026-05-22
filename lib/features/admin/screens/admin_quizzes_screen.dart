import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart' as intl;
 
import 'package:one_pixel/core/theme/app_theme.dart';
 
class AdminQuizzesScreen extends ConsumerStatefulWidget {
  const AdminQuizzesScreen({super.key});
 
  @override
  ConsumerState<AdminQuizzesScreen> createState() => _AdminQuizzesScreenState();
}
 
class _AdminQuizzesScreenState extends ConsumerState<AdminQuizzesScreen> {
  final Map<String, String> _studentNames = {}; 
  bool _isFetchingNames = false;

  Future<void> _fetchStudentNames(List<Map<String, dynamic>> attempts) async {
    if (_isFetchingNames) return;
    
    final ids = attempts
        .map((e) => (e['student_id'] ?? e['userId'])?.toString())
        .where((id) => id != null)
        .cast<String>()
        .toSet()
        .toList();
    
    final missingIds = ids.where((id) => !_studentNames.containsKey(id)).toList();
    
    if (missingIds.isEmpty) return;
    
    _isFetchingNames = true;
 
    try {
      final data = await Supabase.instance.client
          .from('profiles')
          .select('id, name')
          .inFilter('id', missingIds);
      
      if (mounted) {
        setState(() {
          for (var p in data) {
            _studentNames[p['id'].toString()] = p['name'] ?? 'بدون اسم';
          }
        });
      }
    } catch (_) {
    } finally {
      _isFetchingNames = false;
    }
  }
 
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
 
    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        body: Stack(
          children: [
            Positioned(top: -100, right: -100, child: Container(width: 300, height: 300, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.indigo.withValues(alpha: isDark ? 0.15 : 0.05)))),
            Positioned(bottom: -150, left: -50, child: Container(width: 400, height: 400, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.purple.withValues(alpha: isDark ? 0.1 : 0.05)))),
            Positioned.fill(child: Container(color: isDark ? AppTheme.backgroundDark.withValues(alpha: 0.9) : const Color(0xFFF8FAFC).withValues(alpha: 0.9))),
 
            CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                _buildAppBar(isDark),
                SliverPadding(
                  padding: const EdgeInsets.all(24),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _buildStatsHeader(isDark),
                      const SizedBox(height: 32),
                      const Text('أحدث المحاولات 📝', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      _buildAttemptsList(isDark),
                    ]),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
 
  Widget _buildAppBar(bool isDark) {
    return SliverAppBar(
      expandedHeight: 120,
      pinned: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      leading: IconButton(
        icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.arrow_back_rounded, size: 20)),
        onPressed: () => Navigator.pop(context),
      ),
      flexibleSpace: ClipRRect(
        child: FlexibleSpaceBar(
          titlePadding: const EdgeInsets.only(right: 64, bottom: 16),
          title: const Text('لوحة تقارير الامتحانات', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          background: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.indigo.withValues(alpha: isDark ? 0.8 : 0.9), Colors.purple.withValues(alpha: isDark ? 0.9 : 1.0)],
              ),
            ),
            child: Stack(
              children: [
                 Positioned(left: -20, top: 20, child: Icon(Icons.quiz_rounded, size: 100, color: Colors.white.withValues(alpha: 0.1))),
              ],
            ),
          ),
        ),
      ),
    );
  }
 
  Widget _buildStatsHeader(bool isDark) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client.from('quiz_results').stream(primaryKey: ['id']),
      builder: (context, snapshot) {
        int totalAttempts = 0;
        int passedAttempts = 0;
        double passRate = 0.0;
 
        if (snapshot.hasData && snapshot.data!.isNotEmpty) {
          totalAttempts = snapshot.data!.length;
          passedAttempts = snapshot.data!.where((d) => d['passed'] == true).length;
          passRate = (passedAttempts / totalAttempts) * 100;
        }
 
        return Row(
          children: [
            Expanded(child: _statCard('إجمالي المحاولات', '$totalAttempts', Icons.repeat_rounded, Colors.blue, isDark)),
            const SizedBox(width: 16),
            Expanded(child: _statCard('نسبة النجاح', '${passRate.toStringAsFixed(1)}%', Icons.show_chart_rounded, Colors.green, isDark)),
          ],
        ).animate().fadeIn().slideY(begin: 0.1);
      },
    );
  }
 
  Widget _statCard(String title, String value, IconData icon, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.2)),
        boxShadow: [BoxShadow(color: color.withValues(alpha: isDark ? 0.1 : 0.05), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.15), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 16),
          Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black87)),
          Text(title, style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
 
  Widget _buildAttemptsList(bool isDark) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client
          .from('quiz_results')
          .stream(primaryKey: ['id'])
          .order('id', ascending: false)
          .limit(50),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator(color: AppTheme.primaryColor.withValues(alpha: 0.5)));
        }
        if (!snapshot.hasData || snapshot.data!.isEmpty) return const SizedBox.shrink();
 
        // ✅ جلب الأسماء بعد انتهاء الرسم لتجنب setState() during build
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _fetchStudentNames(snapshot.data!);
        });
 
        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: snapshot.data!.length,
          separatorBuilder: (context, index) => const SizedBox(height: 16),
          itemBuilder: (context, index) {
            final itemData = snapshot.data![index];
            final studentId = (itemData['student_id'] ?? itemData['userId'])?.toString();
            if (studentId == null) return const SizedBox.shrink(); // حماية من البيانات الناقصة
            
            final studentName = _studentNames[studentId] ?? 'جاري التحميل...';
            return _AttemptCard(data: itemData, studentName: studentName, isDark: isDark, index: index);
          },
        );
      },
    );
  }
}
 
class _AttemptCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final String studentName;
  final bool isDark;
  final int index;
 
  const _AttemptCard({required this.data, required this.studentName, required this.isDark, required this.index});
 
  @override
  Widget build(BuildContext context) {
    final bool passed = data['passed'] == true;
    final double percentage = double.tryParse(data['percentage'].toString()) ?? 0;
    final dateStr = data['created_at'];
    final date = dateStr != null ? DateTime.tryParse(dateStr)?.toLocal() : null;
 
    Widget card = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.02), blurRadius: 15, offset: const Offset(0, 8))],
      ),
      child: Row(
        children: [
          Container(
            width: 65, height: 65, padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: (passed ? Colors.green : Colors.red).withValues(alpha: 0.2), width: 2)),
            child: Container(
              decoration: BoxDecoration(color: (passed ? Colors.green : Colors.red).withValues(alpha: 0.1), shape: BoxShape.circle),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${percentage.toInt()}%', style: TextStyle(color: passed ? Colors.green : Colors.red, fontWeight: FontWeight.w900, fontSize: 16)),
                    const Text('الدرجة', style: TextStyle(fontSize: 8, color: Colors.grey)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(studentName, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: -0.5)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _smallInfoTile(Icons.timer_outlined, '${data['time_spent_seconds']} ثانية'),
                    const SizedBox(width: 12),
                    _smallInfoTile(Icons.assignment_turned_in_outlined, passed ? 'ناجح ✅' : 'لم ينجح ❌', color: passed ? Colors.green : Colors.red),
                  ],
                ),
              ],
            ),
          ),
          if (date != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(intl.DateFormat('yyyy/MM/dd').format(date), style: const TextStyle(fontSize: 10, color: Colors.grey)),
                Text(intl.DateFormat('HH:mm').format(date), style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isDark ? Colors.white38 : Colors.black38)),
              ],
            ),
        ],
      ),
    );
 
    // تحسين الأداء: تفعيل الحركات لأول 10 عناصر فقط
    if (index < 10) {
      return card.animate().fadeIn(delay: (index * 50).ms).slideX(begin: 0.1);
    }
    return card;
  }
 
  Widget _smallInfoTile(IconData icon, String label, {Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: (color ?? Colors.grey).withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: (color ?? Colors.grey)),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: (color ?? Colors.grey))),
        ],
      ),
    );
  }
}
