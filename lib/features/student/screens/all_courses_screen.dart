import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';

import 'package:one_pixel/core/theme/app_design_system.dart';
import 'package:one_pixel/core/widgets/app_design_components.dart';
import '../../courses/models/course_model.dart';
import '../course_details_screen.dart';
import 'package:one_pixel/core/utils/route_transitions.dart';
import 'package:one_pixel/features/courses/models/targeting_node_model.dart';
import 'package:one_pixel/features/courses/services/targeting_service.dart';
import 'package:flutter/cupertino.dart';
import '../widgets/redeem_code_dialog.dart';
import 'package:one_pixel/features/student/services/course_service.dart';

class AllCoursesScreen extends ConsumerStatefulWidget {
  final String? searchQuery;
  const AllCoursesScreen({super.key, this.searchQuery});

  @override
  ConsumerState<AllCoursesScreen> createState() => _AllCoursesScreenState();
}

class _AllCoursesScreenState extends ConsumerState<AllCoursesScreen> {
  // Logic is now in Riverpod
  @override
  void initState() {
    super.initState();
    if (widget.searchQuery != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(courseFiltersProvider.notifier).update((s) => s.copyWith(searchQuery: widget.searchQuery));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: context.bgColor,
        appBar: AppBar(
          backgroundColor: context.bgColor.withValues(alpha: 0.95),
          elevation: 0,
          centerTitle: true,
          title: Text('استكشف الكورسات 🧭', style: context.titleLarge),
          leading: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: AppSurfaceCard(
              padding: EdgeInsets.zero,
              onTap: () => Navigator.pop(context),
              child: const Icon(Icons.arrow_back_rounded, size: 20),
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: AppSurfaceCard(
                padding: EdgeInsets.zero,
                onTap: _showFilterSheet,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.tune_rounded, size: 20),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              _buildSearchBar(),
              _buildModernFilterBar(),
              _buildActiveFilters(),
              Expanded(child: _buildCoursesGrid()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    final filters = ref.watch(courseFiltersProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.sm),
      child: AppSurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (val) => ref.read(courseFiltersProvider.notifier).update((s) => s.copyWith(searchQuery: val)),
                style: context.bodyMedium,
                decoration: InputDecoration(
                  hintText: 'ابحث عن مادة، مدرس، أو كورس...',
                  hintStyle: context.caption,
                  prefixIcon: const Icon(Icons.search_rounded, color: AppColors.primary, size: 22),
                  suffixIcon: filters.searchQuery.isNotEmpty 
                      ? IconButton(icon: const Icon(Icons.close_rounded, size: 18), onPressed: () => ref.read(courseFiltersProvider.notifier).update((s) => s.copyWith(searchQuery: '')))
                      : null,
                  border: InputBorder.none,
                ),
              ),
            ),
            Container(width: 1, height: 24, color: context.borderColor, margin: const EdgeInsets.symmetric(horizontal: 4)),
            IconButton(
              icon: const Icon(Icons.vpn_key_rounded, color: AppColors.primary, size: 20),
              tooltip: 'تفعيل كود خاص',
              onPressed: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (context) => const RedeemCodeDialog(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernFilterBar() {
    final subjects = ['الكل', 'لغة عربية', 'رياضيات', 'كيمياء', 'فيزياء', 'أحياء', 'إنجليزي'];
    final filters = ref.watch(courseFiltersProvider);
    return Container(
      height: 50,
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        itemCount: subjects.length,
        itemBuilder: (context, index) {
          final isSelected = filters.selectedSubject == subjects[index];
          return Padding(
            padding: const EdgeInsets.only(left: 10),
            child: ChoiceChip(
              label: Text(subjects[index]),
              selected: isSelected,
              onSelected: (v) => ref.read(courseFiltersProvider.notifier).update((s) => s.copyWith(selectedSubject: subjects[index])),
              selectedColor: AppColors.primary,
              labelStyle: TextStyle(color: isSelected ? Colors.white : context.textPrimary, fontWeight: FontWeight.bold, fontSize: 12),
              backgroundColor: context.surfaceColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: isSelected ? AppColors.primary : context.borderColor)),
              showCheckmark: false,
            ),
          );
        },
      ),
    ).animate().fadeIn().slideX(begin: 0.1, end: 0);
  }

  Widget _buildActiveFilters() {
    final filters = ref.watch(courseFiltersProvider);
    if (filters.selectedStage == 'الكل' && filters.selectedSubject == 'الكل' && filters.priceFilter == 'الكل') return const SizedBox.shrink();
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        children: [
          if (filters.selectedStage != 'الكل') _filterChip(filters.selectedStage, () => ref.read(courseFiltersProvider.notifier).update((s) => s.copyWith(selectedStage: 'الكل'))),
          if (filters.selectedSubject != 'الكل') _filterChip(filters.selectedSubject, () => ref.read(courseFiltersProvider.notifier).update((s) => s.copyWith(selectedSubject: 'الكل'))),
          if (filters.priceFilter != 'الكل') _filterChip(filters.priceFilter, () => ref.read(courseFiltersProvider.notifier).update((s) => s.copyWith(priceFilter: 'الكل'))),
        ],
      ),
    );
  }

