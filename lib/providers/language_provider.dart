import 'package:flutter/material.dart';

class LanguageProvider extends ChangeNotifier {
  Locale _currentLocale = const Locale('en');

  Locale get currentLocale => _currentLocale;
  String get currentLanguageCode => _currentLocale.languageCode;
  bool get isFrench => _currentLocale.languageCode == 'fr';

  void toggleLanguage() {
    _currentLocale = isFrench ? const Locale('en') : const Locale('fr');
    notifyListeners();
  }

  void setLanguage(String code) {
    if (code == 'en' || code == 'fr') {
      _currentLocale = Locale(code);
      notifyListeners();
    }
  }

  String t(String en, String fr) => isFrench ? fr : en;

  // ─────────────────────────────────────────────
  // SIDEBAR
  // ─────────────────────────────────────────────
  String get navDashboard => t('Dashboard', 'Tableau de bord');
  String get navDatasetManagement =>
      t('Dataset Management', 'Gestion des données');
  String get navDatasetLibrary =>
      t('Dataset Library', 'Bibliothèque de données');
  String get navModelLibrary => t('Model Library', 'Bibliothèque de modèles');
  String get navVisualization => t('Visualization', 'Visualisation');
  String get navDataPreprocessing => t('Data Preprocessing', 'Prétraitement');
  String get navModelTraining => t('Model Training', 'Entraînement');
  String get navExplainability =>
      t('Explainability (XAI)', 'Explicabilité (XAI)');
  String get navMap => t('Geospatial Map', 'Carte géospatiale');
  String get navExportReports => t('Export & Reports', 'Export & Rapports');
  String get navHelp => t('Help & Tutorials', 'Aide & Tutoriels');
  String get logout => t('Logout', 'Déconnexion');

  // ─────────────────────────────────────────────
  // LOGIN PAGE
  // ─────────────────────────────────────────────
  String get signIn => t('Sign In', 'Se connecter');
  String get signUp => t('Sign Up', "S'inscrire");
  String get createAccount => t('Create Account', 'Créer un compte');
  String get fullName => t('Full Name', 'Nom complet');
  String get institution => t('Institution', 'Institution');
  String get researchArea => t('Research Area', 'Domaine de recherche');
  String get email => t('Email', 'E-mail');
  String get password => t('Password', 'Mot de passe');
  String get required => t('Required', 'Requis');
  String get marinePlatform => t('Marine AI Platform', "Plateforme IA Marine");

  // ─────────────────────────────────────────────
  // DASHBOARD
  // ─────────────────────────────────────────────
  String get welcomeBack => t('Welcome back', 'Bon retour');
  String get dashboardSubtitle => t(
    "Here's what's happening with your research",
    'Voici ce qui se passe avec votre recherche',
  );
  String get myDatasets => t('My Datasets', 'Mes jeux de données');
  String get trainedModels => t('Trained Models', 'Modèles entraînés');
  String get publicDatasets => t('Public Datasets', 'Données publiques');
  String get communityShares =>
      t('Community Shares', 'Partages communautaires');
  String get recentActivity => t('Recent Activity', 'Activité récente');
  String get noActivityYet => t(
    'No activity yet. Upload your first dataset to get started!',
    "Pas encore d'activité. Importez votre premier jeu de données !",
  );
  String get publicDatasetsTitle =>
      t('Public Datasets', 'Jeux de données publics');
  String get publicModels => t('Public Models', 'Modèles publics');
  String get viewAll => t('View All →', 'Voir tout →');
  String get shared => t('shared', 'partagés');

