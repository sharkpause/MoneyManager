import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/di/app_dependencies.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/core/widgets/adaptive_shell.dart';
import 'ui/core/widgets/keyboard_dismiss.dart';
import 'ui/core/widgets/motion_widgets.dart';
import 'ui/features/ledger/ledger_screen.dart';
import 'ui/features/overview/overview_screen.dart';
import 'ui/features/reports/reports_screen.dart';
import 'ui/features/sync/sync_screen.dart';

class MoneyManagerApp extends StatefulWidget {
  const MoneyManagerApp({
    super.key,
    this.dependencies,
  });

  final AppDependencies? dependencies;

  @override
  State<MoneyManagerApp> createState() => MoneyManagerAppState();
}

class MoneyManagerAppState extends State<MoneyManagerApp> {
  AppDependencies? ownedDependencies;
  late final GoRouter router;

  AppDependencies get activeDependencies =>
      widget.dependencies ?? ownedDependencies!;

  @override
  void initState() {
    super.initState();
    if (widget.dependencies == null) {
      ownedDependencies = AppDependencies.production();
    }
    router = GoRouter(
      initialLocation: '/overview',
      routes: [
        StatefulShellRoute(
          builder: buildAdaptiveShell,
          navigatorContainerBuilder: buildAnimatedBranchContainer,
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/overview',
                  builder: buildOverviewRoute,
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/ledger',
                  builder: buildLedgerRoute,
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/reports',
                  builder: buildReportsRoute,
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/sync',
                  builder: buildSyncRoute,
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget buildAdaptiveShell(
    BuildContext context,
    GoRouterState state,
    StatefulNavigationShell navigationShell,
  ) {
    return AdaptiveShell(navigationShell: navigationShell);
  }

  Widget buildAnimatedBranchContainer(
    BuildContext context,
    StatefulNavigationShell navigationShell,
    List<Widget> children,
  ) {
    return AnimatedBranchContainer(
      currentIndex: navigationShell.currentIndex,
      children: children,
    );
  }

  Widget buildOverviewRoute(BuildContext context, GoRouterState state) {
    return OverviewScreen(
      ledgerRepository: activeDependencies.ledgerRepository,
    );
  }

  Widget buildLedgerRoute(BuildContext context, GoRouterState state) {
    return LedgerScreen(
      ledgerRepository: activeDependencies.ledgerRepository,
    );
  }

  Widget buildReportsRoute(BuildContext context, GoRouterState state) {
    return ReportsScreen(
      ledgerRepository: activeDependencies.ledgerRepository,
    );
  }

  Widget buildSyncRoute(BuildContext context, GoRouterState state) {
    return SyncScreen(
      databaseFileService: activeDependencies.databaseFileService,
      databaseMerger: activeDependencies.databaseMerger,
      googleDriveSyncService: activeDependencies.googleDriveSyncService,
      oauthConfigResolver: activeDependencies.oauthConfigResolver,
    );
  }

  @override
  void dispose() {
    router.dispose();
    ownedDependencies?.dispose();
    super.dispose();
  }

  Widget buildAppWrapper(BuildContext context, Widget? child) {
    return KeyboardDismissScope(
      child: child ?? const SizedBox.shrink(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Money Manager',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      builder: buildAppWrapper,
      routerConfig: router,
    );
  }
}
