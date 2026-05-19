import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../providers/language_provider.dart';
import '../providers/auth_provider.dart';
import '../routes/app_router.dart';

class Sidebar extends StatelessWidget {
  const Sidebar({super.key});

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageProvider>(context);

    return Container(
      width: 260,
      color: AppTheme.sidebar,
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppTheme.border.withOpacity(0.2)),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.waves, color: AppTheme.secondaryCyan, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'OceanXplain',
                        style: TextStyle(
                          color: AppTheme.sidebarForeground,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        lang.marinePlatform,
                        style: TextStyle(
                          color: AppTheme.sidebarForeground.withOpacity(0.7),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => lang.toggleLanguage(),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryBlue,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      lang.currentLanguageCode == 'en' ? 'EN' : 'FR',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Navigation
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 16),
              children: [
                _buildNavItem(
                  context,
                  lang,
                  icon: Icons.dashboard,
                  label: lang.navDashboard,
                  route: AppRoutes.dashboard,
                ),
                _buildNavItem(
                  context,
                  lang,
                  icon: Icons.cloud_upload,
                  label: lang.navDatasetManagement,
                  route: AppRoutes.datasetManagement,
                ),
                _buildNavItem(
                  context,
                  lang,
                  icon: Icons.library_books,
                  label: lang.navDatasetLibrary,
                  route: AppRoutes.datasetLibrary,
                ),
                _buildNavItem(
                  context,
                  lang,
                  icon: Icons.model_training,
                  label: lang.navModelLibrary,
                  route: AppRoutes.modelLibrary,
                ),
                _buildNavItem(
                  context,
                  lang,
                  icon: Icons.bar_chart,
                  label: lang.navVisualization,
                  route: AppRoutes.visualization,
                ),
                _buildNavItem(
                  context,
                  lang,
                  icon: Icons.data_usage,
                  label: lang.navDataPreprocessing,
                  route: AppRoutes.dataPreprocessing,
                ),
                _buildNavItem(
                  context,
                  lang,
                  icon: Icons.smart_toy,
                  label: lang.navModelTraining,
                  route: AppRoutes.modelTraining,
                ),
                _buildNavItem(
                  context,
                  lang,
                  icon: Icons.psychology,
                  label: lang.navExplainability,
                  route: AppRoutes.explainability,
                ),
                _buildNavItem(
                  context,
                  lang,
                  icon: Icons.map,
                  label: lang.navMap,
                  route: AppRoutes.map,
                ),
                _buildNavItem(
                  context,
                  lang,
                  icon: Icons.description,
                  label: lang.navExportReports,
                  route: AppRoutes.exportReports,
                ),
                _buildNavItem(
                  context,
                  lang,
                  icon: Icons.help,
                  label: lang.navHelp,
                  route: AppRoutes.help,
                ),
              ],
            ),
          ),

          // User profile section
          Consumer<AuthProvider>(
            builder: (context, authProvider, child) {
              final chercheur = authProvider.currentChercheur;

              // Loading skeleton
              if (chercheur == null) {
                return Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: AppTheme.border.withOpacity(0.2)),
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: AppTheme.secondaryCyan.withOpacity(
                          0.3,
                        ),
                        child: const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              height: 12,
                              width: 100,
                              decoration: BoxDecoration(
                                color: AppTheme.sidebarForeground.withOpacity(
                                  0.2,
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              height: 10,
                              width: 70,
                              decoration: BoxDecoration(
                                color: AppTheme.sidebarForeground.withOpacity(
                                  0.1,
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }

              final isOnProfile =
                  GoRouterState.of(context).matchedLocation ==
                  AppRoutes.profile;

              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: AppTheme.border.withOpacity(0.2)),
                  ),
                ),
                child: Column(
                  children: [
                    // Tappable user row -> navigates to profile
                    GestureDetector(
                      onTap: () => context.go(AppRoutes.profile),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          color: isOnProfile
                              ? AppTheme.secondaryCyan.withOpacity(0.15)
                              : Colors.transparent,
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: AppTheme.secondaryCyan,
                              child: Text(
                                chercheur.name.isNotEmpty
                                    ? chercheur.name[0].toUpperCase()
                                    : '?',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    chercheur.name,
                                    style: TextStyle(
                                      color: isOnProfile
                                          ? AppTheme.secondaryCyan
                                          : AppTheme.sidebarForeground,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    chercheur.institution.isNotEmpty
                                        ? chercheur.institution
                                        : chercheur.email,
                                    style: TextStyle(
                                      color: AppTheme.sidebarForeground
                                          .withOpacity(0.7),
                                      fontSize: 12,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right,
                              size: 16,
                              color: isOnProfile
                                  ? AppTheme.secondaryCyan
                                  : AppTheme.sidebarForeground.withOpacity(0.4),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Logout button
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await authProvider.signOut();
                          if (context.mounted) {
                            context.go(AppRoutes.login);
                          }
                        },
                        icon: const Icon(Icons.logout, size: 16),
                        label: Text(lang.logout),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.sidebarForeground,
                          side: BorderSide(
                            color: AppTheme.sidebarForeground.withOpacity(0.3),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context,
    LanguageProvider lang, {
    required IconData icon,
    required String label,
    required String route,
  }) {
    final isSelected = GoRouterState.of(context).matchedLocation == route;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: isSelected
            ? AppTheme.secondaryCyan.withOpacity(0.2)
            : Colors.transparent,
      ),
      child: ListTile(
        leading: Icon(
          icon,
          color: isSelected
              ? AppTheme.secondaryCyan
              : AppTheme.sidebarForeground.withOpacity(0.7),
          size: 20,
        ),
        title: Text(
          label,
          style: TextStyle(
            color: isSelected
                ? AppTheme.secondaryCyan
                : AppTheme.sidebarForeground.withOpacity(0.7),
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        dense: true,
        visualDensity: const VisualDensity(vertical: -1),
        onTap: () => context.go(route),
      ),
    );
  }
}