  // ─────────────────────────────────────────────
  // DATASET MANAGEMENT
  // ─────────────────────────────────────────────
  String get datasetManagement =>
      t('Dataset Management', 'Gestion des données');
  String get datasetManagementSub => t(
    'Upload and configure your datasets',
    'Importez et configurez vos jeux de données',
  );
  String get selectLocalFile =>
      t('Select local file', 'Sélectionner un fichier');
  String get importFromUrl => t('Import from URL', "Importer depuis une URL");
  String get csvExcelJson => t('CSV, Excel, JSON', 'CSV, Excel, JSON');
  String get enterDirectUrl =>
      t('Enter a direct file URL', 'Entrez une URL directe');
  String get dataPreview => t('Data Preview', 'Aperçu des données');
  String get firstRows => t('First', 'Premières');
  String get rows => t('rows', 'lignes');
  String get configuration => t('Configuration', 'Configuration');
  String get datasetName => t('Dataset Name *', 'Nom du jeu de données *');
  String get datasetNameHint =>
      t('e.g. Atlantic Survey 2024', 'ex. Enquête Atlantique 2024');
  String get descriptionLabel => t('Description', 'Description');
  String get descriptionHint =>
      t('Describe your dataset...', 'Décrivez votre jeu de données...');
  String get makePublic => t('Make Public', 'Rendre public');
  String get visibleCommunity => t(
    'Visible in Community Library',
    'Visible dans la bibliothèque communautaire',
  );
  String get saveDataset => t('Save Dataset', 'Enregistrer');
  String get saved => t('Saved!', 'Enregistré !');
  String get uploadAnother => t('Upload another', 'Importer un autre');
  String get savedSuccessfully =>
      t('saved successfully!', 'enregistré avec succès !');
  String get savedPublicNote => t(
    'Visible in the Community tab of Dataset Library.',
    'Visible dans l\'onglet Communauté de la bibliothèque.',
  );
  String get savedPrivateNote => t(
    'Saved as private — visible only to you.',
    'Enregistré en privé — visible uniquement par vous.',
  );
  String get yourDatasets => t('Your Datasets', 'Vos jeux de données');
  String get savedCount => t('saved', 'enregistrés');
  String get deleteDataset =>
      t('Delete Dataset', 'Supprimer le jeu de données');
  String get deleteConfirm => t(
    'Are you sure you want to delete',
    'Êtes-vous sûr de vouloir supprimer',
  );
  String get cannotBeUndone =>
      t('This cannot be undone.', 'Cette action est irréversible.');
  String get cancel => t('Cancel', 'Annuler');
  String get delete => t('Delete', 'Supprimer');
  String get select => t('Select', 'Sélectionner');
  String get selected => t('✓ Selected', '✓ Sélectionné');
  String get publicBadge => t('Public', 'Public');
  String get privateBadge => t('Private', 'Privé');
  String get targetVariableTitle =>
      t('Target Variable Selection', 'Sélection de la variable cible');
  String get targetVariableSub => t(
    'Select the variable you want to predict',
    'Sélectionnez la variable à prédire',
  );
  String get targetVariableLabel => t('Target Variable', 'Variable cible');
  String get selectedTarget => t('Selected Target', 'Cible sélectionnée');
  String get detectedType => t('Detected Type', 'Type détecté');
  String get taskType => t('Task Type', 'Type de tâche');
  String get taskTypeSub =>
      t('Configure task type detection', 'Configurer la détection du type');
  String get autoDetect => t('Auto-Detect Task Type', 'Détection automatique');
  String get autoDetectSub => t(
    'Automatically determine based on target variable',
    'Déterminer automatiquement selon la variable cible',
  );
  String get manualSelection =>
      t('Manual Task Type Selection', 'Sélection manuelle du type');
  String get classification => t('Classification', 'Classification');
  String get classificationSub => t(
    'Species identification, presence/absence',
    'Identification d\'espèces, présence/absence',
  );
  String get regression => t('Regression', 'Régression');
  String get regressionSub => t(
    'Abundance prediction, diversity indices',
    'Prédiction d\'abondance, indices de diversité',
  );
  String get variableTypes => t('Variable Types', 'Types de variables');
  String get variableTypesSub =>
      t('Automatically detected types', 'Types détectés automatiquement');
  String get target => t('Target', 'Cible');
  String get datasetLoadedTitle =>
      t('Dataset successfully loaded!', 'Jeu de données chargé avec succès !');
  String get variables => t('variables', 'variables');
  String get across => t('across', 'sur');
  String get detected => t('detected.', 'détectées.');

  // ─────────────────────────────────────────────
  // DATASET LIBRARY
  // ─────────────────────────────────────────────
  String get datasetLibrary => t('Dataset Library', 'Bibliothèque de données');
  String get datasetLibrarySub => t(
    'Manage your datasets and browse the community library',
    'Gérez vos données et parcourez la bibliothèque communautaire',
  );
  String get myDatasetsTab => t('My Datasets', 'Mes données');
  String get communityTab => t('Community', 'Communauté');
  String get searchMyDatasets =>
      t('Search your datasets...', 'Rechercher vos données...');
  String get searchCommunity =>
      t('Search community datasets...', 'Rechercher dans la communauté...');
  String get allTasks => t('All Tasks', 'Toutes les tâches');
  String get noMyDatasets => t('No datasets yet', 'Aucun jeu de données');
  String get noMyDatasetsSub => t(
    'Upload your first dataset in Dataset Management\nto see it here.',
    'Importez votre premier jeu de données dans\nGestion des données pour le voir ici.',
  );
  String get noCommunityDatasets =>
      t('No community datasets yet', 'Aucune donnée communautaire');
  String get noCommunityDatasetsSub => t(
    'Datasets saved as public by other researchers\nwill appear here.',
    'Les données publiques des autres chercheurs\napparaîtront ici.',
  );
  String get noResults => t('No results', 'Aucun résultat');
  String get noResultsSub => t(
    'No datasets match your search.',
    'Aucune donnée ne correspond à votre recherche.',
  );

