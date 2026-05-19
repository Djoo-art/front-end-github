import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/language_provider.dart';
import '../theme/app_theme.dart';

class ExportReportsPage extends StatefulWidget {
  const ExportReportsPage({super.key});

  @override
  State<ExportReportsPage> createState() => _ExportReportsPageState();
}

class _ExportReportsPageState extends State<ExportReportsPage> {
  String selectedFormat = 'PDF';
  String selectedPaperSize = 'A4';
  bool includeCode = false;

  Map<String, bool> _reportSections(LanguageProvider lang) => {
    lang.t('Executive Summary', 'Résumé exécutif'): true,
    lang.t('Dataset Overview', 'Vue d\'ensemble du jeu de données'): true,
    lang.t('Data Preprocessing Steps', 'Étapes de prétraitement'): true,
    lang.t(
      'Model Architecture & Hyperparameters',
      'Architecture et hyperparamètres',
    ): true,
    lang.t(
      'Training Results & Metrics',
      'Résultats et métriques d\'entraînement',
    ): true,
    lang.t('XAI Explanations', 'Explications XAI'): true,
    lang.t('Visualizations & Charts', 'Visualisations et graphiques'): true,
    lang.t('Geographic Distribution Map', 'Carte de distribution géographique'):
        true,
    lang.t('Conclusions & Recommendations', 'Conclusions et recommandations'):
        true,
    lang.t('Appendix (Raw Data Tables)', 'Annexe (tableaux de données brutes)'):
        false,
  };

  // Keep state for sections separately so toggle works
  final Map<String, bool> _sectionState = {};

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageProvider>(context);

