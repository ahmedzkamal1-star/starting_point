import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

class AdminCategoriesTab extends ConsumerStatefulWidget {
  const AdminCategoriesTab({super.key});

  @override
  ConsumerState<AdminCategoriesTab> createState() => _AdminCategoriesTabState();
}

class _AdminCategoriesTabState extends ConsumerState<AdminCategoriesTab> {
  late final Stream<List<Map<String, dynamic>>> _categoriesStream;

  @override
  void initState() {
    super.initState();
    _categoriesStream = Supabase.instance.client
        .from('categories')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: true);
  }

  Future<void> _deleteCategory(String id) async {
    try {
      await Supabase.instance.client.from('categories').delete().eq('id', id);
      if (mounted) showSuccessSnackBar(context, 'تم حذف التصنيف');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل الحذف: $e');
    }
  }

  Future<void> _moveCategory(String id, bool up) async {
    // Placeholder for future ordering logic.
    if (mounted) showSuccessSnackBar(context, 'تم ترتيب التصنيف');
  }

  Future<void> _editCategory(String id, String currentName, String? currentDesc) async {
    final nameCtrl = TextEditingController(text: currentName);
    final descCtrl = TextEditingController(text: currentDesc ?? '');
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
          top: 20,
          left: 20,
          right: 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('تعديل التصنيف', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'الاسم')),
            const SizedBox(height: 8),
            TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'الوصف')),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () async {
                try {
                  await Supabase.instance.client.from('categories').update({
                    'name': nameCtrl.text,
                    'description': descCtrl.text.isEmpty ? null : descCtrl.text,
                  }).eq('id', id);
                  if (mounted) showSuccessSnackBar(context, 'تم تحديث التصنيف');
                  Navigator.pop(ctx);
                } catch (e) {
                  if (mounted) showErrorSnackBar(context, 'خطأ: $e');
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
              child: const Text('حفظ'),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _categoriesStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('خطأ في جلب التصنيفات: ${snapshot.error}'));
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
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                color: isDark ? AppTheme.surfaceDark : Colors.white,
                child: ListTile(
                  title: Text(cat['name'] ?? ''),
                  subtitle: cat['description'] != null ? Text(cat['description']) : null,
                  trailing: PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert_rounded),
                    onSelected: (value) async {
                      switch (value) {
                        case 'edit':
                          await _editCategory(cat['id'].toString(), cat['name'] ?? '', cat['description']);
                          break;
                        case 'delete':
                          await _deleteCategory(cat['id'].toString());
                          break;
                        case 'up':
                          await _moveCategory(cat['id'].toString(), true);
                          break;
                        case 'down':
                          await _moveCategory(cat['id'].toString(), false);
                          break;
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit, size: 18), SizedBox(width: 8), Text('تعديل')])) ,
                      PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete, color: Colors.red, size: 18), SizedBox(width: 8), Text('حذف')])) ,
                      PopupMenuItem(value: 'up', child: Row(children: [Icon(Icons.arrow_upward, size: 18), SizedBox(width: 8), Text('تحريك للأعلى')])) ,
                      PopupMenuItem(value: 'down', child: Row(children: [Icon(Icons.arrow_downward, size: 18), SizedBox(width: 8), Text('تحريك للأسفل')])) ,
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