  Widget _filterChip(String label, VoidCallback onDelete) {
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.sm),
      child: AppSurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        color: AppColors.primary.withValues(alpha: 0.1),
        onTap: onDelete,
        child: Row(
          children: [
            Text(label, style: context.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold)),
            const SizedBox(width: 4),
            const Icon(Icons.close_rounded, size: 14, color: AppColors.primary),
          ],
        ),
      ),
    );
  }

  Widget _buildCoursesGrid() {
    final filteredCourses = ref.watch(filteredCoursesProvider);
    final coursesAsync = ref.watch(allCoursesStreamProvider);

    if (filteredCourses.isEmpty) {
      return coursesAsync.when(
        loading: () => GridView.builder(
          padding: const EdgeInsets.all(AppSpacing.lg),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 0.72, crossAxisSpacing: 16, mainAxisSpacing: 16),
          itemCount: 6,
          itemBuilder: (_, __) => AppAnimations.skeletonCard(),
        ),
        error: (e, _) => _buildEmptyState(Icons.error_outline_rounded, 'حدث خطأ أثناء تحميل الكورسات'),
        data: (_) => _buildEmptyState(Icons.search_off_rounded, 'لم نجد أي نتائج تطابق بحثك'),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(AppSpacing.lg),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.72,
        crossAxisSpacing: AppSpacing.md,
        mainAxisSpacing: AppSpacing.md,
      ),
      itemCount: filteredCourses.length,
      itemBuilder: (context, index) {
        return _buildCourseCard(filteredCourses[index], index);
      },
    );
  }

  Widget _buildCourseCard(CourseModel course, int index) {
    return AppSurfaceCard(
      padding: EdgeInsets.zero,
      onTap: () => Navigator.push(context, AppTransitions.fadeScaleRoute(CourseDetailsScreen(course: course))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Hero(
              tag: 'course_image_${course.id}',
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.md)),
                child: CachedNetworkImage(
                  imageUrl: course.imageUrl,
                  width: double.infinity, fit: BoxFit.cover,
                  placeholder: (context, url) => Shimmer.fromColors(
                    baseColor: context.surfaceColor,
                    highlightColor: context.borderColor,
                    child: Container(color: Colors.white),
                  ),
                  errorWidget: (_, __, ___) => Container(color: AppColors.primarySoft, child: const Icon(Icons.school)),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(course.title, style: context.bodyMedium.copyWith(fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(course.teacherName, style: context.caption.copyWith(fontSize: 10)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
                  child: Text(course.subject, style: const TextStyle(color: AppColors.primary, fontSize: 9, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(course.isFree ? 'مجاني' : '${course.currentPrice} ج.م', style: context.labelSmall.copyWith(color: AppColors.primary, fontWeight: FontWeight.w900)),
                    Row(
                      children: [
                        const Icon(Icons.star_rounded, color: AppColors.warning, size: 12),
                        Text('${course.averageRating}', style: context.labelSmall.copyWith(fontSize: 10)),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showFilterSheet() {
    final filters = ref.read(courseFiltersProvider);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(builder: (context, setSheetState) {
        final currentFilters = ref.watch(courseFiltersProvider);
        // Load targeting nodes asynchronously
        final targetingService = TargetingService();
        return FutureBuilder<List<TargetingNode>>(
          future: targetingService.getFullTree(),
          builder: (context, snapshot) {
            final nodes = snapshot.data ?? [];
            return Container(
              padding: const EdgeInsets.all(AppSpacing.xl),
              decoration: BoxDecoration(color: context.surfaceColor, borderRadius: const BorderRadius.vertical(top: Radius.circular(30))),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('فلترة البحث 🔍', style: context.titleLarge),
                  const SizedBox(height: AppSpacing.lg),
                  // مرحلة
                  _buildFilterRow('المرحلة', ['الكل', 'الابتدائي', 'الإعدادي', 'الثانوي'], currentFilters.selectedStage, (v) {
                    ref.read(courseFiltersProvider.notifier).update((s) => s.copyWith(selectedStage: v!));
                    setSheetState(() {});
                  }),
                  // سعر
                  _buildFilterRow('السعر', ['الكل', 'مجاني', 'مدفوع'], currentFilters.priceFilter, (v) {
                    ref.read(courseFiltersProvider.notifier).update((s) => s.copyWith(priceFilter: v!));
                    setSheetState(() {});
                  }),
                  // تصنيف (Targeting Nodes) – multi select via chips
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('التصنيف', style: context.caption),
                        Wrap(
                          spacing: 8,
                          children: nodes.map((node) {
                            final selected = currentFilters.selectedTargetNodeIds.contains(node.id);
                            return FilterChip(
                              label: Text(node.name),
                              selected: selected,
                              onSelected: (bool value) {
                                final newIds = List<String>.from(currentFilters.selectedTargetNodeIds);
                                if (value) {
                                  newIds.add(node.id);
                                } else {
                                  newIds.remove(node.id);
                                }
                                ref.read(courseFiltersProvider.notifier).update((s) => s.copyWith(selectedTargetNodeIds: newIds));
                                setSheetState(() {});
                              },
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  // عمر (Age filter) – simple slider
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('العمر (سنة)', style: context.caption),
                        Slider(
                          min: 5,
                          max: 30,
                          divisions: 25,
                          value: currentFilters.ageFilter?.toDouble() ?? 0,
                          label: currentFilters.ageFilter?.toString() ?? 'غير محدد',
                          onChanged: (val) {
                            final age = val.round();
                            ref.read(courseFiltersProvider.notifier).update((s) => s.copyWith(ageFilter: age, clearAge: false));
                            setSheetState(() {});
                          },
                        ),
                        // Clear age button
                        TextButton(
                          onPressed: () {
                            ref.read(courseFiltersProvider.notifier).update((s) => s.copyWith(clearAge: true));
                            setSheetState(() {});
                          },
                          child: const Text('مسح العمر'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  AppButton(label: 'تطبيق الفلتر', onTap: () => Navigator.pop(context)),
                ],
              ),
            );
          },
        );
      }),
    );
  }

  Widget _buildFilterRow(String label, List<String> options, String current, ValueChanged<String?> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          SizedBox(width: 60, child: Text(label, style: context.caption)),
          Expanded(child: DropdownButton<String>(value: current, isExpanded: true, underline: const SizedBox(), items: options.map((e) => DropdownMenuItem(value: e, child: Text(e, style: context.bodyMedium))).toList(), onChanged: onChanged)),
        ],
      ),
    );
  }

  Widget _buildEmptyState(IconData icon, String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: context.textSecondary.withValues(alpha: 0.3)),
          const SizedBox(height: AppSpacing.lg),
          Text(message, style: context.titleMedium),
          const SizedBox(height: AppSpacing.md),
          AppButton(label: 'إعادة الضبط', variant: AppButtonVariant.outline, isFullWidth: false, onTap: () => ref.read(courseFiltersProvider.notifier).state = CourseFilters()),
        ],
      ),
    );
  }
}
