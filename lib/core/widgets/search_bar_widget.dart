import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// شريط بحث تفاعلي وحديث
class SearchBarWidget extends StatelessWidget {
  final String hintText;
  final Function(String query) onSearch;
  final Function(String query)? onChanged;

  const SearchBarWidget({
    super.key,
    required this.hintText,
    required this.onSearch,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      height: 64,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withValues(alpha: isDark ? 0.05 : 0.1),
            blurRadius: 20,
            offset: const Offset(0, 10),
          )
        ],
        border: Border.all(
          color: AppTheme.primaryColor.withValues(alpha: 0.2),
          width: 1.5,
        ),
      ),
      child: Center(
        child: TextField(
          onSubmitted: onSearch,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w500),
            border: InputBorder.none,
            icon: const Icon(Icons.search_rounded, color: AppTheme.primaryColor, size: 28),
          ),
        ),
      ),
    );
  }
}
