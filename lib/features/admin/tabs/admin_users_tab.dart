import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../common/chat_screen.dart';

class AdminUsersTab extends ConsumerStatefulWidget {
  const AdminUsersTab({super.key});

  @override
  ConsumerState<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends ConsumerState<AdminUsersTab> {
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;

  void _openChat(String uid, String name) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => 
      ChatScreen(chatId: uid, otherUserName: name)
    ));
  }

  void _showEditDialog(BuildContext context, String uid, Map<String, dynamic> data) {
    final nameController = TextEditingController(text: data['name']);
    final phoneController = TextEditingController(text: data['phone']);
    final pointsController = TextEditingController(text: (data['points'] ?? 0).toString());

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تعديل بيانات المستخدم ✏️'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameController, decoration: const InputDecoration(labelText: 'الاسم')),
              TextField(controller: phoneController, decoration: const InputDecoration(labelText: 'رقم الهاتف')),
              TextField(controller: pointsController, decoration: const InputDecoration(labelText: 'النقاط'), keyboardType: TextInputType.number),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              await FirebaseFirestore.instance.collection('users').doc(uid).update({
                'name': nameController.text,
                'phone': phoneController.text,
                'points': int.tryParse(pointsController.text) ?? 0,
              });
              Navigator.of(context).pop();
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  void _showAlertDialog(BuildContext context, String uid, String userName) {
    final msgController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('تنبيه لـ $userName 🔔'),
        content: TextField(
          controller: msgController,
          decoration: const InputDecoration(hintText: 'اكتب رسالة التنبيه هنا...'),
          maxLines: 3,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              if (msgController.text.isNotEmpty) {
                // إرسال التنبيه لـ Firestore ليظهر عند الطالب
                await FirebaseFirestore.instance.collection('users').doc(uid).collection('notifications').add({
                  'title': 'تنبيه من الإدارة 📢',
                  'desc': msgController.text,
                  'timestamp': FieldValue.serverTimestamp(),
                  'type': 'admin',
                  'isRead': false,
                });
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إرسال التنبيه بنجاح ✅')));
              }
            },
            child: const Text('إرسال الآن'),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleFreeze(String uid, bool currentStatus) async {
    await FirebaseFirestore.instance.collection('users').doc(uid).update({
      'isFrozen': !currentStatus,
    });
  }

  Future<void> _deleteUser(BuildContext context, String uid) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف الحساب نهائياً؟ ⚠️'),
        content: const Text('هل أنت متأكد؟ ستحذف جميع بيانات هذا الطالب ولا يمكن التراجع.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف الآن', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await FirebaseFirestore.instance.collection('users').doc(uid).delete();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _isSearching
          ? TextField(
              controller: _searchController,
              autofocus: true,
              style: const TextStyle(color: Colors.white, fontSize: 18),
              decoration: const InputDecoration(
                hintText: 'ابحث بالاسم، الإيميل، أو الهاتف...',
                hintStyle: TextStyle(color: Colors.white60),
                border: InputBorder.none,
              ),
              onChanged: (val) => setState(() => _searchQuery = val),
            )
          : const Text('إدارة الطلاب والمستخدمين'),
        actions: [
          IconButton(
            icon: Icon(_isSearching ? Icons.close : Icons.search),
            onPressed: () {
              setState(() {
                if (_isSearching) {
                  _searchQuery = '';
                  _searchController.clear();
                }
                _isSearching = !_isSearching;
              });
            },
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('users').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const Center(child: Text('لا يوجد مستخدمون'));

          var filteredDocs = snapshot.data!.docs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final searchFields = [
              data['name']?.toString().toLowerCase() ?? '',
              data['email']?.toString().toLowerCase() ?? '',
              data['phone']?.toString().toLowerCase() ?? '',
            ];
            return searchFields.any((field) => field.contains(_searchQuery.toLowerCase()));
          }).toList();

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: filteredDocs.length,
            itemBuilder: (context, index) {
              final doc = filteredDocs[index];
              final data = doc.data() as Map<String, dynamic>;
              final isFrozen = data['isFrozen'] ?? false;
              final points = data['points'] ?? 0;
              final isTeacher = data['role'] == 'teacher' || data['role'] == 'admin';

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: isFrozen ? const BorderSide(color: Colors.redAccent, width: 0.5) : BorderSide.none,
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isFrozen ? Colors.redAccent : AppTheme.primaryColor.withOpacity(0.1),
                    child: Icon(isTeacher ? Icons.admin_panel_settings : Icons.person, color: isFrozen ? Colors.white : AppTheme.primaryColor),
                  ),
                  title: Text(data['name'] ?? 'طالب جديد', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('$points نقطة 🌟 | ${data['phone'] ?? 'بدون هاتف'}'),
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'chat') _openChat(doc.id, data['name'] ?? 'طالب');
                      if (value == 'edit') _showEditDialog(context, doc.id, data);
                      if (value == 'alert') _showAlertDialog(context, doc.id, data['name'] ?? 'طالب');
                      if (value == 'freeze') _toggleFreeze(doc.id, isFrozen);
                      if (value == 'delete') _deleteUser(context, doc.id);
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(value: 'chat', child: Text('💬 مراسلة فورية')),
                      const PopupMenuItem(value: 'edit', child: Text('📝 تعديل البيانات')),
                      const PopupMenuItem(value: 'alert', child: Text('📢 إرسال تنبيه')),
                      PopupMenuItem(
                        value: 'freeze',
                        child: Text(isFrozen ? '🔓 إلغاء التجميد' : '❄️ تجميد الحساب', style: TextStyle(color: isFrozen ? Colors.green : Colors.redAccent)),
                      ),
                      const PopupMenuItem(value: 'delete', child: Text('🗑️ حذف نهائي', style: TextStyle(color: Colors.red))),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          // عرض ملخص الأمان "الدرع الأزرق"
          showModalBottomSheet(
            context: context,
            builder: (context) => Container(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.security, size: 48, color: AppTheme.primaryColor),
                  const SizedBox(height: 16),
                  const Text('نظام الدرع الأزرق (Security Shield)', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('حماية المحتوى مفعمة بنسبة 100% لجميع الطلاب.', textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  ListTile(
                    leading: const Icon(Icons.block, color: Colors.redAccent),
                    title: const Text('تجميد جميع الحسابات المشبوهة'),
                    onTap: () => Navigator.pop(context),
                  ),
                  ListTile(
                    leading: const Icon(Icons.notification_important, color: Colors.orange),
                    title: const Text('إرسال تنبيه جماعي لجميع الطلاب'),
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
          );
        },
        backgroundColor: AppTheme.primaryColor,
        icon: const Icon(Icons.shield, color: Colors.white),
        label: const Text('حماية الدرع', style: TextStyle(color: Colors.white)),
      ),
    );
  }
}
