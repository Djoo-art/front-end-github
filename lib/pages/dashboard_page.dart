import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/dataset_provider_uml.dart';
import '../providers/model_provider_uml.dart';
import '../providers/language_provider.dart';
import '../widgets/stat_card.dart';
import '../widgets/public_item_card.dart';
import '../theme/app_theme.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final datasetProvider = Provider.of<DatasetProviderUML>(
      context,
      listen: false,
    );
    final modelProvider = Provider.of<ModelProviderUML>(context, listen: false);
    await Future.wait([
      datasetProvider.reloadDatasets(),
      modelProvider.reloadMyModels(),
      modelProvider.reloadPublicModels(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final datasetProvider = Provider.of<DatasetProviderUML>(context);
    final modelProvider = Provider.of<ModelProviderUML>(context);
    final lang = Provider.of<LanguageProvider>(context);

    final user = auth.currentChercheur;

    if (user == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(lang.loading),
          ],
        ),
      );
    }

    final datasetCount = datasetProvider.originalDatasets.length;
    final modelCount = modelProvider.myModels.length;
    final publicCount = datasetProvider.communityDatasets.length;

    // ── Last 2 of each section (sorted by date descending) ────────────────
    final recentActivity =
        ([...datasetProvider.originalDatasets]
              ..sort((a, b) => b.creationDate.compareTo(a.creationDate)))
            .take(2)
            .toList();

    final recentPublicDatasets =
        ([...datasetProvider.communityDatasets]
              ..sort((a, b) => b.creationDate.compareTo(a.creationDate)))
            .take(2)
            .toList();

    final recentPublicModels =
        ([...modelProvider.publicModels]..sort((a, b) {
              final aDate = a.createdAt ?? DateTime(0);
              final bDate = b.createdAt ?? DateTime(0);
              return bDate.compareTo(aDate);
            }))
            .take(2)
            .toList();

    return RefreshIndicator(
      onRefresh: _refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${lang.welcomeBack}, ${user.name}',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: AppTheme.foregroundText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              lang.dashboardSubtitle,
              style: TextStyle(fontSize: 16, color: AppTheme.mutedForeground),
            ),
            const SizedBox(height: 32),

            GridView.count(
              crossAxisCount: 4,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                StatCard(
                  icon: Icons.dataset,
                  value: datasetProvider.isLoadingDatasets
                      ? '…'
                      : datasetCount.toString(),
                  label: lang.myDatasets,
                  color: AppTheme.primaryBlue,
                ),
                StatCard(
                  icon: Icons.psychology,
                  value: modelProvider.isLoadingDatasets
                      ? '…'
                      : modelCount.toString(),
                  label: lang.trainedModels,
                  color: AppTheme.secondaryCyan,
                ),
                StatCard(
                  icon: Icons.public,
                  value: datasetProvider.isLoadingDatasets
                      ? '…'
                      : publicCount.toString(),
                  label: lang.publicDatasets,
                  color: AppTheme.accentTeal,
                ),
                StatCard(
                  icon: Icons.people,
                  value: datasetProvider.isLoadingDatasets
                      ? '…'
                      : datasetProvider.communitySharesCount.toString(),
                  label: lang.communityShares,
                  color: AppTheme.chartColors[4],
                ),
              ],
            ),
            const SizedBox(height: 32),

            // ── Recent Activity (last 2 by date) ────────────────────────
            Text(
              lang.recentActivity,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.border),
              ),
              child: recentActivity.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Center(
                        child: Text(
                          lang.noActivityYet,
                          style: TextStyle(color: AppTheme.mutedForeground),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : Column(
                      children: recentActivity
                          .map(
                            (ds) => _activityItem(
                              '${lang.myDatasets}: ${ds.name}',
                              _formatRelativeDate(ds.creationDate, lang),
                              Icons.cloud_done,
                            ),
                          )
                          .toList(),
                    ),
            ),
            const SizedBox(height: 32),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Public Datasets (last 2 by date) ──────────────────────
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            lang.publicDatasetsTitle,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${datasetProvider.communityDatasets.length} ${lang.shared}',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.mutedForeground,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (recentPublicDatasets.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.border),
                          ),
                          child: Center(
                            child: Text(
                              lang.noCommunityDatasets,
                              style: TextStyle(color: AppTheme.mutedForeground),
                            ),
                          ),
                        )
                      else
                        ...recentPublicDatasets.map(
                          (ds) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: PublicDatasetCard(
                              name: ds.name,
                              type: ds.type,
                              owner: ds.owner.name,
                              records: ds.features.length,
                              lastModified: _formatRelativeDate(
                                ds.creationDate,
                                lang,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),

                // ── Public Models (last 2 by date) ────────────────────────
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lang.publicModels,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (recentPublicModels.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Center(
                            child: Text(
                              lang.t(
                                'No public models available',
                                'Aucun modèle public disponible',
                              ),
                              style: TextStyle(color: AppTheme.mutedForeground),
                            ),
                          ),
                        )
                      else
                        ...recentPublicModels.map((model) {
                          final isRegression = (model.taskType ?? '')
                              .toLowerCase()
                              .contains('regress');
                          final score = isRegression
                              ? (model.r2 ?? model.accuracy ?? 0.0)
                              : (model.accuracy ?? model.r2 ?? 0.0);
                          final accuracy = (score * 100).toInt();
                          final createdDate = model.createdAt != null
                              ? _formatRelativeDate(model.createdAt!, lang)
                              : lang.t('Recently', 'Récemment');

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: PublicModelCard(
                              name: model.name ?? 'Unknown Model',
                              accuracy: accuracy,
                              owner: model.ownerName ?? 'Unknown',
                              algorithm: model.modelType ?? 'Unknown',
                              created: createdDate,
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatRelativeDate(DateTime dt, LanguageProvider lang) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return lang.t('Just now', "À l'instant");
    if (diff.inHours < 1) {
      return lang.t('${diff.inMinutes}m ago', 'Il y a ${diff.inMinutes}m');
    }
    if (diff.inDays < 1) {
      return lang.t('${diff.inHours}h ago', 'Il y a ${diff.inHours}h');
    }
    if (diff.inDays == 1) {
      return lang.t('1 day ago', 'Il y a 1 jour');
    }
    if (diff.inDays < 30) {
      return lang.t('${diff.inDays} days ago', 'Il y a ${diff.inDays} jours');
    }
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  Widget _activityItem(String title, String time, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.muted,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: AppTheme.primaryBlue),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                Text(
                  time,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.mutedForeground,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
