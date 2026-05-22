import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_design_system.dart';

/// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
/// AppDesignComponents — Reusable Product-Ready Widgets 🧱
/// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

/// 1. The standard card for the entire platform with interaction effects
class AppSurfaceCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? color;
  final Border? border;

  const AppSurfaceCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.color,
    this.border,
  });

  @override
  State<AppSurfaceCard> createState() => _AppSurfaceCardState();
}

class _AppSurfaceCardState extends State<AppSurfaceCard> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onTap != null ? (_) => setState(() => _scale = 0.97) : null,
      onTapUp: widget.onTap != null ? (_) {
        setState(() => _scale = 1.0);
        widget.onTap?.call();
      } : null,
      onTapCancel: widget.onTap != null ? () => setState(() => _scale = 1.0) : null,
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: Container(
          margin: widget.margin,
          decoration: BoxDecoration(
            color: widget.color ?? context.surfaceColor,
            borderRadius: AppRadius.borderRadiusMd,
            border: widget.border ?? Border.all(color: context.borderColor),
            boxShadow: AppShadows.subtle,
          ),
          child: Padding(
            padding: widget.padding ?? const EdgeInsets.all(AppSpacing.md),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// 2. Minimalist Button System
class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final AppButtonVariant variant;
  final bool isFullWidth;
  final IconData? icon;
  final bool isLoading;

  const AppButton({
    super.key,
    required this.label,
    required this.onTap,
    this.variant = AppButtonVariant.primary,
    this.isFullWidth = true,
    this.icon,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final bool isPrimary = variant == AppButtonVariant.primary;
    final color = isPrimary ? AppColors.primary : Colors.transparent;
    final textColor = isPrimary ? Colors.white : (variant == AppButtonVariant.outline ? AppColors.primary : context.textPrimary);
    final border = variant == AppButtonVariant.outline ? BorderSide(color: AppColors.primary, width: 1.5) : BorderSide.none;

    return SizedBox(
      width: isFullWidth ? double.infinity : null,
      height: 52,
      child: ElevatedButton(
        onPressed: isLoading ? null : onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: textColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.borderRadiusMd,
            side: border,
          ),
          splashFactory: NoSplash.splashFactory,
        ),
        child: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Flexible(
                    child: Text(label, style: context.titleMedium.copyWith(color: textColor, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
      ),
    );
  }
}

enum AppButtonVariant { primary, outline, ghost }

/// 3. Standard Section Header
class AppSectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onActionTap;

  const AppSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onActionTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: Text(title, style: context.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis)),
        if (actionLabel != null)
          TextButton(
            onPressed: onActionTap,
            child: Text(
              actionLabel!,
              style: context.labelSmall.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold),
            ),
          ),
      ],
    );
  }
}

/// 4. Quiet List Tile
class AppListTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final Widget? trailing;
  final VoidCallback onTap;
  final bool isDestructive;

  const AppListTile({
    super.key,
    required this.title,
    this.icon,
    required this.onTap,
    this.subtitle,
    this.iconColor,
    this.trailing,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: Row(
          children: [
            if (icon != null) ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: (iconColor ?? AppColors.primary).withValues(alpha: 0.1),
                  borderRadius: AppRadius.borderRadiusSm,
                ),
                child: Icon(icon, color: iconColor ?? AppColors.primary, size: 20),
              ),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isDestructive ? AppColors.danger : context.textPrimary,
                    ),
                  ),
                  if (subtitle != null)
                    Text(subtitle!, style: context.caption),
                ],
              ),
            ),
            trailing ?? Icon(Icons.arrow_forward_ios_rounded, size: 14, color: context.textSecondary.withValues(alpha: 0.3)),
          ],
        ),
      ),
    );
  }
}

/// 5. Pro Helpers for Animations
class AppAnimations {
  /// Sequential entry animation for a list of widgets
  static List<Widget> staggeredList(List<Widget> children) {
    return List.generate(children.length, (i) {
      return children[i]
          .animate()
          .fadeIn(duration: 400.ms, delay: (i * 80).ms)
          .slideY(begin: 0.1, curve: Curves.easeOutCubic);
    });
  }

  /// Pro Skeleton Loading
  /// Pro Skeleton Loading
  static Widget skeletonCard({
    double height = 120,
    double width = double.infinity,
    EdgeInsetsGeometry? margin,
    BoxShape shape = BoxShape.rectangle,
    BorderRadius? borderRadius,
  }) {
    return Container(
      height: height,
      width: width,
      margin: margin ?? const EdgeInsets.only(bottom: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.05),
        shape: shape,
        borderRadius: shape == BoxShape.circle ? null : (borderRadius ?? AppRadius.borderRadiusMd),
      ),
    ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1200.ms, color: AppColors.primary.withValues(alpha: 0.1));
  }
}
