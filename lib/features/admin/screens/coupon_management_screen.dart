import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/theme/app_theme.dart';

class CouponManagementScreen extends StatefulWidget {
  const CouponManagementScreen({super.key});

  @override
  State<CouponManagementScreen> createState() => _CouponManagementScreenState();
}

class _CouponManagementScreenState extends State<CouponManagementScreen> {
  final _codeController = TextEditingController();
  final _discountController = TextEditingController();
  final _costController = TextEditingController();

  Future<void> _addCoupon() async {
    if (_codeController.text.isEmpty || _discountController.text.isEmpty) return;

    await FirebaseFirestore.instance.collection('coupons').add({
      'code': _codeController.text.toUpperCase(),
      'discount': _discountController.text,
      'pointCost': int.tryParse(_costController.text) ?? 100,
      'isActive': true,
      'createdAt': FieldValue.serverTimestamp(),
    });

    _codeController.clear();
    _discountController.clear();
    _costController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('إدارة الكوبونات 🏷️')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('coupons').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const Center(child: Text('لا توجد كوبونات'));

          final docs = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final isActive = data['isActive'] ?? true;
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.local_offer, color: AppTheme.primaryColor),
                  title: Text(data['code'], style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('الخصم: ${data['discount']} | التكلفة: ${data['pointCost'] ?? 100} نقطة'),
                  trailing: Switch(
                    value: isActive,
                    onChanged: (val) {
                      FirebaseFirestore.instance.collection('coupons').doc(docs[index].id).update({'isActive': val});
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddCouponDialog(context),
        backgroundColor: AppTheme.primaryColor,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('إنشاء كوبون جديد', style: TextStyle(color: Colors.white)),
      ),
    );
  }

  void _showAddCouponDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('كوبون جديد 🏷️'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: _codeController, decoration: const InputDecoration(labelText: 'الكود (مثلاً: WELCOME50)')),
            TextField(controller: _discountController, decoration: const InputDecoration(labelText: 'قيمة الخصم (مثلاً: 50% أو 50 ج.م)')),
            TextField(controller: _costController, decoration: const InputDecoration(labelText: 'سعر الاستبدال بالنقط'), keyboardType: TextInputType.number),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              await _addCoupon();
              if (context.mounted) Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
            child: const Text('إرسال الآن', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
