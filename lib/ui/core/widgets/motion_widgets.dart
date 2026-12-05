import 'package:flutter/material.dart';

import '../../../core/constants/layout_breakpoints.dart';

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
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final bool highlighted;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: AppMotion.shortDuration,
      curve: AppMotion.curve,
      padding: padding,
      decoration: BoxDecoration(
        color: highlighted
            ? colorScheme.primaryContainer.withValues(alpha: 0.35)
            : colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlighted ? colorScheme.primary : colorScheme.outlineVariant,
          width: highlighted ? 1.5 : 1.0,
        ),
      ),
      child: child,
    );
  }
}

class AnimatedBranchContainer extends StatefulWidget {
  const AnimatedBranchContainer({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<AnimatedBranchContainer> createState() =>
      AnimatedBranchContainerState();
}

class AnimatedBranchContainerState extends State<AnimatedBranchContainer> {
  final Set<int> exitingIndices = <int>{};

  @override
  void didUpdateWidget(covariant AnimatedBranchContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentIndex != oldWidget.currentIndex) {
      exitingIndices.remove(widget.currentIndex);
      exitingIndices.add(oldWidget.currentIndex);
    }
  }

  void handleBranchTransitionEnd(int branchIndex) {
    if (mounted &&
        branchIndex != widget.currentIndex &&
        exitingIndices.contains(branchIndex)) {
      setState(() {
        exitingIndices.remove(branchIndex);
      });
    }
  }

  Offset slideOffsetForBranch(int branchIndex, bool isExpanded) {
    if (branchIndex == widget.currentIndex) {
      return Offset.zero;
    }
    if (branchIndex < widget.currentIndex) {
      return isExpanded ? const Offset(0, -0.03) : const Offset(-0.04, 0);
    }
    return isExpanded ? const Offset(0, 0.03) : const Offset(0.04, 0);
  }

  Widget buildBranchLayer(int branchIndex, bool isExpanded) {
    final isActive = branchIndex == widget.currentIndex;
    final isVisible = isActive || exitingIndices.contains(branchIndex);

    return Offstage(
      offstage: !isVisible,
      child: IgnorePointer(
        ignoring: !isActive,
        child: ExcludeSemantics(
          excluding: !isActive,
          child: AnimatedOpacity(
            opacity: isActive ? 1.0 : 0.0,
            duration: AppMotion.standardDuration,
            curve: AppMotion.curve,
            onEnd: () => handleBranchTransitionEnd(branchIndex),
            child: AnimatedSlide(
              offset: slideOffsetForBranch(branchIndex, isExpanded),
              duration: AppMotion.standardDuration,
              curve: AppMotion.curve,
              child: TickerMode(
                enabled: isVisible,
                child: widget.children[branchIndex],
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
          for (var branchIndex = 0;
              branchIndex < widget.children.length;
              branchIndex++)
            buildBranchLayer(branchIndex, isExpanded),
        ],
      ),
    );
  }
}
