import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'motion_widgets.dart';

class DraggableTabScrollBehavior extends MaterialScrollBehavior {
  const DraggableTabScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
      };
}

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

class DraggableTabSectionState extends State<DraggableTabSection> {
  late PageController pageController;
  int lastReportedIndex = 0;
  int? programmaticTargetIndex;
  bool isDraggingTabBar = false;
  double dragGrabOffset = 0;

  @override
  void initState() {
    super.initState();
    lastReportedIndex = widget.selectedIndex.clamp(0, widget.tabs.length - 1);
    pageController = PageController(initialPage: lastReportedIndex);
  }

  @override
  void didUpdateWidget(covariant DraggableTabSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabs.length != widget.tabs.length) {
      pageController.dispose();
      lastReportedIndex = widget.selectedIndex.clamp(0, widget.tabs.length - 1);
      programmaticTargetIndex = null;
      pageController = PageController(initialPage: lastReportedIndex);
      return;
    }

    final clampedTarget = widget.selectedIndex.clamp(0, widget.tabs.length - 1);
    if (clampedTarget != lastReportedIndex && !isDraggingTabBar) {
      animateToTab(clampedTarget, notifyParent: false);
    }
  }

  @override
  void dispose() {
    pageController.dispose();
    super.dispose();
  }

  double currentPagePosition() {
    final maxPageIndex = (widget.tabs.length - 1).toDouble();
    if (!pageController.hasClients ||
        !pageController.position.hasContentDimensions) {
      return lastReportedIndex.toDouble().clamp(0.0, maxPageIndex);
    }
    return (pageController.page ?? lastReportedIndex.toDouble())
        .clamp(0.0, maxPageIndex);
  }

  void handleTabTapped(int tabIndex) {
    animateToTab(tabIndex);
  }

  void handlePageChanged(int pageIndex) {
    if (!isDraggingTabBar &&
        programmaticTargetIndex == null &&
        pageIndex != lastReportedIndex) {
      lastReportedIndex = pageIndex;
      widget.onIndexChanged(pageIndex);
    }
  }

  void animateToTab(int targetIndex, {bool notifyParent = true}) {
    final clampedTarget = targetIndex.clamp(0, widget.tabs.length - 1);
    programmaticTargetIndex = clampedTarget;
    if (notifyParent && clampedTarget != lastReportedIndex) {
      lastReportedIndex = clampedTarget;
      widget.onIndexChanged(clampedTarget);
    } else if (!notifyParent) {
      lastReportedIndex = clampedTarget;
    }

    if (!pageController.hasClients) {
      programmaticTargetIndex = null;
      return;
    }

    pageController
        .animateToPage(
          clampedTarget,
          duration: AppMotion.standardDuration,
          curve: AppMotion.curve,
        )
        .whenComplete(() {
          if (mounted && programmaticTargetIndex == clampedTarget) {
            programmaticTargetIndex = null;
          }
        });
  }

  void jumpToPointerPosition(double pointerHorizontal, double availableWidth) {
    if (availableWidth <= 0 ||
        widget.tabs.isEmpty ||
        !pageController.hasClients ||
        !pageController.position.hasContentDimensions) {
      return;
    }

    final segmentWidth = availableWidth / widget.tabs.length;
    final fractionalPage = ((pointerHorizontal - dragGrabOffset) / segmentWidth)
        .clamp(0.0, (widget.tabs.length - 1).toDouble());
    pageController.jumpTo(
      fractionalPage * pageController.position.viewportDimension,
    );
  }

  void handleTabBarDragStart(
    DragStartDetails details,
    double availableWidth,
  ) {
    if (availableWidth <= 0 || widget.tabs.isEmpty) {
      return;
    }

    final segmentWidth = availableWidth / widget.tabs.length;
    final currentLeft = currentPagePosition() * segmentWidth;
    final pointerHorizontal = details.localPosition.dx;
    final grabbedActivePill = pointerHorizontal >= currentLeft &&
        pointerHorizontal <= currentLeft + segmentWidth;

    programmaticTargetIndex = null;
    if (grabbedActivePill) {
      dragGrabOffset = pointerHorizontal - currentLeft;
    } else {
      dragGrabOffset = segmentWidth / 2;
      jumpToPointerPosition(pointerHorizontal, availableWidth);
    }

    setState(() {
      isDraggingTabBar = true;
    });
  }

  void handleTabBarDragUpdate(
    DragUpdateDetails details,
    double availableWidth,
  ) {
    jumpToPointerPosition(details.localPosition.dx, availableWidth);
  }

  void handleTabBarDragEnd(DragEndDetails details) {
    final currentPage = currentPagePosition();
    final horizontalVelocity = details.velocity.pixelsPerSecond.dx;
    final int targetIndex;
    if (horizontalVelocity.abs() > 350) {
      targetIndex = (horizontalVelocity > 0
              ? currentPage.ceil()
              : currentPage.floor())
          .clamp(0, widget.tabs.length - 1);
    } else {
      targetIndex = currentPage.round().clamp(0, widget.tabs.length - 1);
    }

    setState(() {
      isDraggingTabBar = false;
    });
    animateToTab(targetIndex);
  }

  void handleTabBarDragCancel() {
    setState(() {
      isDraggingTabBar = false;
    });
    animateToTab(
      currentPagePosition().round().clamp(0, widget.tabs.length - 1),
    );
  }

  Widget buildTabBarTrack(
    BuildContext context,
    BoxConstraints constraints,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final availableWidth = constraints.maxWidth;
    final segmentWidth = availableWidth / widget.tabs.length;

    return MouseRegion(
      cursor: isDraggingTabBar
          ? SystemMouseCursors.grabbing
          : SystemMouseCursors.grab,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: (details) =>
            handleTabBarDragStart(details, availableWidth),
        onHorizontalDragUpdate: (details) =>
            handleTabBarDragUpdate(details, availableWidth),
        onHorizontalDragEnd: handleTabBarDragEnd,
        onHorizontalDragCancel: handleTabBarDragCancel,
        child: ListenableBuilder(
          listenable: pageController,
          builder: (listenableContext, child) {
            final pagePosition = currentPagePosition();
            return SizedBox(
              height: 36,
              child: Stack(
                children: [
                  Positioned(
                    key: const ValueKey('draggable-tab-indicator'),
                    left: pagePosition * segmentWidth,
                    top: 0,
                    bottom: 0,
                    width: segmentWidth,
                    child: AnimatedContainer(
                      duration: AppMotion.shortDuration,
                      curve: AppMotion.curve,
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: colorScheme.primary.withValues(
                            alpha: isDraggingTabBar ? 0.55 : 0.25,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var tabIndex = 0;
                          tabIndex < widget.tabs.length;
                          tabIndex++)
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => handleTabTapped(tabIndex),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                child: Text(
                                  widget.tabs[tabIndex],
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelLarge?.copyWith(
                                    color: Color.lerp(
                                      colorScheme.onSurfaceVariant,
                                      colorScheme.onPrimaryContainer,
                                      1.0 -
                                          (pagePosition - tabIndex)
                                              .abs()
                                              .clamp(0.0, 1.0),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget buildTabBarContainer(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final pillContainer = Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      padding: const EdgeInsets.all(4),
      child: LayoutBuilder(builder: buildTabBarTrack),
    );

    if (widget.tabBarMaxWidth == null) {
      return pillContainer;
    }
    return Align(
      alignment: Alignment.centerLeft,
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
          child: ScrollConfiguration(
            behavior: const DraggableTabScrollBehavior(),
            child: PageView(
              controller: pageController,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              onPageChanged: handlePageChanged,
              children: widget.pages,
            ),
          ),
        ),
      ],
    );
  }
}
