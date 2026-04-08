import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/theme/app_theme.dart';

class RewardsShopScreen extends ConsumerWidget {
  const RewardsShopScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userModelProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('متجر استبدال النقاط 🎁'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // رصيد النقاط الحالي
          Container(
            padding: const EdgeInsets.all(24),
            color: AppTheme.primaryColor.withOpacity(0.05),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.stars, color: Colors.amber, size: 32),
                const SizedBox(width: 12),
                Text(
                  'رصيدك الحالي: ${user?.points ?? 0} نقطة',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('coupons')
                  .where('isActive', isEqualTo: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text('لا توجد كوبونات متاحة حالياً 🏷️'));
                }

                final coupons = snapshot.data!.docs;

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: coupons.length,
                  itemBuilder: (context, index) {
                    final data = coupons[index].data() as Map<String, dynamic>;
                    final cost = data['pointCost'] ?? 100;
                    final canAfford = (user?.points ?? 0) >= cost;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(16),
                        leading: const CircleAvatar(
                          backgroundColor: AppTheme.primaryColor,
                          child: Icon(Icons.local_offer, color: Colors.white),
                        ),
                        title: Text(
                          'خصم ${data['discount'] ?? '10%'}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                        subtitle: Text('كلفة الاستبدال: $cost نقطة'),
                        trailing: ElevatedButton(
                          onPressed: canAfford ? () => _buyCoupon(context, ref, coupons[index].id, data, user!.points) : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: canAfford ? AppTheme.primaryColor : Colors.grey,
                          ),
                          child: const Text('استبدال'),
                        ),
                      ),
                    ).animate().fadeIn(delay: (100 * index).ms).slideY(begin: 0.1);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _buyCoupon(BuildContext context, WidgetRef ref, String couponId, Map<String, dynamic> couponData, int currentPoints) async {
    final cost = couponData['pointCost'] ?? 100;
    final userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الاستبدال 🔄'),
        content: Text('هل تريد خصم $cost نقطة مقابل كوبون خصم ${couponData['discount']}؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('تأكيد')),
        ],
      ),
    );

    if (confirm == true) {
      try {
        // 1. خصم النقاط من المستخدم
        await FirebaseFirestore.instance.collection('users').doc(userId).update({
          'points': currentPoints - cost,
        });

        // 2. تسجيل الكوبون للمستخدم (هنا نفترض إضافة كولكشن داخلي أو مجرد رسالة نجاح)
        await FirebaseFirestore.instance.collection('users').doc(userId).collection('my_coupons').add({
          'code': couponData['code'],
          'discount': couponData['discount'],
          'purchasedAt': FieldValue.serverTimestamp(),
        });

        if (context.mounted) {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('مبروك! 🥳🎉'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('تم الحصول على الكوبون بنجاح:'),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.primaryColor),
                    ),
                    child: Text(
                      couponData['code'],
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: 2),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('استخدمه عند شراء الكورسات القادمة!', textAlign: TextAlign.center),
                ],
              ),
              actions: [
                ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('رائع!')),
              ],
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('حدث خطأ أثناء الاستبدال')));
        }
      }
    }
  }
}
