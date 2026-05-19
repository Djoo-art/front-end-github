import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/domain_models.dart';
import '../providers/dataset_provider_uml.dart';
import '../providers/language_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/dataset_card.dart';

class DatasetLibraryPage extends StatefulWidget {
  const DatasetLibraryPage({super.key});

  @override
  State<DatasetLibraryPage> createState() => _DatasetLibraryPageState();
}

class _DatasetLibraryPageState extends State<DatasetLibraryPage> {
  int _selectedTab = 0;
  String searchQuery = '';
  String selectedTask = 'All';

  List<Dataset> _applyFilters(List<DatasetOriginal> source) {
    return source.where((ds) {
      final matchesSearch = ds.name.toLowerCase().contains(
        searchQuery.toLowerCase(),
      );
      final matchesTask = selectedTask == 'All' || ds.type == selectedTask;
      return matchesSearch && matchesTask;
    }).toList();
  }

  void _selectDataset(Dataset dataset) {
    final provider = Provider.of<DatasetProviderUML>(context, listen: false);
    final lang = Provider.of<LanguageProvider>(context, listen: false);
    provider.setCurrentDataset(dataset);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${dataset.name} ${lang.t('selected as current dataset', 'sélectionné comme jeu de données actuel')}',
        ),
      ),
    );
  }

  Future<void> _importCommunityDataset(DatasetOriginal ds) async {
    final provider = Provider.of<DatasetProviderUML>(context, listen: false);
    final lang = Provider.of<LanguageProvider>(context, listen: false);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 20),
            Expanded(
              child: Text(
                lang.t(
                  'Importing "${ds.name}"…',
                  'Importation de "${ds.name}"…',
                ),
              ),
            ),
          ],
        ),
      ),
    );

    try {
      final imported = await provider.importCommunityDataset(ds);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      if (imported != null) {
        provider.setCurrentDataset(imported);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.green.shade700,
            content: Text(
              lang.t(
                '"${imported.name}" imported and selected.',
                '"${imported.name}" importé et sélectionné.',
              ),
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: Text(
              lang.t(
                'Import failed. Please try again.',
                'Échec de l\'importation.',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade700,
          content: Text(lang.t('Error: $e', 'Erreur : $e')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<DatasetProviderUML>(context);
    final lang = Provider.of<LanguageProvider>(context);
    final isLoading = provider.isLoadingDatasets;

    final myDatasets = _applyFilters(provider.originalDatasets);
    final communityDatasets = _applyFilters(provider.communityDatasets);
    final myCount = provider.originalDatasets.length;
    final communityCount = provider.communityDatasets.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            lang.datasetLibrary,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppTheme.foregroundText,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            lang.datasetLibrarySub,
            style: TextStyle(fontSize: 16, color: AppTheme.mutedForeground),
          ),
          const SizedBox(height: 32),

          // Pill tab selector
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
                  label: lang.myDatasetsTab,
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

          // Search + Filter
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (v) => setState(() => searchQuery = v),
                    decoration: InputDecoration(
                      hintText: _selectedTab == 0
                          ? lang.searchMyDatasets
                          : lang.searchCommunity,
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
                DropdownButton<String>(
                  value: selectedTask,
                  underline: const SizedBox(),
                  items: [
                    DropdownMenuItem(value: 'All', child: Text(lang.allTasks)),
                    DropdownMenuItem(
                      value: 'Classification',
                      child: Text(lang.classification),
                    ),
                    DropdownMenuItem(
                      value: 'Regression',
                      child: Text(lang.regression),
                    ),
                  ],
                  onChanged: (val) => setState(() => selectedTask = val!),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Content
          if (isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(48),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_selectedTab == 0)
            _buildMyDatasetsTab(myDatasets, provider, lang)
          else
            _buildCommunityTab(communityDatasets, provider, lang),
        ],
      ),
    );
  }

  Widget _buildMyDatasetsTab(
    List<Dataset> filtered,
    DatasetProviderUML provider,
    LanguageProvider lang,
  ) {
    if (provider.originalDatasets.isEmpty) {
      return _emptyState(
        icon: Icons.cloud_upload_outlined,
        title: lang.noMyDatasets,
        subtitle: lang.noMyDatasetsSub,
      );
    }
    if (filtered.isEmpty) {
      return _emptyState(
        icon: Icons.search_off,
        title: lang.noResults,
        subtitle: lang.noResultsSub,
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 1.0,
      ),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final ds = filtered[index];
        return DatasetCard(dataset: ds, onImport: () => _selectDataset(ds));
      },
    );
  }

  Widget _buildCommunityTab(
    List<Dataset> filtered,
    DatasetProviderUML provider,
    LanguageProvider lang,
  ) {
    if (filtered.isEmpty && provider.communityDatasets.isEmpty) {
      return _emptyState(
        icon: Icons.people_outline,
        title: lang.noCommunityDatasets,
        subtitle: lang.noCommunityDatasetsSub,
      );
    }
    if (filtered.isEmpty) {
      return _emptyState(
        icon: Icons.search_off,
        title: lang.noResults,
        subtitle: lang.t(
          'No community datasets match your search.',
          'Aucune donnée communautaire ne correspond.',
        ),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 1.0,
      ),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final ds = filtered[index] as DatasetOriginal;
        return DatasetCard(
          dataset: ds,
          onImport: () => _importCommunityDataset(ds),
          buttonLabel: 'Import',
        );
      },
    );
  }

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
