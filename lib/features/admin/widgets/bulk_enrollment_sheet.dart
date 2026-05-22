import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/services/admin_service.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

class BulkEnrollmentSheet extends StatefulWidget {
  final AdminService adminService;
  const BulkEnrollmentSheet({required this.adminService});

  @override
  State<BulkEnrollmentSheet> createState() => _BulkEnrollmentSheetState();
}

class _BulkEnrollmentSheetState extends State<BulkEnrollmentSheet> {
  String? _selectedCourseId;
  String _searchQuery = '';
  List<String> _selectedStudentIds = [];
  bool _isLoading = false;
  
  final List<String> _stages = ['الكل', 'الابتدائي', 'الإعدادي', 'الثانوي', 'الجامعي'];
  String _selectedStage = 'الكل';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.of(context).size;

    return Container(
      height: size.height * 0.85,
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        children: [
          _buildHeader(isDark),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildCourseSelection(isDark),
                  const SizedBox(height: 20),
                  _buildStudentFilters(isDark),
                  const SizedBox(height: 20),
                  _buildStudentsList(isDark),
                ],
              ),
            ),
          ),
          _buildFooter(isDark),
        ],
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: isDark ? Colors.white10 : Colors.black12)),
      ),
      child: Row(
        children: [
          const Icon(Icons.group_add_rounded, color: AppTheme.primaryColor),
          const SizedBox(width: 12),
          const Text('تفعيل جماعي للطلاب 👥', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const Spacer(),
          IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
        ],
      ),
    );
  }

  Widget _buildCourseSelection(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('1. اختر الكورس المطلوب 📺', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
        const SizedBox(height: 10),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: Supabase.instance.client.from('courses').select('id, title').eq('is_published', true),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const LinearProgressIndicator();
            final courses = snapshot.data!;
            return DropdownButtonFormField<String>(
              value: _selectedCourseId,
              dropdownColor: isDark ? AppTheme.surfaceDark : Colors.white,
              decoration: InputDecoration(
                filled: true,
                fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.shade50,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
              ),
              hint: const Text('اختر من القائمة...'),
              items: courses.map((c) => DropdownMenuItem(value: c['id'].toString(), child: Text(c['title']))).toList(),
              onChanged: (val) => setState(() => _selectedCourseId = val),
            );
          },
        ),
      ],
    );
  }

  Widget _buildStudentFilters(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('2. ابحث عن الطلاب 🔍', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: 'الاسم أو الإيميل...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.shade50,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: 10),
            _buildStageFilter(isDark),
          ],
        ),
      ],
    );
  }

  Widget _buildStageFilter(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(15),
      ),
      child: DropdownButton<String>(
        value: _selectedStage,
        underline: const SizedBox(),
        items: _stages.map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 12)))).toList(),
        onChanged: (v) => setState(() => _selectedStage = v!),
      ),
    );
  }

  Widget _buildStudentsList(bool isDark) {
    return Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _fetchStudents(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.isEmpty) return const Center(child: Text('لم يتم العثور على طلاب'));

          final students = snapshot.data!;
          return ListView.builder(
            itemCount: students.length,
            itemBuilder: (context, i) {
              final s = students[i];
              final id = s['id'];
              final isSelected = _selectedStudentIds.contains(id);
              return CheckboxListTile(
                value: isSelected,
                title: Text(s['name'] ?? 'بدون اسم', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${s['year'] ?? ''} - ${s['email'] ?? ''}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                activeColor: AppTheme.primaryColor,
                onChanged: (val) {
                  setState(() {
                    if (val == true) _selectedStudentIds.add(id);
                    else _selectedStudentIds.remove(id);
                  });
                },
              );
            },
          );
        },
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _fetchStudents() async {
    var query = Supabase.instance.client.from('profiles').select().eq('role', 'student');
    if (_selectedStage != 'الكل') {
      query = query.eq('stage', _selectedStage);
    }
    final data = await query;
    if (_searchQuery.isEmpty) return List<Map<String, dynamic>>.from(data);
    return List<Map<String, dynamic>>.from(data.where((s) {
      final name = (s['name'] ?? '').toString().toLowerCase();
      final email = (s['email'] ?? '').toString().toLowerCase();
      return name.contains(_searchQuery.toLowerCase()) || email.contains(_searchQuery.toLowerCase());
    }));
  }

  Widget _buildFooter(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: isDark ? Colors.white10 : Colors.black12)),
      ),
      child: Row(
        children: [
          Text('${_selectedStudentIds.length} طالب مختار', style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
          const Spacer(),
          ElevatedButton(
            onPressed: (_selectedCourseId == null || _selectedStudentIds.isEmpty || _isLoading) ? null : _handleBulkEnroll,
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12)),
            child: _isLoading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('تأكيد التفعيل 🚀'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleBulkEnroll() async {
    setState(() => _isLoading = true);
    try {
      await widget.adminService.bulkEnroll(
        studentIds: _selectedStudentIds,
        courseId: _selectedCourseId!,
      );
      if (mounted) {
        showSuccessSnackBar(context, 'تم تفعيل الكورس لـ ${_selectedStudentIds.length} طالب بنجاح! ✨');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل التفعيل: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}
