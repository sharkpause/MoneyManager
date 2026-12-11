import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'motion_widgets.dart';

class DraggableTabSection extends StatefulWidget {
  const DraggableTabSection({
    super.key,
    required this.tabs,
    required this.pages,
    required this.selectedIndex,
    required this.onIndexChanged,
    this.tabBarMaxWidth,
    this.tabBarPadding = EdgeInsets.zero,
    this.headerSpacing = 14,
  }) : assert(tabs.length == pages.length);

  final List<String> tabs;
  final List<Widget> pages;
  final int selectedIndex;
  final ValueChanged<int> onIndexChanged;
  final double? tabBarMaxWidth;
  final EdgeInsetsGeometry tabBarPadding;
  final double headerSpacing;

  @override
  State<DraggableTabSection> createState() => DraggableTabSectionState();
}

class DraggableTabSectionState extends State<DraggableTabSection>
    with TickerProviderStateMixin {
  late TabController tabController;
  late AnimationController snapController;
  int lastReportedIndex = 0;
  bool isDraggingTabBar = false;
  double dragGrabOffset = 0;
  double snapStartOffset = 0;

  @override
  void initState() {
    super.initState();
    lastReportedIndex = widget.selectedIndex.clamp(0, widget.tabs.length - 1);
    tabController = createTabController(lastReportedIndex);
    snapController = AnimationController(
      vsync: this,
      duration: AppMotion.shortDuration,
    )..addListener(handleSnapAnimationTick);
  }

  TabController createTabController(int initialIndex) {
    final controller = TabController(
      length: widget.tabs.length,
      initialIndex: initialIndex,
      vsync: this,
      animationDuration: AppMotion.standardDuration,
    );
    controller.addListener(handleTabControllerTick);
    return controller;
  }

  @override
  void didUpdateWidget(covariant DraggableTabSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabs.length != widget.tabs.length) {
      tabController.removeListener(handleTabControllerTick);
      tabController.dispose();
      lastReportedIndex = widget.selectedIndex.clamp(0, widget.tabs.length - 1);
      tabController = createTabController(lastReportedIndex);
      return;
    }

    final clampedTarget = widget.selectedIndex.clamp(0, widget.tabs.length - 1);
    if (clampedTarget != lastReportedIndex && !isDraggingTabBar) {
      lastReportedIndex = clampedTarget;
      tabController.animateTo(clampedTarget);
    }
  }

  @override
  void dispose() {
    snapController.removeListener(handleSnapAnimationTick);
    snapController.dispose();
    tabController.removeListener(handleTabControllerTick);
    tabController.dispose();
    super.dispose();
  }

  void handleSnapAnimationTick() {
    if (isDraggingTabBar) return;
    final curvedProgress = AppMotion.curve.transform(snapController.value);
    final nextOffset = snapStartOffset * (1.0 - curvedProgress);
    tabController.offset = nextOffset.abs() < 0.001 ? 0.0 : nextOffset;
  }

  void handleTabControllerTick() {
    if (!isDraggingTabBar && tabController.index != lastReportedIndex) {
      lastReportedIndex = tabController.index;
      widget.onIndexChanged(lastReportedIndex);
    }
  }

  double currentFractionalIndex() {
    final maxIndex = (widget.tabs.length - 1).toDouble();
    return (tabController.index + tabController.offset).clamp(0.0, maxIndex);
  }

  void scrubTabToPointer(double pointerHorizontal, double availableWidth) {
    if (availableWidth <= 0 || widget.tabs.isEmpty) {
      return;
    }
    final segmentWidth = availableWidth / widget.tabs.length;
    final fractionalIndex = ((pointerHorizontal - dragGrabOffset) / segmentWidth)
        .clamp(0.0, (widget.tabs.length - 1).toDouble());
    final nearestIndex = fractionalIndex.round().clamp(0, widget.tabs.length - 1);
    final nextOffset = (fractionalIndex - nearestIndex).clamp(-0.5, 0.5);

    if (nearestIndex != tabController.index) {
      tabController.offset = 0;
      tabController.index = nearestIndex;
    }
    tabController.offset = nextOffset;
  }

  void handleTabBarDragStart(DragStartDetails details, double availableWidth) {
    if (availableWidth <= 0 || widget.tabs.isEmpty) {
      return;
    }
    snapController.stop();
    final segmentWidth = availableWidth / widget.tabs.length;
    final currentLeft = currentFractionalIndex() * segmentWidth;
    final pointerHorizontal = details.localPosition.dx;
    final grabbedActivePill = pointerHorizontal >= currentLeft &&
        pointerHorizontal <= currentLeft + segmentWidth;

    dragGrabOffset = grabbedActivePill
        ? pointerHorizontal - currentLeft
        : segmentWidth / 2;
    setState(() => isDraggingTabBar = true);
    if (!grabbedActivePill) {
      scrubTabToPointer(pointerHorizontal, availableWidth);
    }
  }

  void handleTabBarDragUpdate(DragUpdateDetails details, double availableWidth) {
    scrubTabToPointer(details.localPosition.dx, availableWidth);
  }

  void handleTabBarDragEnd(DragEndDetails details) {
    final currentPosition = currentFractionalIndex();
    final horizontalVelocity = details.velocity.pixelsPerSecond.dx;
    final targetIndex = horizontalVelocity.abs() > 350
        ? (horizontalVelocity > 0
                ? currentPosition.ceil()
                : currentPosition.floor())
            .clamp(0, widget.tabs.length - 1)
        : currentPosition.round().clamp(0, widget.tabs.length - 1);

    settleTabAfterDrag(targetIndex);
  }

  void handleTabBarDragCancel() {
    settleTabAfterDrag(
      currentFractionalIndex().round().clamp(0, widget.tabs.length - 1),
    );
  }

  void settleTabAfterDrag(int targetIndex) {
    setState(() => isDraggingTabBar = false);
    if (targetIndex != lastReportedIndex) {
      lastReportedIndex = targetIndex;
      widget.onIndexChanged(targetIndex);
    }
    if (targetIndex != tabController.index) {
      tabController.animateTo(targetIndex);
    } else if (tabController.offset.abs() > 0.001) {
      snapStartOffset = tabController.offset;
      snapController.forward(from: 0);
    } else if (tabController.offset != 0) {
      tabController.offset = 0;
    }
  }

  Widget buildTabBarTrack(BuildContext context, BoxConstraints constraints) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final availableWidth = constraints.maxWidth;

    return MouseRegion(
      cursor: isDraggingTabBar ? SystemMouseCursors.grabbing : SystemMouseCursors.grab,
      child: GestureDetector(
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: (details) =>
            handleTabBarDragStart(details, availableWidth),
        onHorizontalDragUpdate: (details) =>
            handleTabBarDragUpdate(details, availableWidth),
        onHorizontalDragEnd: handleTabBarDragEnd,
        onHorizontalDragCancel: handleTabBarDragCancel,
        child: SizedBox(
          height: 36,
          child: TabBar(
            controller: tabController,
            dividerHeight: 0,
            indicatorSize: TabBarIndicatorSize.tab,
            splashBorderRadius: BorderRadius.circular(10),
            labelPadding: const EdgeInsets.symmetric(horizontal: 6),
            labelColor: colorScheme.onPrimaryContainer,
            unselectedLabelColor: colorScheme.onSurfaceVariant,
            labelStyle: theme.textTheme.labelLarge,
            indicator: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(10),
              boxShadow: AppElevation.shadowFor(
                theme.brightness,
                elevation: isDraggingTabBar
                    ? AppElevation.prominent
                    : AppElevation.subtle,
              ),
            ),
            tabs: [
              for (final label in widget.tabs)
                Tab(
                  height: 36,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildTabBarContainer(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final trackColor = theme.brightness == Brightness.dark
        ? colorScheme.surfaceContainerHigh
        : colorScheme.surfaceContainerHighest.withValues(alpha: 0.65);
    final pillContainer = Container(
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.all(4),
      child: LayoutBuilder(builder: buildTabBarTrack),
    );

    if (widget.tabBarMaxWidth == null) {
      return pillContainer;
    }
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: widget.tabBarMaxWidth!),
        child: pillContainer,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: widget.tabBarPadding,
          child: buildTabBarContainer(context),
        ),
        SizedBox(height: widget.headerSpacing),
        Expanded(
          child: TabBarView(
            controller: tabController,
            physics: const NeverScrollableScrollPhysics(),
            children: widget.pages,
          ),
        ),
      ],
    );
  }
}