  // ─────────────────────────────────────────────
  // MODEL LIBRARY
  // ─────────────────────────────────────────────
  String get modelLibrary => t('Model Library', 'Bibliothèque de modèles');
  String get modelLibrarySub => t(
    'Browse and use trained models shared by the community',
    'Parcourez et utilisez des modèles partagés par la communauté',
  );
  String get searchModels => t('Search models...', 'Rechercher des modèles...');
  String get filters => t('Filters', 'Filtres');
  String get algorithm => t('Algorithm', 'Algorithme');
  String get accuracyRange => t('Accuracy Range', "Plage de précision");
  String get clearFilters => t('Clear Filters', 'Effacer les filtres');
  String get highestAccuracy =>
      t('Highest Accuracy', 'Précision la plus haute');
  String get lowestAccuracy => t('Lowest Accuracy', 'Précision la plus basse');
  String get useModel => t('Use Model', 'Utiliser le modèle');

  // ─────────────────────────────────────────────
  // VISUALIZATION
  // ─────────────────────────────────────────────
  String get visualization => t('Visualization', 'Visualisation');
  String get visualizationSub => t(
    'Explore your data through interactive visualizations',
    'Explorez vos données via des visualisations interactives',
  );
  String get histogram => t('Histogram', 'Histogramme');
  String get scatterPlot => t('Scatter Plot', 'Nuage de points');
  String get correlationHeatmap =>
      t('Correlation Heatmap', 'Carte de corrélation');
  String get timeSeries => t('Time Series', 'Série temporelle');
  String get selectVariable =>
      t('Select Variable:', 'Sélectionner une variable :');
  String get statistics => t('Statistics', 'Statistiques');

  // ─────────────────────────────────────────────
  // DATA PREPROCESSING
  // ─────────────────────────────────────────────
  String get dataPreprocessing =>
      t('Data Preprocessing', 'Prétraitement des données');
  String get preprocessing => t('Preprocessing:', 'Prétraitement :');
  String get selectSteps => t(
    'Select preprocessing steps:',
    'Sélectionner les étapes de prétraitement :',
  );
  String get availableSteps => t('Available steps:', 'Étapes disponibles :');
  String get selectedSteps => t(
    'Selected steps (drag to reorder):',
    'Étapes sélectionnées (glisser pour réordonner) :',
  );
  String get previous => t('Previous', 'Précédent');
  String get next => t('Next', 'Suivant');
  String get apply => t('Apply Preprocessing', 'Appliquer le prétraitement');
  String get summary => t('Summary', 'Résumé');
  String get dataset => t('Dataset:', 'Jeu de données :');
  String get stepsToApply => t('Steps to apply:', 'Étapes à appliquer :');
  String get noneSelected => t('None selected', 'Aucune sélectionnée');

  // ─────────────────────────────────────────────
  // MODEL TRAINING
  // ─────────────────────────────────────────────
  String get modelTraining => t('Model Training', 'Entraînement du modèle');
  String get modelTrainingSub => t(
    'Train and evaluate machine learning models',
    'Entraînez et évaluez des modèles d\'apprentissage automatique',
  );
  String get modelConfiguration =>
      t('Model Configuration', 'Configuration du modèle');
  String get modelType => t('Model Type', 'Type de modèle');
  String get trainTestSplit =>
      t('Train/Test Split', 'Division entraînement/test');
  String get crossValidation =>
      t('Cross-validation Folds', 'Plis de validation croisée');
  String get trainModel => t('Train Model', 'Entraîner le modèle');
  String get training => t('Training...', 'Entraînement...');
  String get trainingResults =>
      t('Training Results', 'Résultats d\'entraînement');
  String get noModelYet => t('No model trained yet', 'Aucun modèle entraîné');
  String get configureFirst => t(
    'Configure and train a model to see results',
    'Configurez et entraînez un modèle pour voir les résultats',
  );
  String get performanceMetrics =>
      t('Performance Metrics', 'Métriques de performance');
  String get confusionMatrix => t('Confusion Matrix', 'Matrice de confusion');
  String get featureImportance =>
      t('Feature Importance', 'Importance des variables');
  String get saveModel => t('Save Model', 'Enregistrer le modèle');
  String get makeModelPublic =>
      t('Make model public', 'Rendre le modèle public');

