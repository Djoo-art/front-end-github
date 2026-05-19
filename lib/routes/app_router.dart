import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'dart:async';
import '../pages/login_page.dart';
import '../pages/dashboard_page.dart';
import '../pages/dataset_management_page.dart';
import '../pages/dataset_library_page.dart' as dataset_lib;
import '../pages/model_library_page.dart' as model_lib;
import '../pages/visualization_page.dart';
import '../pages/data_preprocessing_page.dart';
import '../pages/model_training_page.dart';
import '../pages/explainability_page.dart';
import '../pages/map_page.dart';
import '../pages/export_reports_page.dart';
import '../pages/help_page.dart';
import '../pages/profile_page.dart';
import '../widgets/sidebar.dart';
import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';

/// Decouples GoRouter refresh from ChangeNotifier to prevent
/// _dependents.isEmpty assertion during navigation-triggered rebuilds.
class _RouterRefreshNotifier extends ChangeNotifier {
  late final StreamSubscription<void> _sub;

  _RouterRefreshNotifier(Stream<void> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

class AppRoutes {
  static const String login = '/login';
  static const String dashboard = '/dashboard';
  static const String datasetManagement = '/dataset-management';
  static const String datasetLibrary = '/dataset-library';
  static const String modelLibrary = '/model-library';
  static const String visualization = '/visualization';
  static const String dataPreprocessing = '/data-preprocessing';
  static const String modelTraining = '/model-training';
  static const String explainability = '/explainability';
  static const String map = '/map';
  static const String exportReports = '/export-reports';
  static const String help = '/help';
  static const String profile = '/profile';
}

class AppRouter {
  static GoRouter buildRouter(AuthProvider authProvider) {
    final refreshNotifier = _RouterRefreshNotifier(
      authProvider.authStateStream,
    );
    return GoRouter(
      initialLocation: AppRoutes.login,
      refreshListenable: refreshNotifier,
      redirect: (context, state) {
        final isLoggedIn = authProvider.isAuthenticated;
        final isOnLogin = state.matchedLocation == AppRoutes.login;
        if (!isLoggedIn && !isOnLogin) return AppRoutes.login;
        if (isLoggedIn && isOnLogin) return AppRoutes.dashboard;
        return null;
      },
      routes: [
        GoRoute(
          path: AppRoutes.login,
          builder: (context, state) => const LoginPage(),
        ),
        GoRoute(
          path: AppRoutes.dashboard,
          builder: (context, state) =>
              ScaffoldWithSidebar(child: DashboardPage()),
        ),
        GoRoute(
          path: AppRoutes.datasetManagement,
          builder: (context, state) =>
              ScaffoldWithSidebar(child: DatasetManagementPage()),
        ),
        GoRoute(
          path: AppRoutes.datasetLibrary,
          builder: (context, state) =>
              ScaffoldWithSidebar(child: dataset_lib.DatasetLibraryPage()),
        ),
        GoRoute(
          path: AppRoutes.modelLibrary,
          builder: (context, state) =>
              ScaffoldWithSidebar(child: model_lib.ModelLibraryPage()),
        ),
        GoRoute(
          path: AppRoutes.visualization,
          builder: (context, state) =>
              ScaffoldWithSidebar(child: VisualizationPage()),
        ),
        GoRoute(
          path: AppRoutes.dataPreprocessing,
          builder: (context, state) =>
              ScaffoldWithSidebar(child: DataPreprocessingPage()),
        ),
        GoRoute(
          path: AppRoutes.modelTraining,
          builder: (context, state) =>
              ScaffoldWithSidebar(child: ModelTrainingPage()),
        ),
        GoRoute(
          path: AppRoutes.explainability,
          builder: (context, state) =>
              ScaffoldWithSidebar(child: ExplainabilityPage()),
        ),
        GoRoute(
          path: AppRoutes.map,
          builder: (context, state) => ScaffoldWithSidebar(child: MapPage()),
        ),
        GoRoute(
          path: AppRoutes.exportReports,
          builder: (context, state) =>
              ScaffoldWithSidebar(child: ExportReportsPage()),
        ),
        GoRoute(
          path: AppRoutes.help,
          builder: (context, state) => ScaffoldWithSidebar(child: HelpPage()),
        ),
        GoRoute(
          path: AppRoutes.profile,
          builder: (context, state) =>
              ScaffoldWithSidebar(child: const ProfilePage()),
        ),
      ],
    );
  }
}

class ScaffoldWithSidebar extends StatelessWidget {
  final Widget child;
  const ScaffoldWithSidebar({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        top: false,
        child: Row(
          children: [
            const SizedBox(width: 260, child: Sidebar()),
            Expanded(
              child: Container(color: AppTheme.background, child: child),
            ),
          ],
        ),
      ),
    );
  }
}
