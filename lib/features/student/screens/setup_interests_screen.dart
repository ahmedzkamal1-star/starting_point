import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import '../../auth/providers/auth_provider.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

class SetupInterestsScreen extends ConsumerStatefulWidget {
  const SetupInterestsScreen({super.key});

  @override
  ConsumerState<SetupInterestsScreen> createState() => _SetupInterestsScreenState();
}

class _SetupInterestsScreenState extends ConsumerState<SetupInterestsScreen> {
  String? _selectedStage;
  String? _selectedYear;
  bool _isLoading = false;

  final Map<String, List<String>> _stages = {
    'الابتدائي': ['الصف الأول', 'الصف الثاني', 'الصف الثالث', 'الصف الرابع', 'الصف الخامس', 'الصف السادس'],
    'الإعدادي': ['الصف الأول الإعدادي', 'الصف الثاني الإعدادي', 'الصف الثالث الإعدادي'],
    'الثانوي': ['الصف الأول الثانوي', 'الصف الثاني الثانوي', 'الصف الثالث الثانوي'],
    'الجامعي': ['الفرقة الأولى', 'الفرقة الثانية', 'الفرقة الثالثة', 'الفرقة الرابعة', 'دراسات عليا'],
  };

  Future<void> _saveInterests() async {
    if (_selectedStage == null || _selectedYear == null) {
      showErrorSnackBar(context, 'يرجى اختيار المرحلة والسنة الدراسية ⚠️');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid != null) {
        await Supabase.instance.client.from('profiles').update({
          'stage': _selectedStage,
          'year': _selectedYear,
        }).eq('id', uid);
        
        ref.invalidate(userModelProvider);
        if (mounted) {
          Navigator.pop(context);
          showSuccessSnackBar(context, 'تم تخصيص تجربتك بنجاح! ✨');
        }
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'حدث خطأ أثناء الحفظ: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        body: Stack(
          children: [
            // Background Decor
            Positioned(
              top: -100,
              right: -100,
              child: Container(width: 300, height: 300, decoration: BoxDecoration(shape: BoxShape.circle, color: AppTheme.primaryColor.withValues(alpha: 0.1), boxShadow: [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.1), blurRadius: 100)])),
            ),

            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 40),
                    const Text('مرحباً بك في رحلتك الجديدة! 🚀', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)).animate().fadeIn().slideX(),
                    const SizedBox(height: 12),
                    const Text('لنخصص لك المحتوى التعليمي الأنسب، أخبرنا عن مستواك الدراسي الحالي:', style: TextStyle(fontSize: 16, color: Colors.grey)).animate().fadeIn(delay: 200.ms),
                    const SizedBox(height: 40),

                    // Stage Selection
                    const Text('المرحلة الدراسية:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                    const SizedBox(height: 16),
                    _buildStageGrid(),
                    
                    const SizedBox(height: 32),

                    // Year Selection
                    if (_selectedStage != null) ...[
                      const Text('السنة الدراسية:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)).animate().fadeIn(),
                      const SizedBox(height: 16),
                      _buildYearList(),
                    ],

                    const Spacer(),
                    
                    SizedBox(
                      width: double.infinity,
                      height: 60,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _saveInterests,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          elevation: 5,
                          shadowColor: AppTheme.primaryColor.withValues(alpha: 0.4),
                        ),
                        child: _isLoading 
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text('ابدأ الآن ✨', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                      ),
                    ).animate().fadeIn(delay: 500.ms).slideY(begin: 0.5),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStageGrid() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 2.5,
      ),
      itemCount: _stages.keys.length,
      itemBuilder: (context, index) {
        final stage = _stages.keys.elementAt(index);
        final isSelected = _selectedStage == stage;
        return InkWell(
          onTap: () => setState(() { _selectedStage = stage; _selectedYear = null; }),
          child: AnimatedContainer(
            duration: 300.ms,
            decoration: BoxDecoration(
              color: isSelected ? AppTheme.primaryColor : (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1E293B) : Colors.white),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: isSelected ? AppTheme.primaryColor : Colors.grey.withValues(alpha: 0.2)),
              boxShadow: isSelected ? [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))] : [],
            ),
            child: Center(
              child: Text(stage, style: TextStyle(fontWeight: FontWeight.bold, color: isSelected ? Colors.white : null)),
            ),
          ),
        ).animate().fadeIn(delay: (index * 100).ms).scale();
      },
    );
  }

  Widget _buildYearList() {
    final years = _stages[_selectedStage] ?? [];
    return SizedBox(
      height: 50,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: years.length,
        itemBuilder: (context, index) {
          final year = years[index];
          final isSelected = _selectedYear == year;
          return Padding(
            padding: const EdgeInsets.only(left: 12),
            child: ChoiceChip(
              label: Text(year),
              selected: isSelected,
              onSelected: (val) => setState(() => _selectedYear = year),
              selectedColor: AppTheme.primaryColor,
              labelStyle: TextStyle(color: isSelected ? Colors.white : null, fontWeight: FontWeight.bold),
              backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1E293B) : Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          );
        },
      ),
    );
  }
}
