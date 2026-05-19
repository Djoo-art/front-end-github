import 'package:figma_project/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/language_provider.dart';

class HelpPage extends StatefulWidget {
  const HelpPage({super.key});

  @override
  State<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends State<HelpPage> {
  List<Map<String, dynamic>> _quickStartSteps(LanguageProvider lang) => [
    {
      'step': 1,
      'title': lang.t('Upload Dataset', 'Importer un jeu de données'),
      'description': lang.t(
        'Start by uploading your marine biology dataset',
        'Commencez par importer votre jeu de données de biologie marine',
      ),
      'module': lang.t('Dataset Management', 'Gestion des données'),
    },
    {
      'step': 2,
      'title': lang.t('Preprocess Data', 'Prétraiter les données'),
      'description': lang.t(
        'Clean and prepare your data for analysis',
        'Nettoyez et préparez vos données pour l\'analyse',
      ),
      'module': lang.t('Data Preprocessing', 'Prétraitement des données'),
    },
    {
      'step': 3,
      'title': lang.t('Train Model', 'Entraîner le modèle'),
      'description': lang.t(
        'Select and train a machine learning model',
        'Sélectionnez et entraînez un modèle d\'apprentissage automatique',
      ),
      'module': lang.t('Model Training', 'Entraînement du modèle'),
    },
    {
      'step': 4,
      'title': lang.t('Analyze with XAI', 'Analyser avec XAI'),
      'description': lang.t(
        'Understand model predictions with XAI',
        'Comprenez les prédictions du modèle avec XAI',
      ),
      'module': lang.t('Explainability', 'Explicabilité'),
    },
    {
      'step': 5,
      'title': lang.t('Visualize Results', 'Visualiser les résultats'),
      'description': lang.t(
        'Create interactive visualizations',
        'Créez des visualisations interactives',
      ),
      'module': lang.t('Visualization', 'Visualisation'),
    },
    {
      'step': 6,
      'title': lang.t('Export Report', 'Exporter le rapport'),
      'description': lang.t(
        'Generate comprehensive reports',
        'Générez des rapports complets',
      ),
      'module': lang.t('Export & Reports', 'Export & Rapports'),
    },
  ];

  List<Map<String, dynamic>> _videoTutorials(LanguageProvider lang) => [
    {
      'title': lang.t('Getting Started', 'Démarrage'),
      'duration': '5:23',
      'description': lang.t(
        'Create account, navigate interface, upload your first dataset',
        'Créer un compte, naviguer dans l\'interface, importer votre premier jeu de données',
      ),
      'icon': Icons.play_circle_filled,
    },
    {
      'title': lang.t(
        'Data Upload & Management',
        'Import & gestion des données',
      ),
      'duration': '8:45',
      'description': lang.t(
        'Supported file formats, configure metadata, set visibility',
        'Formats de fichiers supportés, configurer les métadonnées, définir la visibilité',
      ),
      'icon': Icons.upload_file,
    },
    {
      'title': lang.t(
        'Data Preprocessing Walkthrough',
        'Guide de prétraitement',
      ),
      'duration': '12:30',
      'description': lang.t(
        'Handle missing values, detect outliers, normalize features',
        'Gérer les valeurs manquantes, détecter les valeurs aberrantes, normaliser',
      ),
      'icon': Icons.data_usage,
    },
    {
      'title': lang.t(
        'Training Your First Model',
        'Entraîner votre premier modèle',
      ),
      'duration': '15:20',
      'description': lang.t(
        'Select algorithm, configure hyperparameters, interpret results',
        'Choisir l\'algorithme, configurer les hyperparamètres, interpréter les résultats',
      ),
      'icon': Icons.model_training,
    },
    {
      'title': lang.t('Understanding XAI', 'Comprendre le XAI'),
      'duration': '18:50',
      'description': lang.t(
        'SHAP values explained, feature importance, local vs global',
        'Valeurs SHAP expliquées, importance des variables, local vs global',
      ),
      'icon': Icons.psychology,
    },
    {
      'title': lang.t('Advanced Visualizations', 'Visualisations avancées'),
      'duration': '10:15',
      'description': lang.t(
        'Create custom plots, interpret heatmaps, time series',
        'Créer des graphiques personnalisés, interpréter les cartes de chaleur, séries temporelles',
      ),
      'icon': Icons.bar_chart,
    },
    {
      'title': lang.t('Geospatial Analysis', 'Analyse géospatiale'),
      'duration': '9:40',
      'description': lang.t(
        'Plot sampling locations, create abundance heatmaps',
        'Tracer les sites d\'échantillonnage, créer des cartes d\'abondance',
      ),
      'icon': Icons.map,
    },
    {
      'title': lang.t('Generating Reports', 'Générer des rapports'),
      'duration': '7:30',
      'description': lang.t(
        'Customize sections, export in multiple formats',
        'Personnaliser les sections, exporter dans plusieurs formats',
      ),
      'icon': Icons.description,
    },
  ];

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageProvider>(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Page Header
          Text(
            lang.helpTutorials,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppTheme.foregroundText,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            lang.helpSub,
            style: TextStyle(fontSize: 16, color: AppTheme.mutedForeground),
          ),
          const SizedBox(height: 32),

          // Quick Start Guide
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
                  lang.quickStartGuide,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  lang.quickStartSub,
                  style: const TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 24),

                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 2.5,
                  ),
                  itemCount: _quickStartSteps(lang).length,
                  itemBuilder: (context, index) {
                    final step = _quickStartSteps(lang)[index];
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.muted,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppTheme.primaryBlue,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                step['step'].toString(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  step['title'],
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  step['description'],
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.mutedForeground,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryBlue.withOpacity(
                                      0.2,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    step['module'],
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: AppTheme.primaryBlue,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Video Tutorials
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
                  lang.videoTutorials,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 24),

                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 1.2,
                  ),
                  itemCount: _videoTutorials(lang).length,
                  itemBuilder: (context, index) {
                    final tutorial = _videoTutorials(lang)[index];
                    return Container(
                      decoration: BoxDecoration(
                        color: AppTheme.muted,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Thumbnail
                          Expanded(
                            flex: 3,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    AppTheme.primaryBlue,
                                    AppTheme.secondaryCyan,
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(8),
                                ),
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Icon(
                                    tutorial['icon'],
                                    size: 40,
                                    color: Colors.white.withOpacity(0.8),
                                  ),
                                  Positioned(
                                    bottom: 8,
                                    right: 8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withOpacity(0.6),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        tutorial['duration'],
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // Info
                          Expanded(
                            flex: 2,
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tutorial['title'],
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    tutorial['description'],
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: AppTheme.mutedForeground,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const Spacer(),
                                  SizedBox(
                                    width: double.infinity,
                                    child: TextButton(
                                      onPressed: () {},
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 4,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: Text(
                                        lang.watch,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  ),
                                ],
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
          ),
          const SizedBox(height: 32),

          // Documentation and Support
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Documentation Accordion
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
                        lang.documentation,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildAccordionItem(
                        lang.t(
                          'Marine Science Terminology',
                          'Terminologie des sciences marines',
                        ),
                        Icons.science,
                        [
                          lang.t(
                            'Phytoplankton - Microscopic marine algae',
                            'Phytoplancton - Micro-algues marines',
                          ),
                          lang.t(
                            'Zooplankton - Animal plankton',
                            'Zooplancton - Plancton animal',
                          ),
                          lang.t(
                            'Thermocline - Temperature gradient layer',
                            'Thermocline - Couche de gradient de température',
                          ),
                          lang.t(
                            'Halocline - Salinity gradient layer',
                            'Halocline - Couche de gradient de salinité',
                          ),
                          lang.t(
                            'Pycnocline - Density gradient layer',
                            'Pycnocline - Couche de gradient de densité',
                          ),
                        ],
                      ),
                      _buildAccordionItem(
                        lang.t(
                          'Statistical Methods Used',
                          'Méthodes statistiques utilisées',
                        ),
                        Icons.calculate,
                        [
                          lang.t(
                            'Descriptive Statistics',
                            'Statistiques descriptives',
                          ),
                          lang.t(
                            'Correlation Analysis',
                            'Analyse de corrélation',
                          ),
                          lang.t(
                            'Principal Component Analysis (PCA)',
                            'Analyse en composantes principales (ACP)',
                          ),
                          'ANOVA',
                          lang.t(
                            'Time Series Analysis',
                            'Analyse de séries temporelles',
                          ),
                        ],
                      ),
                      _buildAccordionItem(
                        lang.t(
                          'Machine Learning Algorithms',
                          'Algorithmes d\'apprentissage automatique',
                        ),
                        Icons.smart_toy,
                        [
                          lang.t(
                            'Random Forest - Ensemble learning',
                            'Forêt aléatoire - Apprentissage par ensemble',
                          ),
                          lang.t(
                            'XGBoost - Gradient boosting',
                            'XGBoost - Gradient boosting',
                          ),
                          lang.t(
                            'Neural Networks - Deep learning',
                            'Réseaux de neurones - Apprentissage profond',
                          ),
                          lang.t(
                            'Support Vector Machines',
                            'Machines à vecteurs de support',
                          ),
                          lang.t(
                            'Logistic/Linear Regression',
                            'Régression logistique/linéaire',
                          ),
                        ],
                      ),
                      _buildAccordionItem(
                        lang.t(
                          'XAI Techniques Explained',
                          'Techniques XAI expliquées',
                        ),
                        Icons.psychology,
                        [
                          lang.t(
                            'SHAP - Game theory approach',
                            'SHAP - Approche par théorie des jeux',
                          ),
                          lang.t(
                            'LIME - Local explanations',
                            'LIME - Explications locales',
                          ),
                          lang.t(
                            'Partial Dependence Plots',
                            'Graphes de dépendance partielle',
                          ),
                          lang.t(
                            'Feature Importance',
                            'Importance des variables',
                          ),
                          lang.t(
                            'Counterfactual explanations',
                            'Explications contrefactuelles',
                          ),
                        ],
                      ),
                      _buildAccordionItem(
                        lang.t('Troubleshooting Guide', 'Guide de dépannage'),
                        Icons.build,
                        [
                          lang.t(
                            'Data format issues',
                            'Problèmes de format de données',
                          ),
                          lang.t(
                            'Memory limitations',
                            'Limitations de mémoire',
                          ),
                          lang.t(
                            'Model convergence problems',
                            'Problèmes de convergence du modèle',
                          ),
                          lang.t(
                            'Visualization errors',
                            'Erreurs de visualisation',
                          ),
                          lang.t('Export failures', 'Échecs d\'exportation'),
                        ],
                      ),
                      _buildAccordionItem('FAQ', Icons.help_outline, [
                        lang.t(
                          'How to share datasets?',
                          'Comment partager des jeux de données ?',
                        ),
                        lang.t(
                          'What formats are supported?',
                          'Quels formats sont supportés ?',
                        ),
                        lang.t(
                          'How to interpret SHAP values?',
                          'Comment interpréter les valeurs SHAP ?',
                        ),
                        lang.t(
                          'Can I collaborate with others?',
                          'Puis-je collaborer avec d\'autres ?',
                        ),
                        lang.t(
                          'How to cite OceanXplain?',
                          'Comment citer OceanXplain ?',
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 24),

              // Contact Support Card
              Expanded(
                flex: 1,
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
                        lang.contactSupport,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 24),

                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.muted,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          children: [
                            ListTile(
                              leading: Icon(
                                Icons.email,
                                color: AppTheme.primaryBlue,
                              ),
                              title: Text(lang.t('Email', 'E-mail')),
                              subtitle: const Text('support@oceanxplain.org'),
                              dense: true,
                            ),
                            const Divider(),
                            ListTile(
                              leading: Icon(
                                Icons.forum,
                                color: AppTheme.secondaryCyan,
                              ),
                              title: Text(
                                lang.t(
                                  'Community Forum',
                                  'Forum communautaire',
                                ),
                              ),
                              subtitle: Text(
                                lang.t(
                                  'Join discussions',
                                  'Rejoindre les discussions',
                                ),
                              ),
                              dense: true,
                            ),
                            const Divider(),
                            ListTile(
                              leading: Icon(
                                Icons.code,
                                color: AppTheme.accentTeal,
                              ),
                              title: const Text('GitHub'),
                              subtitle: const Text('github.com/oceanxplain'),
                              dense: true,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {},
                          icon: const Icon(Icons.feedback),
                          label: Text(lang.submitFeedback),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryBlue,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppTheme.border),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.info,
                              color: AppTheme.mutedForeground,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              lang.t('Version 1.0.0', 'Version 1.0.0'),
                              style: TextStyle(color: AppTheme.mutedForeground),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          // Footer Note
          Center(
            child: Text(
              lang.t(
                'OceanXplain - Marine AI Platform for Research',
                'OceanXplain - Plateforme IA Marine pour la Recherche',
              ),
              style: TextStyle(color: AppTheme.mutedForeground, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccordionItem(String title, IconData icon, List<String> items) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        border: Border.all(color: AppTheme.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: Icon(icon, color: AppTheme.primaryBlue, size: 20),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: items.map((item) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Icon(
                          Icons.circle,
                          size: 4,
                          color: AppTheme.mutedForeground,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.foregroundText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
