import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../models/domain_models.dart';
import '../providers/dataset_provider_uml.dart';
import '../providers/language_provider.dart';
import '../theme/app_theme.dart';
import '../routes/app_router.dart';

class ModelLibraryPage extends StatefulWidget {
  const ModelLibraryPage({super.key});

  @override
  State<ModelLibraryPage> createState() => _ModelLibraryPageState();
}

class _ModelLibraryPageState extends State<ModelLibraryPage> {
  int _selectedTab = 0;

  String searchQuery = '';
  String selectedAlgorithm = 'All';
  String selectedDataset = 'All';
  String selectedSort = 'highest';

  List<TrainedModel> _applyFilters(List<TrainedModel> source) {
    final filtered = source.where((m) {
      final matchesSearch = (m.name ?? '').toLowerCase().contains(
        searchQuery.toLowerCase(),
      );
      final matchesAlgo =
          selectedAlgorithm == 'All' || m.modelType == selectedAlgorithm;
      final matchesDataset =
          selectedDataset == 'All' || (m.datasetName ?? '') == selectedDataset;
      return matchesSearch && matchesAlgo && matchesDataset;
    }).toList();

    double sortScore(TrainedModel m) =>
        m.taskType == 'regression' ? (m.r2 ?? 0.0) : (m.accuracy ?? 0.0);

    filtered.sort(
      (a, b) => selectedSort == 'highest'
          ? sortScore(b).compareTo(sortScore(a))
          : sortScore(a).compareTo(sortScore(b)),
    );

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<DatasetProviderUML>(context);
    final lang = Provider.of<LanguageProvider>(context);
    final isLoading = provider.isLoadingDatasets;

    final allAlgorithms = {
      ...provider.myModels.map((m) => m.modelType ?? ''),
      ...provider.publicModels.map((m) => m.modelType ?? ''),
    }.where((t) => t.isNotEmpty).toList()..sort();

    final allDatasets = {
      ...provider.myModels.map((m) => m.datasetName ?? ''),
      ...provider.publicModels.map((m) => m.datasetName ?? ''),
    }.where((d) => d.isNotEmpty).toList()..sort();

    final myModels = _applyFilters(provider.myModels);
    final communityModels = _applyFilters(provider.publicModels);
    final myCount = provider.myModels.length;
    final communityCount = provider.publicModels.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ──────────────────────────────────────────────────────
          Text(
            lang.modelLibrary,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppTheme.foregroundText,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            lang.modelLibrarySub,
            style: TextStyle(fontSize: 16, color: AppTheme.mutedForeground),
          ),
          const SizedBox(height: 32),

          // ── Pill tab selector ────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppTheme.muted,
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _tabButton(
                  label: lang.t('My Models', 'Mes Modèles'),
                  count: myCount,
                  selected: _selectedTab == 0,
                  onTap: () => setState(() => _selectedTab = 0),
                ),
                _tabButton(
                  label: lang.communityTab,
                  count: communityCount,
                  selected: _selectedTab == 1,
                  onTap: () => setState(() => _selectedTab = 1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // ── Search + Filters ─────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        onChanged: (v) => setState(() => searchQuery = v),
                        decoration: InputDecoration(
                          hintText: _selectedTab == 0
                              ? lang.t(
                                  'Search my models…',
                                  'Rechercher mes modèles…',
                                )
                              : lang.searchModels,
                          prefixIcon: Icon(
                            Icons.search,
                            color: AppTheme.mutedForeground,
                          ),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    Container(height: 40, width: 1, color: AppTheme.border),
                    const SizedBox(width: 16),

                    // Algorithm filter
                    Text(
                      '${lang.algorithm}: ',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: AppTheme.mutedForeground,
                        fontSize: 13,
                      ),
                    ),
                    DropdownButton<String>(
                      value: selectedAlgorithm,
                      underline: const SizedBox(),
                      items: [
                        DropdownMenuItem(
                          value: 'All',
                          child: Text(lang.allTasks),
                        ),
                        ...allAlgorithms.map(
                          (a) => DropdownMenuItem(value: a, child: Text(a)),
                        ),
                      ],
                      onChanged: (val) =>
                          setState(() => selectedAlgorithm = val ?? 'All'),
                    ),
                    const SizedBox(width: 16),
                    Container(height: 40, width: 1, color: AppTheme.border),
                    const SizedBox(width: 16),

                    // Dataset filter
                    Text(
                      '${lang.t('Dataset', 'Données')}: ',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: AppTheme.mutedForeground,
                        fontSize: 13,
                      ),
                    ),
                    DropdownButton<String>(
                      value: selectedDataset,
                      underline: const SizedBox(),
                      items: [
                        DropdownMenuItem(
                          value: 'All',
                          child: Text(
                            lang.t('All Datasets', 'Tous les jeux de données'),
                          ),
                        ),
                        ...allDatasets.map(
                          (d) => DropdownMenuItem(value: d, child: Text(d)),
                        ),
                      ],
                      onChanged: (val) =>
                          setState(() => selectedDataset = val ?? 'All'),
                    ),
                    const SizedBox(width: 16),
                    Container(height: 40, width: 1, color: AppTheme.border),
                    const SizedBox(width: 16),

                    // Sort
                    Text(
                      '${lang.filters}: ',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: AppTheme.mutedForeground,
                        fontSize: 13,
                      ),
                    ),
                    DropdownButton<String>(
                      value: selectedSort,
                      underline: const SizedBox(),
                      items: [
                        DropdownMenuItem(
                          value: 'highest',
                          child: Text(lang.highestAccuracy),
                        ),
                        DropdownMenuItem(
                          value: 'lowest',
                          child: Text(lang.lowestAccuracy),
                        ),
                      ],
                      onChanged: (val) =>
                          setState(() => selectedSort = val ?? 'highest'),
                    ),
                    const SizedBox(width: 16),
                    TextButton.icon(
                      onPressed: () => setState(() {
                        searchQuery = '';
                        selectedAlgorithm = 'All';
                        selectedDataset = 'All';
                        selectedSort = 'highest';
                      }),
                      icon: const Icon(Icons.clear, size: 16),
                      label: Text(lang.clearFilters),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // ── Content ──────────────────────────────────────────────────────
          if (isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(48),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_selectedTab == 0)
            _buildMyModelsTab(myModels, provider.myModels.isEmpty, lang)
          else
            _buildCommunityTab(
              communityModels,
              provider.publicModels.isEmpty,
              lang,
            ),
        ],
      ),
    );
  }

  // ── My Models tab ─────────────────────────────────────────────────────────
  Widget _buildMyModelsTab(
    List<TrainedModel> filtered,
    bool sourceEmpty,
    LanguageProvider lang,
  ) {
    if (sourceEmpty) {
      return _emptyState(
        icon: Icons.model_training_outlined,
        title: lang.t('No models trained yet', 'Aucun modèle entraîné'),
        subtitle: lang.t(
          'Train a model and save it to see it here.',
          'Entraînez un modèle et enregistrez-le pour le voir ici.',
        ),
      );
    }
    if (filtered.isEmpty) {
      return _emptyState(
        icon: Icons.search_off,
        title: lang.noResults,
        subtitle: lang.t(
          'No models match your search or filters.',
          'Aucun modèle ne correspond à votre recherche ou vos filtres.',
        ),
      );
    }
    return _buildModelGrid(filtered, lang, isMyModel: true);
  }

  // ── Community tab ─────────────────────────────────────────────────────────
  Widget _buildCommunityTab(
    List<TrainedModel> filtered,
    bool sourceEmpty,
    LanguageProvider lang,
  ) {
    if (sourceEmpty) {
      return _emptyState(
        icon: Icons.people_outline,
        title: lang.t('No public models yet', 'Aucun modèle public disponible'),
        subtitle: lang.t(
          'Models saved as public by researchers will appear here.',
          'Les modèles rendus publics par les chercheurs apparaîtront ici.',
        ),
      );
    }
    if (filtered.isEmpty) {
      return _emptyState(
        icon: Icons.search_off,
        title: lang.noResults,
        subtitle: lang.t(
          'No models match your search or filters.',
          'Aucun modèle ne correspond à votre recherche ou vos filtres.',
        ),
      );
    }
    return _buildModelGrid(filtered, lang, isMyModel: false);
  }

  // ── Shared grid ───────────────────────────────────────────────────────────
  Widget _buildModelGrid(
    List<TrainedModel> models,
    LanguageProvider lang, {
    bool isMyModel = false,
  }) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 1.0,
      ),
      itemCount: models.length,
      itemBuilder: (context, index) {
        return _ModelCard(
          model: models[index],
          lang: lang,
          isMyModel: isMyModel,
        );
      },
    );
  }

  // ── Pill tab button ───────────────────────────────────────────────────────
  Widget _tabButton({
    required String label,
    required int count,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(26),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                color: selected
                    ? AppTheme.foregroundText
                    : AppTheme.mutedForeground,
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: selected
                      ? AppTheme.primaryBlue.withOpacity(0.12)
                      : AppTheme.mutedForeground.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? AppTheme.primaryBlue
                        : AppTheme.mutedForeground,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          children: [
            Icon(
              icon,
              size: 64,
              color: AppTheme.mutedForeground.withOpacity(0.4),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.foregroundText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: AppTheme.mutedForeground),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Model Card ────────────────────────────────────────────────────────────────

class _ModelCard extends StatelessWidget {
  final TrainedModel model;
  final LanguageProvider lang;
  final bool isMyModel;

  const _ModelCard({
    required this.model,
    required this.lang,
    this.isMyModel = false,
  });

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.delete_outline,
                color: Colors.red,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Text(lang.t('Delete Model', 'Supprimer le modèle')),
          ],
        ),
        content: Text(
          lang.t(
            'Are you sure you want to delete "${model.name}"? This action cannot be undone.',
            'Voulez-vous vraiment supprimer "${model.name}" ? Cette action est irréversible.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(lang.t('Cancel', 'Annuler')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              lang.t('Delete', 'Supprimer'),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final provider = Provider.of<DatasetProviderUML>(context, listen: false);
    try {
      await provider.deleteModel(model.id ?? '');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${model.name ?? ''} ${lang.t('deleted successfully', 'supprimé avec succès')}',
            ),
            backgroundColor: Colors.red.shade600,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              lang.t('Error deleting model', 'Erreur lors de la suppression'),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Case-insensitive check — after re-login the API may return 'Regression'
    // or 'REGRESSION' instead of 'regression', which broke score display.
    // Also treat the presence of a non-null r2 value as a regression indicator
    // so models created before taskType was normalised still show correctly.
    final isRegression =
        (model.taskType ?? '').toLowerCase().contains('regress') ||
        (model.r2 != null && model.accuracy == null);

    // For regression show R², for classification show accuracy.
    // Cross-fallback ensures partially saved models still show something.
    final double score = isRegression
        ? (model.r2 ?? model.accuracy ?? 0.0)
        : (model.accuracy ?? model.r2 ?? 0.0);
    final String scoreLabel = isRegression
        ? 'R² ${score.toStringAsFixed(3)}'
        : '${(score * 100).toStringAsFixed(1)}%';

    // Same colour thresholds work for both R² and accuracy.
    final color = score >= 0.9
        ? AppTheme.accentTeal
        : score >= 0.75
        ? AppTheme.primaryBlue
        : AppTheme.destructive;

    // Clamp to [0,1] for the progress bar (R² can be negative on bad fits).
    final double barValue = score.clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Top row: icon + delete button (if mine) + accuracy badge ──────
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.primaryBlue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.model_training,
                  size: 24,
                  color: AppTheme.primaryBlue,
                ),
              ),
              const Spacer(),

              // Visibility badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: model.isPublic
                      ? AppTheme.accentTeal.withOpacity(0.1)
                      : AppTheme.muted,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      model.isPublic ? Icons.public : Icons.lock_outline,
                      size: 11,
                      color: model.isPublic
                          ? AppTheme.accentTeal
                          : AppTheme.mutedForeground,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      model.isPublic ? lang.publicBadge : lang.privateBadge,
                      style: TextStyle(
                        fontSize: 10,
                        color: model.isPublic
                            ? AppTheme.accentTeal
                            : AppTheme.mutedForeground,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: color.withOpacity(0.4)),
                ),
                child: Text(
                  scoreLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Model name
          Text(
            model.name ?? '—',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),

          // Algorithm type badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppTheme.muted,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              model.modelType ?? '—',
              style: TextStyle(
                fontSize: 11,
                color: AppTheme.mutedForeground,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Trained on
          Row(
            children: [
              Icon(
                Icons.dataset_outlined,
                size: 13,
                color: AppTheme.mutedForeground,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${lang.trainedOn} ${model.datasetName ?? '—'}',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.mutedForeground,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),

          // Owner
          Row(
            children: [
              Icon(
                Icons.person_outline,
                size: 13,
                color: AppTheme.mutedForeground,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${lang.owner} ${model.ownerName ?? '—'}',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.mutedForeground,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),

          const Spacer(),

          // Performance bar
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    lang.performance,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.mutedForeground,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    scoreLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: barValue,
                  backgroundColor: AppTheme.muted,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                  minHeight: 6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Use Model + Delete buttons
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    final provider = Provider.of<DatasetProviderUML>(
                      context,
                      listen: false,
                    );
                    provider.setActiveModel(model);
                    // Navigate via GoRouter so the sidebar stays visible.
                    context.go(AppRoutes.explainability);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryBlue,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    lang.useModel,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              if (isMyModel) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _confirmDelete(context),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.red.withOpacity(0.3),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
