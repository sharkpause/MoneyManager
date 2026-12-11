import 'package:flutter/material.dart';

import '../../../core/constants/layout_breakpoints.dart';
import '../theme/app_theme.dart';

abstract final class AppMotion {
  static const Duration standardDuration = Duration(milliseconds: 240);
  static const Duration shortDuration = Duration(milliseconds: 180);
  static const Curve curve = Curves.easeOutCubic;
}

class SmoothSectionSwitcher extends StatelessWidget {
  const SmoothSectionSwitcher({
    super.key,
    required this.child,
    this.duration = AppMotion.standardDuration,
  });

  final Widget child;
  final Duration duration;

  static Widget buildTransition(Widget child, Animation<double> animation) {
    final curvedAnimation = CurvedAnimation(
      parent: animation,
      curve: AppMotion.curve,
    );
    final slideOffset = Tween<Offset>(
      begin: const Offset(0, 0.02),
      end: Offset.zero,
    ).animate(curvedAnimation);
    return FadeTransition(
      opacity: curvedAnimation,
      child: SlideTransition(position: slideOffset, child: child),
    );
  }

  static Widget buildTopAlignedLayout(
    Widget? currentChild,
    List<Widget> previousChildren,
  ) {
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        ...previousChildren,
        ?currentChild,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: AppMotion.curve,
      switchOutCurve: AppMotion.curve,
      layoutBuilder: buildTopAlignedLayout,
      transitionBuilder: buildTransition,
      child: child,
    );
  }
}

class SmoothExpandable extends StatelessWidget {
  const SmoothExpandable({
    super.key,
    required this.visible,
    required this.child,
  });

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: AppMotion.standardDuration,
      curve: AppMotion.curve,
      alignment: Alignment.topCenter,
      child: AnimatedOpacity(
        duration: AppMotion.shortDuration,
        curve: AppMotion.curve,
        opacity: visible ? 1.0 : 0.0,
        child: visible ? child : const SizedBox.shrink(),
      ),
    );
  }
}

class SmoothSurfaceCard extends StatelessWidget {
  const SmoothSurfaceCard({
    super.key,
    required this.child,
    this.highlighted = false,
    this.elevation = AppElevation.subtle,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius,
    this.onTap,
    this.onLongPress,
  });

  final Widget child;
  final bool highlighted;
  final double elevation;
  final EdgeInsetsGeometry padding;
  final BorderRadius? borderRadius;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final baseColor = theme.brightness == Brightness.dark
        ? colorScheme.surfaceContainer
        : colorScheme.surfaceContainerLowest;
    final activeElevation = highlighted ? AppElevation.prominent : elevation;
    final resolvedRadius = borderRadius ?? BorderRadius.circular(16);
    final paddedChild = Padding(padding: padding, child: child);
    final isInteractive = onTap != null || onLongPress != null;

    return AnimatedContainer(
      duration: AppMotion.shortDuration,
      curve: AppMotion.curve,
      decoration: BoxDecoration(
        color: highlighted
            ? Color.alphaBlend(
                colorScheme.primaryContainer.withValues(alpha: 0.35),
                baseColor,
              )
            : baseColor,
        borderRadius: resolvedRadius,
        border: highlighted
            ? Border.all(
                color: colorScheme.primary.withValues(alpha: 0.5),
                width: 1.25,
              )
            : null,
        boxShadow: AppElevation.shadowFor(
          theme.brightness,
          elevation: activeElevation,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: resolvedRadius,
        clipBehavior: Clip.antiAlias,
        child: isInteractive
            ? InkWell(
                borderRadius: resolvedRadius,
                onTap: onTap,
                onLongPress: onLongPress,
                child: paddedChild,
              )
            : paddedChild,
      ),
    );
  }
}

class AnimatedBranchContainer extends StatelessWidget {
  const AnimatedBranchContainer({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  Offset slideOffsetForBranch(int branchIndex, bool isExpanded) {
    if (branchIndex == currentIndex) {
      return Offset.zero;
    }
    if (branchIndex < currentIndex) {
      return isExpanded ? const Offset(0, -0.03) : const Offset(-0.04, 0);
    }
    return isExpanded ? const Offset(0, 0.03) : const Offset(0.04, 0);
  }

  Widget buildBranchLayer(int branchIndex, bool isExpanded) {
    final isActive = branchIndex == currentIndex;
    return IgnorePointer(
      ignoring: !isActive,
      child: ExcludeSemantics(
        excluding: !isActive,
        child: AnimatedOpacity(
          opacity: isActive ? 1.0 : 0.0,
          duration: AppMotion.standardDuration,
          curve: AppMotion.curve,
          child: AnimatedSlide(
            offset: slideOffsetForBranch(branchIndex, isExpanded),
            duration: AppMotion.standardDuration,
            curve: AppMotion.curve,
            child: RepaintBoundary(
              child: TickerMode(
                enabled: isActive,
                child: children[branchIndex],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isExpanded =
        MediaQuery.sizeOf(context).width >= LayoutBreakpoints.expandedWidth;
    return ClipRect(
      child: Stack(
        children: [
          for (var branchIndex = 0; branchIndex < children.length; branchIndex++)
            buildBranchLayer(branchIndex, isExpanded),
        ],
      ),
    );
  }
}
