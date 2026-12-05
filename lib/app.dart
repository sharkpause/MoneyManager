import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/di/app_dependencies.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/core/widgets/adaptive_shell.dart';
import 'ui/features/overview/overview_screen.dart';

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
        StatefulShellRoute.indexedStack(
          builder: buildAdaptiveShell,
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

  Widget buildOverviewRoute(BuildContext context, GoRouterState state) {
    return OverviewScreen(
      ledgerRepository: activeDependencies.ledgerRepository,
    );
  }

  Widget buildLedgerRoute(BuildContext context, GoRouterState state) {
    return const PlaceholderSection(title: 'Ledger');
  }

  Widget buildReportsRoute(BuildContext context, GoRouterState state) {
    return const PlaceholderSection(title: 'Reports');
  }

  @override
  void dispose() {
    router.dispose();
    ownedDependencies?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Money Manager',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      routerConfig: router,
    );
  }
}

class PlaceholderSection extends StatelessWidget {
  const PlaceholderSection({
    super.key,
    required this.title,
  });

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(child: Text('$title coming soon')),
    );
  }
}
