import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import 'package:one_pixel/core/services/community_service.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

import '../screens/admin_security_screen.dart';

class AdminCommunitiesTab extends StatelessWidget {
  const AdminCommunitiesTab({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: const Text('إدارة المجتمعات 🏘️', style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
          foregroundColor: isDark ? Colors.white : Colors.black87,
          elevation: 0,
          actions: [
            IconButton(
              icon: const Icon(Icons.gavel_rounded),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AdminSecurityScreen()),
                );
              },
              tooltip: 'إدارة المخالفات والحظر',
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _showCreateGroupDialog(context),
          label: const Text('إنشاء مجتمع جديد', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          icon: const Icon(Icons.add_business_rounded, color: Colors.white),
          backgroundColor: AppTheme.primaryColor,
        ),
        body: DefaultTabController(
          length: 2,
          child: Column(
            children: [
              const TabBar(
                tabs: [
                  Tab(text: 'المجتمعات النشطة'),
                  Tab(text: 'طلبات الإنشاء ⏳'),
                ],
                labelColor: AppTheme.primaryColor,
                unselectedLabelColor: Colors.grey,
                indicatorColor: AppTheme.primaryColor,
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _buildCommunitiesList(isApproved: true, isDark: isDark),
                    _buildCommunitiesList(isApproved: false, isDark: isDark),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCommunitiesList({required bool isApproved, required bool isDark}) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client
          .from('chat_groups')
          .stream(primaryKey: ['id'])
          .eq('is_approved', isApproved)
          .order('created_at', ascending: false),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isApproved ? Icons.groups_3_outlined : Icons.hourglass_empty_rounded,
                  size: 64,
                  color: Colors.grey.withValues(alpha: 0.5),
                ),
                const SizedBox(height: 16),
                Text(
                  isApproved ? 'لا توجد مجتمعات نشطة حالياً' : 'لا توجد طلبات معلقة',
                  style: const TextStyle(color: Colors.grey, fontSize: 16),
                ),
              ],
            ),
          );
        }

        return Center(
          child: SizedBox(
            width: MediaQuery.of(context).size.width > 900 ? 800 : MediaQuery.of(context).size.width,
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: snapshot.data!.length,
              itemBuilder: (context, index) {
                final data = snapshot.data![index];
                final String id = data['id'].toString();
                final String name = data['name'] ?? '';
                final String joinCode = data['join_code'] ?? '';
                
                return Card(
                  color: isDark ? AppTheme.surfaceDark : Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: isApproved 
                          ? (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03))
                          : Colors.orange.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(12),
                    leading: CircleAvatar(
                      backgroundColor: (isApproved ? Colors.green : Colors.orange).withValues(alpha: 0.1),
                      child: Icon(
                        isApproved ? Icons.verified_rounded : Icons.pending_actions_rounded,
                        color: isApproved ? Colors.green : Colors.orange,
                      ),
                    ),
                    title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('المنشئ: ${data['created_by'] ?? 'مجهول'}'),
                        // join_code requires explicit fetch or existence in schema, assumed exists
                        if (joinCode.isNotEmpty)
                          Text('كود الانضمام: $joinCode', style: const TextStyle(fontSize: 11, color: AppTheme.primaryColor)),
                      ],
                    ),
                    trailing: isApproved 
                      ? IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                          onPressed: () async {
                            final confirm = await PremiumDialogs.showAction(
                              context, 
                              'حذف المجتمع؟', 
                              'هل أنت متأكد من حذف مجتمع "$name"؟ لن يتمكن الطلاب من الوصول إليه مجدداً.',
                              btnText: 'حذف نهائي 🗑️',
                              btnColor: Colors.redAccent,
                            );
                            if (confirm == true) {
                              await CommunityService().deleteCommunity(id);
                            }
                          },
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.close, color: Colors.redAccent),
                              onPressed: () async {
                                final confirm = await PremiumDialogs.showAction(
                                  context, 
                                  'رفض الطلب وإعادة النقاط؟', 
                                  'سيتم رفض طلب إنشاء مجتمع "$name" وإعادة الـ 500 نقطة للطالب إذا كان هو المنشئ.',
                                  btnText: 'رفض وإعادة النقاط',
                                  btnColor: Colors.redAccent,
                                );
                                if (confirm == true) {
                                  await CommunityService().rejectAndRefundCommunity(id);
                                  if (context.mounted) showSuccessSnackBar(context, 'تم رفض الطلب وإعادة النقاط بنجاح ✨');
                                }
                              },
                            ),
                            ElevatedButton(
                              onPressed: () async {
                                await Supabase.instance.client.from('chat_groups').update({'is_approved': true}).eq('id', id);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: const Text('موافقة', style: TextStyle(color: Colors.white)),
                            ),
                          ],
                        ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  void _showCreateGroupDialog(BuildContext context) {
    final nameController = TextEditingController();
    final codeController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
          title: const Text('إنشاء مجتمع جديد 🏘️', style: TextStyle(fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController, 
                decoration: const InputDecoration(
                  labelText: 'اسم المجتمع *',
                  prefixIcon: Icon(Icons.badge_outlined),
                )
              ),
              const SizedBox(height: 12),
              TextField(
                controller: codeController, 
                decoration: const InputDecoration(
                  labelText: 'الرابط التعريفي أو الكود (بديل للـ ID)',
                  prefixIcon: Icon(Icons.link_rounded),
                )
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                nameController.dispose();
                codeController.dispose();
                Navigator.pop(context);
              }, 
              child: const Text('إلغاء', style: TextStyle(color: Colors.grey))
            ),
            StatefulBuilder(
              builder: (context, setDialogState) {
                bool isLocallyLoading = false;
                return ElevatedButton(
                  onPressed: isLocallyLoading ? null : () async {
                    final name = nameController.text.trim();
                    final code = codeController.text.trim();
                    if (name.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('يرجى إدخال اسم المجتمع ⚠️')));
                      return;
                    }

                    setDialogState(() => isLocallyLoading = true);
                    try {
                      // التحقق من وجود اسم مكرر قبل الإرسال
                      final existing = await Supabase.instance.client.from('chat_groups').select('id').eq('name', name).maybeSingle();
                      if (existing != null) {
                        if (context.mounted) showErrorSnackBar(context, 'يوجد مجتمع بهذا الاسم بالفعل!');
                        return;
                      }

                      await CommunityService().createCommunity(
                        name, 
                        'مجتمع رسمي', 
                        null, 
                        isApproved: true,
                        inviteCode: code.isNotEmpty ? code : null,
                      );
                      
                      if (context.mounted) Navigator.pop(context);
                    } catch (e) {
                      if (context.mounted) showErrorSnackBar(context, 'حدث خطأ: $e');
                    } finally {
                      setDialogState(() => isLocallyLoading = false);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: isLocallyLoading 
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('إنشاء وتفعيل', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                );
              }
            ),
          ],
        ),
      ),
    );
  }
}
