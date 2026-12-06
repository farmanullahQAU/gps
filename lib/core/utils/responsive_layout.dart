import 'package:flutter/material.dart';

/// Official Material 3 / Flutter Window Size Classes for Adaptive & Responsive UI.
/// - [compact]: width < 600dp (Phones in portrait)
/// - [medium]: 600dp <= width < 840dp (Small tablets, foldables, phones in landscape)
/// - [expanded]: width >= 840dp (Tablets in landscape, desktop/large screens)
enum WindowSizeClass { compact, medium, expanded }

/// Industry-standard Flutter adaptive layout helpers based on `MediaQuery.sizeOf(context)`.
class Responsive {
  static const double kMediumBreakpoint = 600;
  static const double kExpandedBreakpoint = 840;
  static const double kMaxContentWidth = 1120;

  static WindowSizeClass sizeClassOf(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= kExpandedBreakpoint) return WindowSizeClass.expanded;
    if (width >= kMediumBreakpoint) return WindowSizeClass.medium;
    return WindowSizeClass.compact;
  }

  static bool isCompact(BuildContext context) =>
      sizeClassOf(context) == WindowSizeClass.compact;

  static bool isMedium(BuildContext context) =>
      sizeClassOf(context) == WindowSizeClass.medium;

  static bool isExpanded(BuildContext context) =>
      sizeClassOf(context) == WindowSizeClass.expanded;

  /// True on tablets and large screens (>= 600dp).
  static bool isTabletOrLarger(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= kMediumBreakpoint;

  /// Adaptive horizontal page gutter following Material 3 spacing margins.
  static double pagePadding(BuildContext context) {
    switch (sizeClassOf(context)) {
      case WindowSizeClass.compact:
        return 16;
      case WindowSizeClass.medium:
        return 24;
      case WindowSizeClass.expanded:
        return 32;
    }
  }

  /// Adaptive grid column count for directory/card grids.
  static int gridColumns(
    BuildContext context, {
    int compact = 2,
    int medium = 3,
    int expanded = 3,
  }) {
    switch (sizeClassOf(context)) {
      case WindowSizeClass.compact:
        return compact;
      case WindowSizeClass.medium:
        return medium;
      case WindowSizeClass.expanded:
        return expanded;
    }
  }
}

/// Centers content on wide tablet/desktop screens with a clean max-width constraint
/// so lines and panels never stretch uncomfortably across wide displays.
class AdaptiveContentContainer extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  const AdaptiveContentContainer({
    super.key,
    required this.child,
    this.maxWidth = Responsive.kMaxContentWidth,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    );
    if (padding != null) {
      content = Padding(padding: padding!, child: content);
    }
    return Align(
      alignment: Alignment.topCenter,
      child: content,
    );
  }
}
