import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart'; 
 
class CouponManagementScreen extends StatefulWidget {
  const CouponManagementScreen({super.key});
 
  @override
  State<CouponManagementScreen> createState() => _CouponManagementScreenState();
}
 
class _CouponManagementScreenState extends State<CouponManagementScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  static const _tabKeys = ['all', 'active', 'expired'];
  String get _filterStatus => _tabKeys[_tabController.index];
 
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this)..addListener(() => setState(() {}));
    _searchCtrl.addListener(() => setState(() => _searchQuery = _searchCtrl.text.trim()));
  }
 
  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }
 
  DateTime? _parseDate(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
  bool _isExpired(Map<String, dynamic> d) {
    final exp = _parseDate(d['expiry_date']);
    return exp != null && exp.isBefore(DateTime.now());
  }
  bool _isActive(Map<String, dynamic> d) => d['is_active'] ?? true;
  bool _isReallyActive(Map<String, dynamic> d) => _isActive(d) && !_isExpired(d);
 
  List<Map<String, dynamic>> _filter(List<Map<String, dynamic>> all) {
    var list = all;
    if (_filterStatus == 'active') list = list.where(_isReallyActive).toList();
    else if (_filterStatus == 'expired') list = list.where((d) => _isExpired(d) || !_isActive(d)).toList();
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list.where((d) => (d['code'] ?? '').toString().toLowerCase().contains(q) || (d['apply_to'] ?? '').toString().toLowerCase().contains(q)).toList();
    }
    return list;
  }
 
  SupabaseClient get _sb => Supabase.instance.client;
 
  Future<void> _toggleActive(String id, bool newVal) async {
    try {
      await _sb.from('coupons').update({'is_active': newVal}).eq('id', id);
      if (mounted) showSuccessSnackBar(context, 'تم تحديث حالة الكوبون بنجاح!');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل التحديث: $e');
    }
  }
 
  Future<void> _delete(String id) async {
    try {
      await _sb.from('coupons').delete().eq('id', id);
      if (mounted) showSuccessSnackBar(context, 'تم حذف الكوبون!');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل الحذف: $e');
    }
  }
 
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = AppTheme.primaryColor;
    final bgColor = isDark ? AppTheme.backgroundDark : const Color(0xFFF2F5FF);
 
    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bgColor,
        appBar: _buildAppBar(isDark, primaryColor, bgColor),
        body: StreamBuilder<List<Map<String, dynamic>>>(
          stream: _sb.from('coupons').stream(primaryKey: ['id']).order('created_at', ascending: false),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) return Center(child: Text('خطأ: ${snap.error}'));
            final all = snap.data ?? [];
            final filtered = _filter(all);
            if (all.isEmpty) return _buildEmptyState(isDark, primaryColor);
            return Column(
              children: [
                _buildSearchBar(isDark, primaryColor),
                _buildStatsRow(all, isDark),
                Expanded(
                  child: filtered.isEmpty 
                    ? const Center(child: Text('لا توجد نتائج'))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) => _CouponCard(data: filtered[i], isDark: isDark, index: i, onToggle: (val) => _toggleActive(filtered[i]['id'].toString(), val), onDelete: () => _delete(filtered[i]['id'].toString())),
                      ),
                ),
              ],
            );
          },
        ),
        floatingActionButton: _buildFab(primaryColor),
      ),
    );
  }
 
  PreferredSizeWidget _buildAppBar(bool isDark, Color primaryColor, Color bgColor) {
    return AppBar(
      backgroundColor: bgColor, elevation: 0, centerTitle: true,
      title: const Text('إدارة الكوبونات 🏷️', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(50),
        child: TabBar(
          controller: _tabController,
          indicatorColor: primaryColor,
          labelColor: primaryColor,
          unselectedLabelColor: Colors.grey,
          tabs: const [Tab(text: 'الكل'), Tab(text: 'نشطة ✅'), Tab(text: 'منتهية ⛔')],
        ),
      ),
    );
  }
 
  Widget _buildSearchBar(bool isDark, Color primaryColor) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: TextField(
        controller: _searchCtrl,
        decoration: InputDecoration(
          hintText: 'ابحث عن كود...',
          prefixIcon: Icon(Icons.search, color: primaryColor),
          filled: true,
          fillColor: isDark ? AppTheme.surfaceDark : Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
        ),
      ),
    );
  }
 
  Widget _buildStatsRow(List<Map<String, dynamic>> all, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _StatChip(label: 'الإجمالي', value: '${all.length}', color: Colors.blue, isDark: isDark),
          _StatChip(label: 'نشطة', value: '${all.where(_isReallyActive).length}', color: Colors.green, isDark: isDark),
          _StatChip(label: 'منتهية', value: '${all.where((d) => _isExpired(d) || !_isActive(d)).length}', color: Colors.red, isDark: isDark),
        ],
      ),
    );
  }
 
  Widget _buildEmptyState(bool isDark, Color primaryColor) {
    return const Center(child: Text('لا توجد كوبونات متاحة'));
  }
 
  void _showAddCouponDialog() {
    final codeController = TextEditingController();
    final valueController = TextEditingController();
    final pointCostController = TextEditingController();
    String type = 'percentage';
    DateTime? expiryDate;
    List<Map<String, dynamic>> selectedCourses = [];
    List<Map<String, dynamic>> allCourses = [];
    bool isLoadingCourses = true;

    // Fetch courses
    _sb.from('courses').select('id, title').then((data) {
      allCourses = List<Map<String, dynamic>>.from(data);
      isLoadingCourses = false;
    });
 
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
 
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Container(
              margin: const EdgeInsets.all(16),
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
                left: 20,
                right: 20,
                top: 20,
              ),
              decoration: BoxDecoration(
                color: isDark ? AppTheme.surfaceDark : Theme.of(context).scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(30),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'إنشاء كوبون خصم جديد 🎫',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: codeController,
                    decoration: InputDecoration(
                      labelText: 'كود الكوبون (مثال: START20)',
                      prefixIcon: const Icon(Icons.qr_code, color: AppTheme.primaryColor),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: valueController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'قيمة الخصم',
                      prefixIcon: const Icon(Icons.money, color: AppTheme.primaryColor),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: type,
                    decoration: InputDecoration(
                      labelText: 'نوع الخصم',
                      prefixIcon: const Icon(Icons.category, color: AppTheme.primaryColor),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'percentage', child: Text('نسبة مئوية (%)')),
                      DropdownMenuItem(value: 'fixed', child: Text('مبلغ ثابت (ج.م)')),
                    ],
                    onChanged: (v) => setDialogState(() => type = v!),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: pointCostController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'سعر الكوبون بالنقاط (للمتجر)',
                      prefixIcon: const Icon(Icons.stars, color: Colors.amber),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                      hintText: 'مثلاً: 500',
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Divider(),
                  const Text('تقييد الكوبون لكورسات معينة (اختياري)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 8),
                  Container(
                    height: 150,
                    decoration: BoxDecoration(
                      border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: isLoadingCourses 
                      ? const Center(child: CircularProgressIndicator())
                      : ListView.builder(
                          itemCount: allCourses.length,
                          itemBuilder: (context, i) {
                            final course = allCourses[i];
                            final isSelected = selectedCourses.any((c) => c['id'] == course['id']);
                            return CheckboxListTile(
                              title: Text(course['title'] ?? 'بدون عنوان', style: const TextStyle(fontSize: 12)),
                              value: isSelected,
                              onChanged: (val) {
                                setDialogState(() {
                                  if (val == true) {
                                    selectedCourses.add(course);
                                  } else {
                                    selectedCourses.removeWhere((c) => c['id'] == course['id']);
                                  }
                                });
                              },
                            );
                          },
                        ),
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    title: Text(expiryDate == null ? 'تحديد تاريخ الانتهاء (اختياري)' : 'ينتهي في: ${DateFormat('yyyy-MM-dd').format(expiryDate!)}'),
                    leading: const Icon(Icons.calendar_today, color: AppTheme.primaryColor),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: isDark ? Colors.white10 : Colors.black12)),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: DateTime.now().add(const Duration(days: 7)),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) setDialogState(() => expiryDate = picked);
                    },
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () async {
                      if (codeController.text.isEmpty || valueController.text.isEmpty) return;
                      try {
                        await _sb.from('coupons').insert({
                          'code': codeController.text.toUpperCase().trim(),
                          'value': double.parse(valueController.text),
                          'type': type,
                          'is_active': true,
                          'point_cost': pointCostController.text.isNotEmpty ? int.parse(pointCostController.text) : null,
                          'allowed_courses': selectedCourses.map((c) => c['id']).toList(),
                          'expiry_date': expiryDate?.toIso8601String(),
                          'created_at': DateTime.now().toIso8601String(),
                        });
                        if (mounted) {
                          Navigator.pop(context);
                          showSuccessSnackBar(context, 'تم إنشاء الكوبون بنجاح! 🎉');
                        }
                      } catch (e) {
                        showErrorSnackBar(context, 'خطأ: $e');
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                      backgroundColor: AppTheme.primaryColor,
                    ),
                    child: const Text('حفظ ونشر الكوبون', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
 
  Widget _buildFab(Color primaryColor) {
    return FloatingActionButton.extended(
      onPressed: _showAddCouponDialog, 
      backgroundColor: primaryColor, 
      icon: const Icon(Icons.add, color: Colors.white), 
      label: const Text('كوبون جديد', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))
    );
  }
}
 
class _CouponCard extends StatelessWidget {
  const _CouponCard({required this.data, required this.isDark, required this.index, required this.onToggle, required this.onDelete});
  final Map<String, dynamic> data; final bool isDark; final int index; final Function(bool) onToggle; final VoidCallback onDelete;
  @override
  Widget build(BuildContext context) {
    final bool isActive = data['is_active'] ?? true;
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: isDark ? AppTheme.surfaceDark : Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 5)]),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, 
              children: [
                Text(data['code'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: AppTheme.primaryColor)), 
                Text('خصم: ${data['value']}${data['type'] == 'percentage' ? '%' : ' ج.م'}', style: const TextStyle(fontSize: 13, color: Colors.grey)),
                if (data['point_cost'] != null)
                  Text('سعر المتجر: ${data['point_cost']} نقطة 🪙', style: const TextStyle(fontSize: 11, color: Colors.amber, fontWeight: FontWeight.bold)),
                if (data['allowed_courses'] != null && (data['allowed_courses'] as List).isNotEmpty)
                  Text('مقيد لـ ${(data['allowed_courses'] as List).length} كورسات', style: const TextStyle(fontSize: 10, color: Colors.blue)),
              ]
            ),
          ),
          Switch(value: isActive, onChanged: onToggle, activeColor: Colors.green),
          IconButton(onPressed: onDelete, icon: const Icon(Icons.delete_outline, color: Colors.redAccent)),
        ],
      ),
    ).animate().fadeIn(delay: (index * 50).ms);
  }
}
 
class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.value, required this.color, required this.isDark});
  final String label, value; final Color color; final bool isDark;
  @override
  Widget build(BuildContext context) {
    return Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)), child: Column(children: [Text(value, style: TextStyle(fontWeight: FontWeight.bold, color: color)), Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey))]));
  }
}