  // ─────────────────────────────────────────────
  // EXPLAINABILITY
  // ─────────────────────────────────────────────
  String get explainability => t('Explainability (XAI)', 'Explicabilité (XAI)');
  String get explainabilitySub => t(
    'Understand model predictions using Explainable AI techniques',
    'Comprendre les prédictions du modèle grâce aux techniques XAI',
  );
  String get globalExplanation =>
      t('Global Explanation', 'Explication globale');
  String get dependencePlot => t('Dependence Plot', 'Graphe de dépendance');
  String get localExplanation => t('Local Explanation', 'Explication locale');
  String get selectObservation =>
      t('Select Observation:', 'Sélectionner une observation :');
  String get featureContributions =>
      t('Feature Contributions', 'Contributions des variables');
  String get interpretation => t('Interpretation:', 'Interprétation :');

  // ─────────────────────────────────────────────
  // MAP
  // ─────────────────────────────────────────────
  String get geospatialMap => t('Geospatial Map', 'Carte géospatiale');
  String get geospatialMapSub => t(
    'Visualize sampling locations and biodiversity patterns',
    'Visualisez les sites d\'échantillonnage et la biodiversité',
  );
  String get species => t('Species', 'Espèces');
  String get abundanceRange => t('Abundance Range', "Plage d'abondance");
  String get mapLayers => t('Map Layers', 'Couches de la carte');
  String get samplePoints => t('Sample Points', "Points d'échantillonnage");
  String get heatmap => t('Heatmap', 'Carte thermique');
  String get abundance => t('Abundance', 'Abondance');
  String get exportMap => t('Export Map', 'Exporter la carte');

  // ─────────────────────────────────────────────
  // EXPORT & REPORTS
  // ─────────────────────────────────────────────
  String get exportReports => t('Export & Reports', 'Export & Rapports');
  String get exportReportsSub => t(
    'Generate comprehensive analysis reports',
    "Générez des rapports d'analyse complets",
  );
  String get reportPreview => t('Report Preview', 'Aperçu du rapport');
  String get exportOptions => t('Export Options', "Options d'export");
  String get exportFormat => t('Export Format', "Format d'export");
  String get paperSize => t('Paper Size', 'Taille du papier');
  String get includeCode => t('Include Code', 'Inclure le code');
  String get includeSections => t('Include Sections', 'Sections à inclure');
  String get exportReport => t('Export Report', 'Exporter le rapport');
  String get exportModel => t('Export Trained Model', 'Exporter le modèle');
  String get exportResults =>
      t('Export Results (CSV)', 'Exporter les résultats (CSV)');
  String get exportVisualizations =>
      t('Export Visualizations', 'Exporter les visualisations');
  String get exportXai =>
      t('Export XAI Explanations', 'Exporter les explications XAI');

  // ─────────────────────────────────────────────
  // HELP
  // ─────────────────────────────────────────────
  String get helpTutorials => t('Help & Tutorials', 'Aide & Tutoriels');
  String get helpSub => t(
    'Guides, tutorials, and documentation to help you get started',
    'Guides, tutoriels et documentation pour bien démarrer',
  );
  String get quickStartGuide =>
      t('Quick Start Guide', 'Guide de démarrage rapide');
  String get quickStartSub => t(
    'Follow these 6 steps to complete your first analysis',
    'Suivez ces 6 étapes pour réaliser votre première analyse',
  );
  String get videoTutorials => t('Video Tutorials', 'Tutoriels vidéo');
  String get documentation => t('Documentation', 'Documentation');
  String get contactSupport => t('Contact Support', 'Contacter le support');
  String get submitFeedback => t('Submit Feedback', 'Envoyer un retour');
  String get watch => t('Watch', 'Regarder');

  // ─────────────────────────────────────────────
  // COMMON
  // ─────────────────────────────────────────────
  String get loading => t('Loading...', 'Chargement...');
  String get error => t('Error', 'Erreur');
  String get success => t('Success', 'Succès');
  String get noDataAvailable =>
      t('No data available', 'Aucune donnée disponible');
  String get import => t('Import', 'Importer');
  String get owner => t('Owner:', 'Propriétaire :');
  String get type => t('Type:', 'Type :');
  String get features => t('features', 'variables');
  String get records => t('records', 'enregistrements');
  String get accuracy => t('Accuracy', 'Précision');
  String get trainedOn => t('Trained on:', 'Entraîné sur :');
  String get performance => t('Performance:', 'Performance :');
  String get featureRankings =>
      t('Feature Rankings', 'Classement des variables');
  String get useForPreprocessing =>
      t('Use for Preprocessing', 'Utiliser pour le prétraitement');
  String get useForExplainability =>
      t('Use for Explainability', 'Utiliser pour l\'explicabilité');
}
