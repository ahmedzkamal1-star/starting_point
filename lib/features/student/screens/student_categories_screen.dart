// lib/features/student/screens/student_categories_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:one_pixel/core/theme/app_theme.dart';

class StudentCategoriesScreen extends ConsumerStatefulWidget {
  const StudentCategoriesScreen({super.key});

  @override
  ConsumerState<StudentCategoriesScreen> createState() =>
      _StudentCategoriesScreenState();
}

class _StudentCategoriesScreenState
    extends ConsumerState<StudentCategoriesScreen> {
  late Stream<List<Map<String, dynamic>>> _categoriesStream;

  @override
  void initState() {
    super.initState();
    _categoriesStream = Supabase.instance.client
        .from('categories')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor:
          isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('التصنيفات 🗂️',
            style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: _categoriesStream,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                  child: Text('خطأ في جلب التصنيفات: ${snapshot.error}'));
            }
            final categories = snapshot.data ?? [];
            if (categories.isEmpty) {
              return const Center(child: Text('لا توجد تصنيفات حالياً'));
            }
            return ListView.separated(
              itemCount: categories.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final cat = categories[index];
                return Card(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  color: isDark ? AppTheme.surfaceDark : Colors.white,
                  child: ListTile(
                    title: Text(cat['name'] ?? ''),
                    subtitle: cat['description'] != null
                        ? Text(cat['description'])
                        : null,
                    leading: const Icon(Icons.category_rounded,
                        color: AppTheme.primaryColor),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