    // Sync section state on first build per language
    final sections = _reportSections(lang);
    for (final key in sections.keys) {
      _sectionState.putIfAbsent(key, () => sections[key]!);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Text(
            lang.exportReports,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppTheme.foregroundText,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            lang.exportReportsSub,
            style: TextStyle(fontSize: 16, color: AppTheme.mutedForeground),
          ),
          const SizedBox(height: 32),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Report Preview
              Expanded(
                flex: 2,
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lang.reportPreview,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: AppTheme.background,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppTheme.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Report header
                            Center(
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.waves,
                                    size: 40,
                                    color: AppTheme.primaryBlue,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    lang.t(
                                      'OceanXplain Analysis Report',
                                      'Rapport d\'analyse OceanXplain',
                                    ),
                                    style: TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.foregroundText,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    lang.t(
                                      'Marine Biodiversity Classification Study',
                                      'Étude de classification de la biodiversité marine',
                                    ),
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: AppTheme.mutedForeground,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    lang.t(
                                      'Phytoplankton Species Distribution Analysis',
                                      'Analyse de la distribution des espèces de phytoplancton',
                                    ),
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: AppTheme.mutedForeground,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.calendar_today,
                                        size: 14,
                                        color: Colors.grey,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        lang.t(
                                          'March 15, 2024',
                                          '15 mars 2024',
                                        ),
                                      ),
                                      const SizedBox(width: 20),
                                      Icon(
                                        Icons.person,
                                        size: 14,
                                        color: Colors.grey,
                                      ),
                                      const SizedBox(width: 4),
                                      const Text('Dr. Marie Dubois'),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 32),

                            // Executive Summary
                            Text(
                              lang.t('Executive Summary', 'Résumé exécutif'),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              lang.t(
                                'This report presents a comprehensive analysis of phytoplankton distribution patterns in the North Atlantic region using machine learning techniques. The study analyzed 1,247 samples across 12 environmental variables...',
                                'Ce rapport présente une analyse complète des schémas de distribution du phytoplancton dans l\'Atlantique Nord à l\'aide de techniques d\'apprentissage automatique. L\'étude a analysé 1 247 échantillons sur 12 variables environnementales...',
                              ),
                              style: const TextStyle(fontSize: 12, height: 1.5),
                            ),
                            const SizedBox(height: 24),

                            // Dataset Overview
                            Text(
                              lang.t(
                                'Dataset Overview',
                                'Vue d\'ensemble du jeu de données',
                              ),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            _buildReportInfoRow(
                              lang.t('Dataset', 'Jeu de données'),
                              lang.t(
                                'North Atlantic Plankton Survey 2023',
                                'Enquête plancton Atlantique Nord 2023',
                              ),
                            ),
                            _buildReportInfoRow(
                              lang.t('Samples', 'Échantillons'),
                              '1,247',
                            ),
                            _buildReportInfoRow(
                              lang.t('Features', 'Variables'),
                              '12',
                            ),
                            _buildReportInfoRow(
                              lang.t('Task Type', 'Type de tâche'),
                              lang.t('Classification', 'Classification'),
                            ),
                            const SizedBox(height: 24),

                            // Model Performance
                            Text(
                              lang.t(
                                'Model Performance',
                                'Performance du modèle',
                              ),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildReportMetric(
                                    lang.t('Accuracy', 'Précision'),
                                    '94%',
                                    AppTheme.primaryBlue,
                                  ),
                                ),
                                Expanded(
                                  child: _buildReportMetric(
                                    lang.t('Precision', 'Précision'),
                                    '92%',
                                    AppTheme.secondaryCyan,
                                  ),
                                ),
                                Expanded(
                                  child: _buildReportMetric(
                                    lang.t('Recall', 'Rappel'),
                                    '91%',
                                    AppTheme.accentTeal,
                                  ),
                                ),
                                Expanded(
                                  child: _buildReportMetric(
                                    'F1-Score',
                                    '0.92',
                                    AppTheme.chartColors[4],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),

                            // XAI Summary
                            Text(
                              lang.t('XAI Insights', 'Insights XAI'),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppTheme.muted,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                lang.t(
                                  'Feature importance analysis using SHAP values reveals that abundance (0.35) and temperature (0.28) are the strongest predictors of species classification.',
                                  'L\'analyse de l\'importance des variables par valeurs SHAP révèle que l\'abondance (0,35) et la température (0,28) sont les meilleurs prédicteurs.',
                                ),
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 24),

              // Export Options
              Expanded(
                flex: 1,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            lang.exportOptions,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 24),

                          Text(
                            lang.exportFormat,
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _buildFormatButton(
                                  'PDF',
                                  Icons.picture_as_pdf,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _buildFormatButton(
                                  lang.t('Word', 'Word'),
                                  Icons.description,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _buildFormatButton('HTML', Icons.html),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          Text(
                            lang.paperSize,
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(child: _buildSizeButton('A4')),
                              const SizedBox(width: 8),
                              Expanded(child: _buildSizeButton('Letter')),
                            ],
                          ),
                          const SizedBox(height: 24),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(lang.includeCode),
                              Switch(
                                value: includeCode,
                                onChanged: (v) =>
                                    setState(() => includeCode = v),
                                activeThumbColor: AppTheme.accentTeal,
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          Text(
                            lang.includeSections,
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(height: 12),
                          ..._reportSections(lang).keys.map(
                            (section) => CheckboxListTile(
                              title: Text(
                                section,
                                style: const TextStyle(fontSize: 13),
                              ),
                              value: _sectionState[section] ?? true,
                              onChanged: (value) => setState(
                                () => _sectionState[section] = value!,
                              ),
                              dense: true,
                              controlAffinity: ListTileControlAffinity.leading,
                            ),
                          ),
                          const SizedBox(height: 24),

                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              onPressed: () {},
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primaryBlue,
                              ),
                              child: Text(
                                lang.exportReport,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Column(
                        children: [
                          _buildExportButton(
                            lang.exportModel,
                            Icons.model_training,
                            AppTheme.primaryBlue,
                          ),
                          const SizedBox(height: 12),
                          _buildExportButton(
                            lang.exportResults,
                            Icons.table_chart,
                            AppTheme.secondaryCyan,
                          ),
                          const SizedBox(height: 12),
                          _buildExportButton(
                            lang.exportVisualizations,
                            Icons.image,
                            AppTheme.accentTeal,
                          ),
                          const SizedBox(height: 12),
                          _buildExportButton(
                            lang.exportXai,
                            Icons.psychology,
                            AppTheme.chartColors[4],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFormatButton(String format, IconData icon) {
    final isSelected = selectedFormat == format;
    return GestureDetector(
      onTap: () => setState(() => selectedFormat = format),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryBlue : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? AppTheme.primaryBlue : AppTheme.border,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isSelected ? Colors.white : AppTheme.foregroundText,
              size: 20,
            ),
            const SizedBox(height: 4),
            Text(
              format,
              style: TextStyle(
                color: isSelected ? Colors.white : AppTheme.foregroundText,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSizeButton(String size) {
    final isSelected = selectedPaperSize == size;
    return GestureDetector(
      onTap: () => setState(() => selectedPaperSize = size),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryBlue : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? AppTheme.primaryBlue : AppTheme.border,
          ),
        ),
        child: Text(
          size,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isSelected ? Colors.white : AppTheme.foregroundText,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildExportButton(String label, IconData icon, Color color) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () {},
        icon: Icon(icon, color: color),
        label: Text(label, style: TextStyle(color: color)),
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: color.withOpacity(0.5)),
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }

  Widget _buildReportInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text('$label:', style: const TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(width: 8),
          Text(value),
        ],
      ),
    );
  }

  Widget _buildReportMetric(String label, String value, Color color) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(fontSize: 10, color: AppTheme.mutedForeground),
          ),
        ],
      ),
    );
  }
}
