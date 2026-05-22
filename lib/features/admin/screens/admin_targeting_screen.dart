import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../courses/models/targeting_node_model.dart';
import '../../courses/services/targeting_service.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

class AdminTargetingScreen extends StatefulWidget {
  final bool isTab;
  const AdminTargetingScreen({super.key, this.isTab = false});

  @override
  State<AdminTargetingScreen> createState() => _AdminTargetingScreenState();
}

class _AdminTargetingScreenState extends State<AdminTargetingScreen> {
  final _targetingService = TargetingService();
  List<TargetingNode> _allNodes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTree();
  }

  Future<void> _loadTree() async {
    setState(() => _isLoading = true);
    final nodes = await _targetingService.getFullTree();
    setState(() {
      _allNodes = nodes;
      _isLoading = false;
    });
  }

  // دالة مساعدة لبناء العناصر الشجرية بشكل متداخل
  List<Widget> _buildTreeNodes(String? parentId, int depth) {
    final children = _allNodes.where((n) => n.parentId == parentId).toList();
    children.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

    return children.map((node) {
      final hasChildren = _allNodes.any((n) => n.parentId == node.id);

      return Padding(
        padding: EdgeInsets.only(right: depth * 16.0),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark ? Colors.grey[850]! : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(context).brightness == Brightness.dark ? Colors.grey[700]! : Colors.grey.shade300,
              width: 1,
            ),
          ),
          child: Column(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    depth == 0 
                        ? Icons.account_balance_rounded 
                        : (depth == 1 ? Icons.school_rounded : Icons.label_important_rounded),
                    color: AppTheme.primaryColor,
                    size: 20,
                  ),
                ),
                title: Row(
                  children: [
                    Text(
                      node.name,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    if (node.nameEn != null && node.nameEn!.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        '(${node.nameEn})',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.4),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
                subtitle: (node.ageMin != null || node.ageMax != null)
                    ? Text(
                        'العمر المناسب: ${node.ageMin ?? 0} - ${node.ageMax ?? "غير محدد"} سنة',
                        style: TextStyle(color: AppTheme.primaryColor.withValues(alpha: 0.8), fontSize: 11),
                      )
                    : null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline_rounded, color: Colors.green, size: 20),
                      tooltip: 'إضافة فئة فرعية',
                      onPressed: () => _showAddEditNodeDialog(parent: node),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_rounded, color: Colors.blue, size: 20),
                      tooltip: 'تعديل',
                      onPressed: () => _showAddEditNodeDialog(node: node),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                      tooltip: 'حذف',
                      onPressed: () => _deleteNode(node),
                    ),
                  ],
                ),
              ),
              if (hasChildren) ..._buildTreeNodes(node.id, depth + 1),
            ],
          ),
        ),
      );
    }).toList();
  }

  Future<void> _showAddEditNodeDialog({TargetingNode? node, TargetingNode? parent}) async {
    final isEdit = node != null;
    final nameController = TextEditingController(text: node?.name ?? '');
    final nameEnController = TextEditingController(text: node?.nameEn ?? '');
    final orderController = TextEditingController(text: node?.displayOrder.toString() ?? '0');
    final ageMinController = TextEditingController(text: node?.ageMin?.toString() ?? '');
    final ageMaxController = TextEditingController(text: node?.ageMax?.toString() ?? '');
    bool isActive = node?.isActive ?? true;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Directionality(
              textDirection: ui.TextDirection.rtl,
              child: AlertDialog(
                backgroundColor: AppTheme.surfaceDark,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                title: Text(
                  isEdit ? 'تعديل الفئة ✏️' : (parent != null ? 'إضافة فئة فرعية تحت "${parent.name}" ➕' : 'إضافة فئة رئيسية 🏛️'),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: nameController,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'اسم الفئة (عربي) *',
                          labelStyle: TextStyle(color: Colors.white70),
                          enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white30)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: nameEnController,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'الاسم بالإنجليزية (اختياري)',
                          labelStyle: TextStyle(color: Colors.white70),
                          enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white30)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: ageMinController,
                              keyboardType: TextInputType.number,
                              style: const TextStyle(color: Colors.white),
                              decoration: const InputDecoration(
                                labelText: 'أقل عمر',
                                labelStyle: TextStyle(color: Colors.white70),
                                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white30)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: ageMaxController,
                              keyboardType: TextInputType.number,
                              style: const TextStyle(color: Colors.white),
                              decoration: const InputDecoration(
                                labelText: 'أقصى عمر',
                                labelStyle: TextStyle(color: Colors.white70),
                                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white30)),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: orderController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'الترتيب للعرض',
                          labelStyle: TextStyle(color: Colors.white70),
                          enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white30)),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SwitchListTile(
                        title: const Text('نشط وتظهر للطلاب', style: TextStyle(color: Colors.white, fontSize: 14)),
                        value: isActive,
                        activeColor: AppTheme.primaryColor,
                        onChanged: (val) => setDialogState(() => isActive = val),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('إلغاء', style: TextStyle(color: Colors.white70)),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () async {
                      final name = nameController.text.trim();
                      if (name.isEmpty) {
                        showErrorSnackBar(context, 'يجب إدخال اسم الفئة');
                        return;
                      }

                      final displayOrder = int.tryParse(orderController.text) ?? 0;
                      final ageMin = int.tryParse(ageMinController.text);
                      final ageMax = int.tryParse(ageMaxController.text);

                      try {
                        if (isEdit) {
                          final result = await _targetingService.updateNode(node.id, {
                            'name': name,
                            'name_en': nameEnController.text.trim(),
                            'display_order': displayOrder,
                            'age_min': ageMin,
                            'age_max': ageMax,
                            'is_active': isActive,
                          });
                          if (result == null) {
                            if (mounted) showErrorSnackBar(context, 'فشل تعديل الفئة. تحقق من اتصال الإنترنت أو حالة قاعدة البيانات ❌');
                            return;
                          }
                          if (mounted) showSuccessSnackBar(context, 'تم تعديل الفئة بنجاح ✅');
                        } else {
                          final result = await _targetingService.createNode(
                            name: name,
                            nameEn: nameEnController.text.trim(),
                            parentId: parent?.id,
                            level: parent != null ? parent.level + 1 : 0,
                            displayOrder: displayOrder,
                            ageMin: ageMin,
                            ageMax: ageMax,
                            isActive: isActive,
                          );
                          if (result == null) {
                            if (mounted) showErrorSnackBar(context, 'فشل إضافة الفئة. تحقق من اتصال الإنترنت أو حالة قاعدة البيانات ❌');
                            return;
                          }
                          if (mounted) showSuccessSnackBar(context, 'تمت إضافة الفئة بنجاح ✅');
                        }

                        Navigator.pop(ctx);
                        _loadTree();
                      } catch (e) {
                        if (mounted) showErrorSnackBar(context, 'حدث خطأ غير متوقع: $e');
                      }
                    },
                    child: Text(isEdit ? 'حفظ' : 'إضافة', style: const TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _deleteNode(TargetingNode node) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: AppTheme.surfaceDark,
          title: const Text('تأكيد الحذف ⚠️', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: Text(
            'هل أنت متأكد من حذف فئة "${node.name}"؟\nسيؤدي هذا لحذف كافة الفئات المتداخلة تحتها نهائياً.',
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء', style: TextStyle(color: Colors.white70)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حذف نهائي', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );

    if (confirm == true) {
      final success = await _targetingService.deleteNode(node.id);
      if (success) {
        if (mounted) showSuccessSnackBar(context, 'تم حذف الفئة بنجاح 🗑️');
        _loadTree();
      } else {
        if (mounted) showErrorSnackBar(context, 'فشل الحذف، قد تكون الفئة مرتبطة بكورسات قائمة.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rootNodes = _allNodes.where((n) => n.parentId == null).toList();

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : Colors.white,
        appBar: AppBar(
          title: const Text('إدارة تصنيفات الكورسات 🏛️', style: TextStyle(fontWeight: FontWeight.w900)),
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: widget.isTab ? null : IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadTree,
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AppTheme.primaryColor,
          icon: const Icon(Icons.add, color: Colors.white),
          label: const Text('إضافة فئة رئيسية', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          onPressed: () => _showAddEditNodeDialog(),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor))
            : rootNodes.isEmpty
                ? const Center(
                    child: Text(
                      'لا توجد تصنيفات بعد. أضف فئة رئيسية للبدء.',
                      style: TextStyle(color: Colors.white30, fontSize: 16),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(24),
                    children: _buildTreeNodes(null, 0),
                  ).animate().fadeIn(duration: 400.ms),
      ),
    );
  }
}
