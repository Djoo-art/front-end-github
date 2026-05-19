import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../providers/auth_provider.dart';
import '../providers/dataset_provider_uml.dart';
import '../providers/language_provider.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';

class ModelTrainingPage extends StatefulWidget {
  const ModelTrainingPage({super.key});

  @override
  State<ModelTrainingPage> createState() => _ModelTrainingPageState();
}

class _ModelTrainingPageState extends State<ModelTrainingPage> {
  String selectedAlgorithm = 'rf';
  String _selectedTaskType = 'classification'; // user-chosen task type
  double trainSplit = 0.7;
  bool isTraining = false;
  bool trained = false;
  int trainingProgress = 0;
  Map<String, dynamic> hyperparams = {};
  bool advancedOpen = false;
  bool saveDialogOpen = false;
  String modelName = '';
  String modelDescription = '';
  String modelVisibility = 'private';

  Map<String, double> results = {
    'accuracy': 0.0,
    'precision': 0.0,
    'recall': 0.0,
    'f1Score': 0.0,
    // 'aucRoc' is optional — only populated when backend returns it
  };

  // "classification" or "regression" — set after training, drives metric display
  String _taskType = 'classification';
  // Regression-specific scores (null when not a regression task)
  double? _regressionR2;
  double? _regressionMae;
  double? _regressionRmse;

  // Can hold either a DatasetOriginal or a DatasetPreprocesed
  dynamic selectedDataset;
  dynamic _selectedOriginalDataset; // step-1 selection
  String? _trainedModelId; // ID returned by backend after training
  bool _modelSaved = false; // true only after user explicitly saves via dialog

  final List<Map<String, dynamic>> algorithms = [
    {
      'value': 'dt',
      'label': 'Decision Tree',
      'labelFr': 'Arbre de décision',
      'description': 'Simple, interpretable tree-based model',
      'descriptionFr': 'Modèle arborescent simple et interprétable',
      'useCase':
          'Best for understanding decision rules and feature importance.',
      'useCaseFr': 'Idéal pour comprendre les règles de décision.',
    },
    {
      'value': 'rf',
      'label': 'Random Forest',
      'labelFr': 'Forêt aléatoire',
      'description': 'Ensemble method combining multiple decision trees',
      'descriptionFr': 'Méthode d\'ensemble combinant plusieurs arbres',
      'useCase':
          'Robust ensemble method, handles non-linear relationships well.',
      'useCaseFr': 'Méthode robuste, gère bien les relations non linéaires.',
    },
    {
      'value': 'gb',
      'label': 'Gradient Boosting',
      'labelFr': 'Gradient Boosting',
      'description': 'Sequential ensemble learning algorithm',
      'descriptionFr': 'Algorithme d\'apprentissage séquentiel',
      'useCase': 'High accuracy through sequential learning.',
      'useCaseFr': 'Haute précision par apprentissage séquentiel.',
    },
    {
      'value': 'xgboost',
      'label': 'XGBoost',
      'labelFr': 'XGBoost',
      'description': 'Extreme Gradient Boosting with regularization',
      'descriptionFr': 'Gradient Boosting extrême avec régularisation',
      'useCase': 'State-of-the-art performance with built-in regularization.',
      'useCaseFr': 'Performance de pointe avec régularisation intégrée.',
    },
    {
      'value': 'lightgbm',
      'label': 'LightGBM',
      'labelFr': 'LightGBM',
      'description': 'Fast gradient boosting for large datasets',
      'descriptionFr': 'Gradient boosting rapide pour grands jeux de données',
      'useCase': 'Optimized for speed and memory efficiency.',
      'useCaseFr': 'Optimisé pour la vitesse et l\'efficacité mémoire.',
    },
    {
      'value': 'catboost',
      'label': 'CatBoost',
      'labelFr': 'CatBoost',
      'description': 'Handles categorical features efficiently',
      'descriptionFr': 'Gère efficacement les variables catégorielles',
      'useCase': 'Excellent for datasets with many categorical variables.',
      'useCaseFr':
          'Excellent pour les données avec beaucoup de variables catégorielles.',
    },
    {
      'value': 'svm',
      'label': 'Support Vector Machine',
      'labelFr': 'Machine à vecteurs de support',
      'description': 'Effective for high-dimensional data',
      'descriptionFr': 'Efficace pour les données haute dimension',
      'useCase': 'Powerful for complex boundaries.',
      'useCaseFr': 'Puissant pour les frontières complexes.',
    },
    {
      'value': 'mlp',
      'label': 'Neural Network MLP',
      'labelFr': 'Réseau de neurones MLP',
      'description': 'Deep learning for complex patterns',
      'descriptionFr': 'Apprentissage profond pour des motifs complexes',
      'useCase': 'Captures complex non-linear patterns.',
      'useCaseFr': 'Capture des motifs non linéaires complexes.',
    },
  ];

  final Map<String, Map<String, dynamic>> defaultHyperparams = {
    'dt': {
      'max_depth': 10,
      'min_samples_split': 2,
      'min_samples_leaf': 1,
      'criterion': 'gini',
    },
    'rf': {
      'n_estimators': 100,
      'max_depth': 10,
      'min_samples_split': 2,
      'max_features': 'sqrt',
    },
    'gb': {
      'n_estimators': 100,
      'learning_rate': 0.1,
      'max_depth': 3,
      'subsample': 1.0,
    },
    'xgboost': {
      'n_estimators': 100,
      'learning_rate': 0.1,
      'max_depth': 6,
      'subsample': 0.8,
      'colsample_bytree':
          0.8, // was: colsample_by_tree (wrong key for XGBoost API)
    },
    'lightgbm': {
      'n_estimators': 100,
      'learning_rate': 0.1,
      'max_depth': -1,
      'num_leaves': 31,
      'feature_fraction': 0.9,
    },
    'catboost': {
      'iterations': 100,
      'learning_rate': 0.1,
      'depth': 6,
      'l2_leaf_reg': 3,
    },
    'svm': {'kernel': 'rbf', 'C': 1.0, 'degree': 3, 'gamma': 'scale'},
    'mlp': {
      'hidden_layers': 2,
      'neurons_per_layer': 100,
      'activation': 'relu',
      'learning_rate': 0.001,
      'batch_size': 32,
      'epochs': 100,
    },
  };

  @override
  void dispose() {
    // If the user navigates away without saving, remove the orphan backend model
    _discardUnsavedModel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _resetHyperparams();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final datasetProvider = Provider.of<DatasetProviderUML>(
        context,
        listen: false,
      );
      if (datasetProvider.preprocessedDatasets.isNotEmpty) {
        final ds = datasetProvider.preprocessedDatasets.last;
        // Find the parent original dataset by sourceDatasetId (reliable),
        // falling back to name-prefix match for legacy records.
        final originals = datasetProvider.originalDatasets;
        dynamic parentOriginal;
        try {
          final srcId = ds.sourceDatasetId.toString();
          if (srcId.isNotEmpty) {
            parentOriginal = originals.firstWhere(
              (o) => o.id.toString() == srcId,
            );
          } else {
            // Legacy fallback: name-prefix match
            final dsNameLower = ds.name.toString().toLowerCase();
            parentOriginal = originals.firstWhere(
              (o) => dsNameLower.startsWith(o.name.toString().toLowerCase()),
            );
          }
        } catch (_) {
          parentOriginal = originals.isNotEmpty ? originals.first : null;
        }
        setState(() {
          _selectedOriginalDataset = parentOriginal;
          selectedDataset = ds;
          _selectedTaskType = _taskTypeFromDataset(ds);
        });
      } else if (datasetProvider.originalDatasets.isNotEmpty) {
        final ds = datasetProvider.originalDatasets.first;
        setState(() {
          _selectedOriginalDataset = ds;
          selectedDataset = null;
          _selectedTaskType = _taskTypeFromDataset(ds);
        });
      }
    });
  }

  String _taskTypeFromDataset(dynamic ds) {
    try {
      final t = (ds.taskType as String?)?.toLowerCase() ?? 'classification';
      return t == 'regression' ? 'regression' : 'classification';
    } catch (_) {
      return 'classification';
    }
  }

  /// Returns preprocessed datasets that belong to [original].
  /// Matches by sourceDatasetId first (reliable), then falls back to
  /// name-prefix matching for datasets saved before sourceDatasetId was set.
  List<dynamic> _preprocessedFor(
    dynamic original,
    List<dynamic> allPreprocessed,
  ) {
    if (original == null) return [];
    final originalId = original.id.toString();
    final originName = original.name.toString().toLowerCase();
    return allPreprocessed.where((p) {
      // Primary: match by sourceDatasetId (always correct)
      final srcId = p.sourceDatasetId?.toString() ?? '';
      if (srcId.isNotEmpty && originalId.isNotEmpty) {
        return srcId == originalId;
      }
      // Fallback: name-prefix match for legacy records
      return p.name.toString().toLowerCase().startsWith(originName);
    }).toList();
  }

  void _resetHyperparams() => setState(
    () => hyperparams = Map.from(defaultHyperparams[selectedAlgorithm]!),
  );

  void _handleAlgorithmChange(String value) => setState(() {
    selectedAlgorithm = value;
    _resetHyperparams();
    trained = false;
  });

  /// Deletes the most recently trained model from the backend if the user
  /// never explicitly saved it via the Save dialog.
  Future<void> _discardUnsavedModel() async {
    if (_trainedModelId != null && !_modelSaved) {
      try {
        await ModelService.deleteModel(_trainedModelId!);
      } catch (_) {
        // Best-effort — ignore errors on discard
      }
      _trainedModelId = null;
      _modelSaved = false;
    }
  }

  void _handleHyperparameterChange(String key, dynamic value) =>
      setState(() => hyperparams[key] = value);

  Future<void> _startTraining(LanguageProvider lang) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    if (!auth.isAuthenticated) {
      _showToast(
        lang.t(
          'Please sign in to train models',
          'Veuillez vous connecter pour entraîner des modèles',
        ),
      );
      return;
    }
    if (selectedDataset == null) {
      _showToast(
        lang.t(
          'Please select a preprocessed dataset first',
          'Veuillez sélectionner un jeu de données prétraité',
        ),
      );
      return;
    }

    setState(() {
      isTraining = true;
      trainingProgress = 0;
      trained = false;
    });

    // Discard any previously trained but unsaved model before starting a new one
    await _discardUnsavedModel();

    // Animate progress bar while waiting for the backend
    final ticker = Stream.periodic(const Duration(milliseconds: 400), (i) => i)
        .take(18)
        .listen((i) {
          if (mounted) {
            setState(() => trainingProgress = ((i + 1) * 5).clamp(0, 90));
          }
        });

    try {
      // Check if API is available before attempting training
      final isApiAvailable = await ApiConfig.isApiAvailable();
      if (!isApiAvailable) {
        _showToast(
          lang.t(
            'Backend server is not accessible. Please ensure:\n'
                '1. Backend service is running\n'
                '2. Correct hostname is configured (128.0.0.1 for web, 10.0.2.2 for Android emulator)\n'
                '3. Network connection is available',
            'Le serveur backend n\'est pas accessible. Veuillez vérifier:\n'
                '1. Le service backend est en cours d\'exécution\n'
                '2. Le nom d\'hôte correct est configuré\n'
                '3. Connexion réseau disponible',
          ),
        );
        ticker.cancel();
        if (mounted) {
          setState(() {
            isTraining = false;
            trainingProgress = 0;
          });
        }
        return;
      }

      // BUG FIX: DatasetPreprocesed has no `.backendId` field.
      // The mapper sets `.path = d['id'].toString()` which is the backend UUID.
      // Using `.backendId` caused a NoSuchMethodError at runtime.
      final datasetBackendId = (selectedDataset!.path as String).trim();
      if (datasetBackendId.isEmpty) {
        _showToast(
          lang.t(
            'Dataset has no backend ID — please re-upload it.',
            "Le dataset n'a pas d'ID backend — veuillez le ré-uploader.",
          ),
        );
        setState(() {
          isTraining = false;
          trainingProgress = 0;
        });
        return;
      }

      final targetVar = selectedDataset!.targetVariable as String?;
      if (targetVar == null || targetVar.isEmpty) {
        _showToast(
          lang.t(
            'No target variable set on this dataset. Please set one first.',
            'Aucune variable cible définie. Veuillez en définir une.',
          ),
        );
        setState(() {
          isTraining = false;
          trainingProgress = 0;
        });
        return;
      }

      final response = await ModelService.trainModel(
        datasetId: datasetBackendId,
        algorithm: selectedAlgorithm,
        targetVariable: targetVar,
        trainSplit: trainSplit,
        taskType: _selectedTaskType,
        hyperparameters: hyperparams,
        featureColumns:  (selectedDataset!.features as List<String>)
                       .where((f) => f != targetVar)
                       .toList(), 
      );

      ticker.cancel();

      debugPrint('Training response: $response');

      if (!response.containsKey('metrics')) {
        throw Exception('Backend response missing metrics field: $response');
      }

      final metrics = response['metrics'] as Map<String, dynamic>;
      // model_id may be a String (UUID) or an int — normalise to String
      final rawId = response['model_id'];
      _trainedModelId = rawId?.toString();

      debugPrint('Parsed model ID: $_trainedModelId');

      // Parse real feature importance returned by backend
      // Backend may return a List<{feature, importance}> or Map<feature, importance>
      final rawFi = metrics['feature_importance'];
      List<MapEntry<String, double>> featureImportance = [];
      try {
        if (rawFi is List) {
          featureImportance = rawFi
              .where((e) => e != null && e is Map && e['importance'] != null)
              .map((e) {
                final importance = (e['importance'] as num?)?.toDouble() ?? 0.0;
                final feature = e['feature']?.toString() ?? 'unknown';
                return MapEntry<String, double>(feature, importance);
              })
              .toList();
        } else if (rawFi is Map) {
          featureImportance = (rawFi as Map<String, dynamic>).entries
              .where((e) => e.value != null && e.value is num)
              .map((e) => MapEntry(e.key, ((e.value as num).toDouble())))
              .toList();
        }
      } catch (e) {
        debugPrint('Error parsing feature importance: $e');
        featureImportance = [];
      }

      // Update provider with real feature importance
      if (mounted) {
        final datasetProvider = Provider.of<DatasetProviderUML>(
          context,
          listen: false,
        );
        datasetProvider.setFeatureImportanceFromTraining(featureImportance);
      }

      if (mounted) {
        // Normalize metric values to [0, 1].
        // The backend may return values already in percentage form (e.g. 92.5
        // instead of 0.925) — detect this and divide by 100 if needed.
        // Negative values indicate a regression metric (R²) was returned
        // instead of a classification metric — clamp and warn via assert.
        double norm(dynamic raw) {
          // Handle null values by returning 0
          if (raw == null) return 0.0;
          final v = (raw as num).toDouble();
          // If value is > 1 it was returned as a percentage — normalise it
          if (v > 1.0) return (v / 100.0).clamp(0.0, 1.0);
          // If negative (e.g. R² on bad regression) clamp to 0
          if (v < 0.0) return 0.0;
          return v;
        }

        // Read regression_metrics from the dedicated field (full float precision)
        // OR from top-level metrics if they're there
        double? regrR2, regrMae, regrRmse;

        // First check for dedicated regression_metrics sub-object
        final regrMetrics =
            metrics['regression_metrics'] as Map<String, dynamic>?;
        if (regrMetrics != null) {
          regrR2 = (regrMetrics['r2'] as num?)?.toDouble();
          regrMae = (regrMetrics['mae'] as num?)?.toDouble();
          regrRmse = (regrMetrics['rmse'] as num?)?.toDouble();
        } else {
          // Otherwise check for regression metrics at top level of metrics
          final taskType = metrics['task_type'] as String?;
          if (taskType == 'regression') {
            regrR2 = (metrics['r2'] as num?)?.toDouble();
            regrMae = (metrics['mae'] as num?)?.toDouble();
            regrRmse = (metrics['rmse'] as num?)?.toDouble();
          }
        }

        setState(() {
          _taskType = (metrics['task_type'] as String? ?? 'classification');
          _regressionR2 = regrR2;
          _regressionMae = regrMae;
          _regressionRmse = regrRmse;
          results = {
            if (metrics['accuracy'] != null)
              'accuracy': norm(metrics['accuracy']),
            if (metrics['precision'] != null)
              'precision': norm(metrics['precision']),
            if (metrics['recall'] != null) 'recall': norm(metrics['recall']),
            if (metrics['f1_score'] != null)
              'f1Score': norm(metrics['f1_score']),
            if (metrics['auc_roc'] != null) 'aucRoc': norm(metrics['auc_roc']),
          };
          trainingProgress = 100;
          isTraining = false;
          trained = true;
          _modelSaved = false; // user has not yet saved this model
        });
      }
    } on ApiException catch (e) {
      ticker.cancel();
      if (mounted) {
        setState(() {
          isTraining = false;
          trainingProgress = 0;
        });
        // Extract only the first meaningful line from the backend error
        // (the full message may contain a Python traceback with unicode chars)
        final rawMsg = e.message;
        final shortMsg = rawMsg.split('\n').first.trim();
        final userMsg = shortMsg.isNotEmpty
            ? shortMsg
            : lang.t('Training failed', 'Echec de l\'entrainement');
        _showToast(lang.t('Training failed: $userMsg', 'Échec: $userMsg'));
      }
    } catch (e) {
      ticker.cancel();
      debugPrint('Unexpected training error: $e');
      debugPrint('Error type: ${e.runtimeType}');
      if (mounted) {
        setState(() {
          isTraining = false;
          trainingProgress = 0;
        });

        // Handle connection errors specially
        final errorStr = e.toString();
        String displayMsg;

        if (errorStr.contains('SocketException') ||
            errorStr.contains('Connection refused') ||
            errorStr.contains('Failed to fetch')) {
          displayMsg = lang.t(
            'Cannot connect to backend server. Please ensure:\n'
                '1. Backend service is running on http://${ApiConfig.baseUrl}\n'
                '2. For Android emulator, use 10.0.2.2 instead of 127.0.0.1\n'
                '3. For real device, use your machine\'s LAN IP\n'
                '4. Check firewall settings',
            'Impossible de se connecter au serveur. Vérifiez:\n'
                '1. Le service backend est en cours d\'exécution\n'
                '2. Pour l\'émulateur Android, utilisez 10.0.2.2\n'
                '3. Pour un vrai device, utilisez l\'IP LAN\n'
                '4. Vérifiez les paramètres du pare-feu',
          );
        } else if (errorStr.contains('TimeoutException')) {
          displayMsg = lang.t(
            'Connection timeout. Backend is not responding. '
                'Please check if the service is running.',
            'Délai d\'attente dépassé. Le serveur backend ne répond pas.',
          );
        } else {
          displayMsg = lang.t(
            'Training error: ${errorStr.length > 100 ? '${errorStr.substring(0, 100)}...' : errorStr}',
            'Erreur d\'entrainement: $errorStr',
          );
        }

        _showToast(displayMsg);
      }
    }
  }

  void _openSaveDialog() => setState(() {
    saveDialogOpen = true;
    modelName = '';
    modelDescription = '';
    modelVisibility = 'private';
  });

  // Update the already-trained model with the user's chosen name/visibility
  Future<void> _saveModel(LanguageProvider lang) async {
    final datasetProvider = Provider.of<DatasetProviderUML>(
      context,
      listen: false,
    );

    // Check if model was properly trained and has an ID
    if (_trainedModelId == null || _trainedModelId!.isEmpty) {
      _showToast(
        lang.t(
          'Model not trained yet',
          'Le modèle n\'a pas encore été entraîné',
        ),
      );
      return;
    }

    final effectiveName = modelName.trim().isNotEmpty
        ? modelName.trim()
        : '${_algoLabel(lang)} – ${selectedDataset?.name ?? 'Model'}';

    try {
      // Update name / description / visibility on the already-saved backend model
      debugPrint('Updating model with ID: $_trainedModelId');
      await ModelService.updateModel(
        _trainedModelId!,
        name: effectiveName,
        description: modelDescription.trim().isNotEmpty
            ? modelDescription.trim()
            : null,
        isPublic: modelVisibility == 'public',
        taskType: _taskType,
        r2: _regressionR2,
        mae: _regressionMae,
        rmse: _regressionRmse,
      );

      // Mark as explicitly saved before reloading the library
      _modelSaved = true;

      // Reload provider so Model Library shows the updated entry
      debugPrint('Reloading models...');
      await datasetProvider.reloadMyModels();

      // Patch in-memory model with training metrics the backend GET may not
      // return yet (r2/mae/rmse for regression, full metrics for classification).
      if (_trainedModelId != null) {
        debugPrint('Patching model metrics...');
        datasetProvider.patchModelMetrics(
          _trainedModelId!,
          taskType: _taskType,
          r2: _regressionR2,
          mae: _regressionMae,
          rmse: _regressionRmse,
          accuracy: results['accuracy'] ?? 0.0,
          precision: results['precision'] ?? 0.0,
          recall: results['recall'] ?? 0.0,
          f1Score: results['f1Score'] ?? 0.0,
        );
      }

      if (mounted) {
        _showToast(
          lang.t(
            'Model saved to library!',
            'Modèle enregistré dans la bibliothèque !',
          ),
        );
        setState(() => saveDialogOpen = false);
      }
    } catch (e) {
      debugPrint('Error saving model: $e');
      debugPrint('Error type: ${e.runtimeType}');

      // Extract the most useful error message
      String userMsg = 'Unknown error';
      if (e is ApiException) {
        userMsg = e.message.split('\n').first; // Get first line of error
      } else if (e.toString().isNotEmpty) {
        userMsg = e.toString().split('\n').first;
      }

      // Sanitize message for toast display
      userMsg = _sanitizeToast(userMsg);

      _showToast(
        lang.t(
          'Failed to save model: $userMsg',
          'Échec de l\'enregistrement du modèle: $userMsg',
        ),
      );
    }
  }

  /// Cleans a message before passing it to fluttertoast.
  /// fluttertoast_web crashes on raw Python tracebacks because they contain
  /// unicode escape sequences, backticks, and newlines that break innerHTML.
  String _sanitizeToast(String msg) {
    // Take only the first line (before any traceback/newline)
    final firstLine = msg.split('\n').first.trim();
    // Remove characters that break HTML injection in fluttertoast_web
    final safe = firstLine
        .replaceAll(
          RegExp(r'[^\x20-\x7E\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF]'),
          '',
        )
        .replaceAll(RegExp(r'''[<>&"'`]'''), ' ')
        .trim();
    // Cap length so it fits in a toast
    return safe.length > 120 ? '${safe.substring(0, 117)}...' : safe;
  }

  void _showToast(String msg) {
    final clean = _sanitizeToast(msg);
    Fluttertoast.showToast(
      msg: clean,
      toastLength: Toast.LENGTH_SHORT,
      gravity: ToastGravity.BOTTOM,
      backgroundColor: Colors.black87,
      textColor: Colors.white,
    );
  }

  Map<String, dynamic> get _currentAlgo =>
      algorithms.firstWhere((a) => a['value'] == selectedAlgorithm);

  String _algoLabel(LanguageProvider lang) =>
      lang.isFrench ? _currentAlgo['labelFr'] : _currentAlgo['label'];
  String _algoDesc(LanguageProvider lang) => lang.isFrench
      ? _currentAlgo['descriptionFr']
      : _currentAlgo['description'];
  String _algoUseCase(LanguageProvider lang) =>
      lang.isFrench ? _currentAlgo['useCaseFr'] : _currentAlgo['useCase'];

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final lang = Provider.of<LanguageProvider>(context);

    if (!auth.isAuthenticated) return _buildGuestAlert(lang);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            lang.modelTraining,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppTheme.foregroundText,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            lang.modelTrainingSub,
            style: TextStyle(fontSize: 16, color: AppTheme.mutedForeground),
          ),
          const SizedBox(height: 32),
          _buildConfigurationCard(lang),
          const SizedBox(height: 24),
          _buildHyperparameterCard(lang),
          const SizedBox(height: 24),
          if (isTraining) _buildTrainingProgressCard(lang),
          const SizedBox(height: 24),
          if (trained) _buildMetricsCard(lang),
          const SizedBox(height: 24),
          _buildActionButtons(lang),
          if (saveDialogOpen) _buildSaveDialog(lang),
        ],
      ),
    );
  }

  // ── All the existing build methods below are UNCHANGED ──────────────────

  Widget _buildGuestAlert(LanguageProvider lang) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_outline, size: 64, color: AppTheme.mutedForeground),
            const SizedBox(height: 16),
            Text(
              lang.t('Authentication Required', 'Authentification requise'),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              lang.t(
                'Please sign in to access model training.',
                'Veuillez vous connecter pour accéder à l\'entraînement.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.mutedForeground),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConfigurationCard(LanguageProvider lang) {
    final datasetProvider = Provider.of<DatasetProviderUML>(context);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            lang.t('Training Configuration', 'Configuration d\'entraînement'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          // ── Step 1: Original dataset ────────────────────────────────────
          Text(
            lang.t('Original Dataset', 'Jeu de données original'),
            style: const TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 13,
              color: Color(0xFF0C4A6E),
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<dynamic>(
            initialValue: (() {
              if (_selectedOriginalDataset == null) return null;
              return datasetProvider.originalDatasets.any(
                    (d) => d == _selectedOriginalDataset,
                  )
                  ? _selectedOriginalDataset
                  : null;
            })(),
            isExpanded: true,
            decoration: InputDecoration(
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: AppTheme.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: AppTheme.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(
                  color: Color(0xFF0369A1),
                  width: 1.5,
                ),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              prefixIcon: const Icon(
                Icons.storage_rounded,
                size: 18,
                color: Color(0xFF0369A1),
              ),
            ),
            hint: Text(
              lang.t(
                'Select an original dataset',
                'Sélectionner un dataset original',
              ),
            ),
            items: datasetProvider.originalDatasets.map((ds) {
              return DropdownMenuItem<dynamic>(
                value: ds,
                child: Text(
                  ds.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14),
                ),
              );
            }).toList(),
            onChanged: (ds) {
              if (ds == null) return;
              setState(() {
                _selectedOriginalDataset = ds;
                selectedDataset = null; // reset step 2
                trained = false;
              });
            },
          ),
          const SizedBox(height: 16),

          // ── Step 2: Preprocessed version ────────────────────────────────
          Builder(
            builder: (context) {
              final filtered = _preprocessedFor(
                _selectedOriginalDataset,
                datasetProvider.preprocessedDatasets,
              );
              final hasOriginal = _selectedOriginalDataset != null;
              final hasVersions = filtered.isNotEmpty;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        lang.t('Preprocessed Version', 'Version prétraitée'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 13,
                          color: Color(0xFF0C4A6E),
                        ),
                      ),
                      if (hasOriginal && hasVersions) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF14B8A6).withOpacity(0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${filtered.length} ${lang.t('version(s)', 'version(s)')}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF14B8A6),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (!hasOriginal)
                    // Placeholder when no original selected
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F9FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFBAE6FD)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.arrow_upward_rounded,
                            size: 14,
                            color: Color(0xFF0E7490),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            lang.t(
                              'Select an original dataset first',
                              'Sélectionnez d\'abord un dataset original',
                            ),
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF0E7490),
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (!hasVersions)
                    // No preprocessed versions for this original
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFCD34D)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.warning_amber_rounded,
                            size: 16,
                            color: Color(0xFFF59E0B),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              lang.t(
                                'No preprocessed versions found. Please preprocess this dataset first.',
                                'Aucune version prétraitée. Veuillez d\'abord prétraiter ce dataset.',
                              ),
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    DropdownButtonFormField<dynamic>(
                      initialValue: (() {
                        if (selectedDataset == null) return null;
                        return filtered.any((d) => d == selectedDataset)
                            ? selectedDataset
                            : null;
                      })(),
                      isExpanded: true,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xFF14B8A6),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xFF14B8A6),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xFF14B8A6),
                            width: 1.5,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        prefixIcon: const Icon(
                          Icons.auto_fix_high,
                          size: 18,
                          color: Color(0xFF14B8A6),
                        ),
                      ),
                      hint: Text(
                        lang.t(
                          'Select a preprocessed version',
                          'Choisir une version prétraitée',
                        ),
                      ),
                      items: filtered.map((ds) {
                        final rowCount = ds.rowCount ?? '?';
                        final featureCount =
                            (ds.features as List?)?.length ?? '?';
                        return DropdownMenuItem<dynamic>(
                          value: ds,
                          child: Text(
                            '${ds.name}  ($rowCount rows · $featureCount features)',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF0C4A6E),
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (ds) {
                        if (ds == null) return;
                        setState(() {
                          selectedDataset = ds;
                          _selectedTaskType = _taskTypeFromDataset(ds);
                          trained = false;
                        });
                      },
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          // ── Algorithm dropdown ──────────────────────────────────────────
          Text(
            lang.t('ML Algorithm', 'Algorithme ML'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Color(0xFF0C4A6E),
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: selectedAlgorithm,
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: AppTheme.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: AppTheme.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(
                  color: Color(0xFF0369A1),
                  width: 1.5,
                ),
              ),
            ),
            items: algorithms.map((algo) {
              return DropdownMenuItem<String>(
                value: algo['value'] as String,
                child: Text(
                  lang.isFrench
                      ? algo['labelFr'] as String
                      : algo['label'] as String,
                  style: const TextStyle(fontSize: 14),
                ),
              );
            }).toList(),
            onChanged: (v) {
              if (v != null) _handleAlgorithmChange(v);
            },
          ),
          const SizedBox(height: 12),
          // ── Algorithm info panel ────────────────────────────────────────
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Container(
              key: ValueKey(selectedAlgorithm),
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F9FF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFBAE6FD)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _algoLabel(lang),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0C4A6E),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _algoDesc(lang),
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF0E7490),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('💡 ', style: TextStyle(fontSize: 12)),
                      Expanded(
                        child: Text(
                          _algoUseCase(lang),
                          style: const TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            color: Color(0xFF0E7490),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SizedBox(height: 16),
          // Task-type explainer panel
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lang.t('Task Type Guide', 'Guide du type de tâche'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0369A1).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        lang.t('Regression', 'Régression'),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0369A1),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        lang.t(
                          'Predict a continuous value — e.g. phytoplankton biomass.',
                          'Prédire une valeur continue — ex : biomasse phytoplanctonique.',
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        lang.t('Classification', 'Classification'),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0D9488),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        lang.t(
                          'Predict a class or category — e.g. low / medium / high.',
                          'Prédire une classe/catégorie — ex : faible / moyen / élevé.',
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          // ── Train / Test split ──────────────────────────────────────────
          Text(
            lang.t('Split Ratio', 'Ratio Train/Test'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Color(0xFF0C4A6E),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Train: ${(trainSplit * 100).round()}%',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF0C4A6E),
                ),
              ),
              Text(
                'Test: ${((1 - trainSplit) * 100).round()}%',
                style: const TextStyle(fontSize: 13, color: Color(0xFF0E7490)),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: const Color(0xFF06B6D4),
              inactiveTrackColor: const Color(0xFFBAE6FD),
              thumbColor: const Color(0xFF0369A1),
              overlayColor: const Color(0xFF0369A1).withOpacity(0.12),
            ),
            child: Slider(
              value: trainSplit,
              min: 0.5,
              max: 0.9,
              divisions: 8,
              onChanged: (v) => setState(() => trainSplit = v),
            ),
          ),
          const SizedBox(height: 20),
          // ── Task Type (read-only, from dataset) ────────────────────────
          Row(
            children: [
              Text(
                lang.t('Task Type', 'Type de tâche'),
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _selectedTaskType == 'regression'
                      ? AppTheme.accentTeal.withOpacity(0.1)
                      : AppTheme.primaryBlue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _selectedTaskType == 'regression'
                        ? AppTheme.accentTeal
                        : AppTheme.primaryBlue,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _selectedTaskType == 'regression'
                          ? Icons.show_chart
                          : Icons.category_outlined,
                      size: 14,
                      color: _selectedTaskType == 'regression'
                          ? AppTheme.accentTeal
                          : AppTheme.primaryBlue,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _selectedTaskType == 'regression'
                          ? lang.t('Regression', 'Régression')
                          : lang.t('Classification', 'Classification'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _selectedTaskType == 'regression'
                            ? AppTheme.accentTeal
                            : AppTheme.primaryBlue,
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

  // ── Hyperparameter definitions ─────────────────────────────────────────────
  // Returns basic params (always shown) for the selected algorithm.
  List<_ParamDef> get _basicParams {
    switch (selectedAlgorithm) {
      case 'dt':
        return [
          _ParamDef('max_depth', 'Max Depth', _ParamType.number),
          _ParamDef(
            'min_samples_split',
            'Min Samples Split',
            _ParamType.number,
          ),
        ];
      case 'rf':
        return [
          _ParamDef('n_estimators', 'Number of Trees', _ParamType.number),
          _ParamDef('max_depth', 'Max Depth', _ParamType.number),
        ];
      case 'gb':
        return [
          _ParamDef('n_estimators', 'Number of Trees', _ParamType.number),
          _ParamDef('learning_rate', 'Learning Rate', _ParamType.number),
        ];
      case 'xgboost':
        return [
          _ParamDef('n_estimators', 'Number of Estimators', _ParamType.number),
          _ParamDef('learning_rate', 'Learning Rate', _ParamType.number),
        ];
      case 'lightgbm':
        return [
          _ParamDef('n_estimators', 'Number of Estimators', _ParamType.number),
          _ParamDef('learning_rate', 'Learning Rate', _ParamType.number),
        ];
      case 'catboost':
        return [
          _ParamDef('iterations', 'Iterations', _ParamType.number),
          _ParamDef('learning_rate', 'Learning Rate', _ParamType.number),
        ];
      case 'svm':
        return [
          _ParamDef(
            'kernel',
            'Kernel',
            _ParamType.select,
            options: ['linear', 'rbf', 'poly'],
          ),
          _ParamDef('C', 'C (Regularization)', _ParamType.number),
        ];
      case 'mlp':
        return [
          _ParamDef('hidden_layers', 'Hidden Layers', _ParamType.number),
          _ParamDef(
            'neurons_per_layer',
            'Neurons per Layer',
            _ParamType.number,
          ),
        ];
      default:
        return [];
    }
  }

  // Returns advanced params (inside collapsible) for the selected algorithm.
  List<_ParamDef> get _advancedParams {
    switch (selectedAlgorithm) {
      case 'dt':
        return [
          _ParamDef('min_samples_leaf', 'Min Samples Leaf', _ParamType.number),
          _ParamDef(
            'criterion',
            'Criterion',
            _ParamType.select,
            options: ['gini', 'entropy'],
          ),
        ];
      case 'rf':
        return [
          _ParamDef(
            'min_samples_split',
            'Min Samples Split',
            _ParamType.number,
          ),
          _ParamDef(
            'max_features',
            'Max Features',
            _ParamType.select,
            options: ['sqrt', 'log2', 'auto'],
          ),
        ];
      case 'gb':
        return [
          _ParamDef('max_depth', 'Max Depth', _ParamType.number),
          _ParamDef('subsample', 'Subsample', _ParamType.number),
        ];
      case 'xgboost':
        return [
          _ParamDef('max_depth', 'Max Depth', _ParamType.number),
          _ParamDef('subsample', 'Subsample', _ParamType.number),
          _ParamDef(
            'colsample_bytree', // was: colsample_by_tree
            'Colsample by Tree',
            _ParamType.number,
          ),
        ];
      case 'lightgbm':
        return [
          _ParamDef('max_depth', 'Max Depth', _ParamType.number),
          _ParamDef('num_leaves', 'Num Leaves', _ParamType.number),
          _ParamDef('feature_fraction', 'Feature Fraction', _ParamType.number),
        ];
      case 'catboost':
        return [
          _ParamDef('depth', 'Depth', _ParamType.number),
          _ParamDef('l2_leaf_reg', 'L2 Leaf Reg', _ParamType.number),
        ];
      case 'svm':
        return [
          _ParamDef(
            'gamma',
            'Gamma',
            _ParamType.select,
            options: ['scale', 'auto'],
          ),
        ];
      case 'mlp':
        return [
          _ParamDef(
            'activation',
            'Activation',
            _ParamType.select,
            options: ['relu', 'tanh', 'sigmoid'],
          ),
          _ParamDef('learning_rate', 'Learning Rate', _ParamType.number),
          _ParamDef('batch_size', 'Batch Size', _ParamType.number),
          _ParamDef('epochs', 'Epochs', _ParamType.number),
        ];
      default:
        return [];
    }
  }

  static const Map<String, String> _paramTooltips = {
    'max_depth':
        'Maximum depth of the tree. Deeper trees can model more complex patterns but may overfit.',
    'n_estimators':
        'Number of trees in the forest/ensemble. More trees generally improve performance but increase computation time.',
    'learning_rate':
        'Step size at each iteration. Smaller values require more estimators but can improve accuracy.',
    'min_samples_split':
        'Minimum number of samples required to split an internal node.',
    'min_samples_leaf':
        'Minimum number of samples required to be at a leaf node.',
    'criterion':
        'Function to measure the quality of a split (gini or entropy).',
    'max_features':
        'Number of features to consider when looking for the best split.',
    'subsample':
        'Fraction of samples used for fitting individual base learners.',
    'colsample_bytree':
        'Fraction of features to be randomly sampled for each tree.',
    'num_leaves':
        'Maximum number of leaves in one tree. Controls model complexity.',
    'feature_fraction': 'Fraction of features to be used in each iteration.',
    'iterations':
        'Number of boosting iterations. Equivalent to number of trees.',
    'depth': 'Depth of the tree. CatBoost uses symmetric trees.',
    'l2_leaf_reg':
        'L2 regularization coefficient. Higher values prevent overfitting.',
    'kernel':
        'Kernel type to be used (linear, rbf, poly). RBF is good for non-linear data.',
    'C': 'Regularization parameter. Larger C means less regularization.',
    'gamma':
        'Kernel coefficient. Higher values make the decision boundary more complex.',
    'degree':
        'Degree of the polynomial kernel function (only for poly kernel).',
    'hidden_layers': 'Number of hidden layers in the neural network.',
    'neurons_per_layer': 'Number of neurons in each hidden layer.',
    'activation': 'Activation function for hidden layers.',
    'batch_size': 'Number of samples per gradient update.',
    'epochs': 'Number of complete passes through the training dataset.',
  };

  Widget _buildParamWidget(_ParamDef def) {
    final value = hyperparams[def.key];
    final tooltip = _paramTooltips[def.key] ?? '';

    final label = Row(
      children: [
        Expanded(
          child: Text(
            def.label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Color(0xFF0C4A6E),
            ),
          ),
        ),
        Tooltip(
          message: tooltip,
          decoration: BoxDecoration(
            color: const Color(0xFF0C4A6E),
            borderRadius: BorderRadius.circular(6),
          ),
          textStyle: const TextStyle(fontSize: 12, color: Colors.white),
          preferBelow: false,
          child: const Icon(
            Icons.help_outline,
            size: 16,
            color: Color(0xFF0E7490),
          ),
        ),
      ],
    );

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: Color(0xFFBAE6FD)),
    );

    if (def.type == _ParamType.select && def.options != null) {
      final currentVal = value?.toString() ?? def.options!.first;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          label,
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: def.options!.contains(currentVal)
                ? currentVal
                : def.options!.first,
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              border: inputBorder,
              enabledBorder: inputBorder,
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(
                  color: Color(0xFF0369A1),
                  width: 1.5,
                ),
              ),
              isDense: true,
            ),
            items: def.options!
                .map((o) => DropdownMenuItem(value: o, child: Text(o)))
                .toList(),
            onChanged: (v) {
              if (v != null) _handleHyperparameterChange(def.key, v);
            },
          ),
        ],
      );
    } else {
      // number input
      final isInt = value is int;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          label,
          const SizedBox(height: 6),
          TextFormField(
            key: ValueKey('${selectedAlgorithm}_${def.key}'),
            initialValue: value?.toString() ?? '',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              border: inputBorder,
              enabledBorder: inputBorder,
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(
                  color: Color(0xFF0369A1),
                  width: 1.5,
                ),
              ),
              isDense: true,
            ),
            onChanged: (v) {
              final parsed = num.tryParse(v);
              if (parsed != null) {
                // Guard: these params must be strictly positive
                const positiveOnlyKeys = {
                  'learning_rate',
                  'C',
                  'l2_leaf_reg',
                  'feature_fraction',
                  'subsample',
                  'colsample_bytree',
                };
                if (positiveOnlyKeys.contains(def.key) && parsed <= 0) return;
                _handleHyperparameterChange(
                  def.key,
                  isInt ? parsed.toInt() : parsed.toDouble(),
                );
              }
            },
          ),
        ],
      );
    }
  }

  Widget _buildHyperparameterCard(LanguageProvider lang) {
    final algoName = _algoLabel(lang);
    final basic = _basicParams;
    final advanced = _advancedParams;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBAE6FD)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Card header ────────────────────────────────────────────────
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lang.t(
                        'Hyperparameter Tuning',
                        'Réglage des Hyperparamètres',
                      ),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0C4A6E),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      lang.t(
                        'Fine-tune $algoName parameters',
                        'Affiner les paramètres de $algoName',
                      ),
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF0E7490),
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: _resetHyperparams,
                icon: const Icon(Icons.restart_alt, size: 16),
                label: Text(
                  lang.t('Reset to Default', 'Réinitialiser'),
                  style: const TextStyle(fontSize: 13),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0369A1),
                  side: const BorderSide(color: Color(0xFFBAE6FD)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── Basic Parameters ───────────────────────────────────────────
          Text(
            lang.t('Basic Parameters', 'Paramètres de Base'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF0C4A6E),
            ),
          ),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: LayoutBuilder(
              key: ValueKey(selectedAlgorithm),
              builder: (context, constraints) {
                final twoCol = constraints.maxWidth >= 420;
                if (twoCol) {
                  // 2-column grid
                  final rows = <Widget>[];
                  for (int i = 0; i < basic.length; i += 2) {
                    rows.add(
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _buildParamWidget(basic[i])),
                          if (i + 1 < basic.length) ...[
                            const SizedBox(width: 16),
                            Expanded(child: _buildParamWidget(basic[i + 1])),
                          ] else
                            const Spacer(),
                        ],
                      ),
                    );
                    if (i + 2 < basic.length) {
                      rows.add(const SizedBox(height: 16));
                    }
                  }
                  return Column(children: rows);
                } else {
                  return Column(
                    children: basic
                        .map(
                          (p) => Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: _buildParamWidget(p),
                          ),
                        )
                        .toList(),
                  );
                }
              },
            ),
          ),

          // ── Advanced Settings (collapsible) ────────────────────────────
          if (advanced.isNotEmpty) ...[
            const SizedBox(height: 20),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFBAE6FD)),
              ),
              child: Theme(
                data: Theme.of(
                  context,
                ).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  initiallyExpanded: advancedOpen,
                  onExpansionChanged: (v) => setState(() => advancedOpen = v),
                  tilePadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  title: Row(
                    children: [
                      Text(
                        lang.t('Advanced Settings', 'Paramètres Avancés'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF0C4A6E),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0F2FE),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          lang.t('Expert', 'Expert'),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF0369A1),
                          ),
                        ),
                      ),
                    ],
                  ),
                  iconColor: const Color(0xFF0369A1),
                  collapsedIconColor: const Color(0xFF0369A1),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Expert warning banner
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFFCD34D),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 16,
                                  color: Color(0xFFF59E0B),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    lang.t(
                                      'Advanced parameters require expert knowledge. Modifying these may significantly impact model performance.',
                                      'Ces paramètres nécessitent une expertise avancée. Les modifier peut affecter significativement les performances.',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF92400E),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Advanced param grid
                          LayoutBuilder(
                            builder: (ctx, cons) {
                              final twoCol = cons.maxWidth >= 380;
                              if (twoCol) {
                                final rows = <Widget>[];
                                for (int i = 0; i < advanced.length; i += 2) {
                                  rows.add(
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: _buildParamWidget(advanced[i]),
                                        ),
                                        if (i + 1 < advanced.length) ...[
                                          const SizedBox(width: 16),
                                          Expanded(
                                            child: _buildParamWidget(
                                              advanced[i + 1],
                                            ),
                                          ),
                                        ] else
                                          const Spacer(),
                                      ],
                                    ),
                                  );
                                  if (i + 2 < advanced.length) {
                                    rows.add(const SizedBox(height: 16));
                                  }
                                }
                                return Column(children: rows);
                              } else {
                                return Column(
                                  children: advanced
                                      .map(
                                        (p) => Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 14,
                                          ),
                                          child: _buildParamWidget(p),
                                        ),
                                      )
                                      .toList(),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          // ── Train Model button ──────────────────────────────────────────
          const SizedBox(height: 24),
          const Divider(color: Color(0xFFBAE6FD)),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: isTraining ? null : () => _startTraining(lang),
              icon: isTraining
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.psychology, size: 20),
              label: Text(
                isTraining
                    ? lang.t('Training...', 'Entraînement en cours...')
                    : lang.t('Train Model', 'Entraîner le Modèle'),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: isTraining
                    ? const Color(0xFF075985)
                    : const Color(0xFF0369A1),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrainingProgressCard(LanguageProvider lang) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            lang.t('Training in Progress…', 'Entraînement en cours…'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(lang.t('Progress', 'Progression')),
              Text('$trainingProgress%'),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: trainingProgress / 100,
              backgroundColor: AppTheme.muted,
              valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryBlue),
              minHeight: 8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsCard(LanguageProvider lang) {
    return Column(
      children: [
        _buildMetricsSummary(lang),
        const SizedBox(height: 16),
        _buildRadarChart(lang),
      ],
    );
  }

  Widget _buildMetricsSummary(LanguageProvider lang) {
    final isRegression = _taskType == 'regression';

    // Each entry: label, subtitle (description), display value, colorVal, icon
    final List<Map<String, dynamic>> metrics;

    if (isRegression) {
      final r2 = (_regressionR2 ?? 0.0).clamp(0.0, 1.0);
      final mae = _regressionMae ?? 0.0;
      final rmse = _regressionRmse ?? 0.0;
      metrics = [
        {
          'label': 'MAE',
          'subtitle': lang.t(
            'Mean Absolute Error — easy to interpret',
            'Moyenne des erreurs absolues — Facile à interpréter',
          ),
          'display': mae.toStringAsFixed(4),
          'colorVal': mae < 0.05
              ? 0.95
              : mae < 0.2
              ? 0.8
              : 0.3,
          'icon': Icons.compress,
        },
        {
          'label': 'MSE',
          'subtitle': lang.t(
            'Penalises large errors heavily',
            'Pénalise fortement les grandes erreurs',
          ),
          'display': (mae * mae).toStringAsFixed(4), // approx from MAE
          'colorVal': (mae * mae) < 0.05
              ? 0.95
              : (mae * mae) < 0.2
              ? 0.8
              : 0.3,
          'icon': Icons.warning_amber_outlined,
        },
        {
          'label': 'RMSE',
          'subtitle': lang.t(
            'Square root of MSE — same unit as target',
            'Racine du MSE (même unité que la variable)',
          ),
          'display': rmse.toStringAsFixed(4),
          'colorVal': rmse < 0.05
              ? 0.95
              : rmse < 0.2
              ? 0.8
              : 0.3,
          'icon': Icons.bar_chart_outlined,
        },
        {
          'label': 'R²',
          'subtitle': lang.t(
            'Overall model quality (0 to 1)',
            'Mesure la qualité globale du modèle (entre 0 et 1)',
          ),
          'display': r2.toStringAsFixed(3),
          'colorVal': r2,
          'icon': Icons.show_chart,
        },
      ];
    } else {
      metrics = [
        {
          'label': lang.t('Accuracy', 'Exactitude'),
          'subtitle': lang.t(
            '% of correct predictions',
            '% de bonnes prédictions',
          ),
          'display':
              '${((results['accuracy'] ?? 0) * 100).toStringAsFixed(1)}%',
          'colorVal': results['accuracy'] ?? 0.0,
          'icon': Icons.check_circle_outline,
        },
        {
          'label': lang.t('Precision', 'Précision'),
          'subtitle': lang.t(
            'Quality of positive predictions',
            'Qualité des prédictions positives',
          ),
          'display':
              '${((results['precision'] ?? 0) * 100).toStringAsFixed(1)}%',
          'colorVal': results['precision'] ?? 0.0,
          'icon': Icons.precision_manufacturing_outlined,
        },
        {
          'label': lang.t('Recall', 'Rappel (Sensibilité)'),
          'subtitle': lang.t(
            'Ability to detect true positives',
            'Capacité à détecter les vrais positifs',
          ),
          'display': '${((results['recall'] ?? 0) * 100).toStringAsFixed(1)}%',
          'colorVal': results['recall'] ?? 0.0,
          'icon': Icons.refresh_outlined,
        },
        {
          'label': 'F1-Score',
          'subtitle': lang.t(
            'Balance between Precision & Recall',
            'Moyenne entre précision et rappel',
          ),
          'display': '${((results['f1Score'] ?? 0) * 100).toStringAsFixed(1)}%',
          'colorVal': results['f1Score'] ?? 0.0,
          'icon': Icons.bar_chart_outlined,
        },
      ];
    }

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            lang.t('Training Results', 'Résultats d\'entraînement'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          Row(
            children: metrics.map((m) {
              final colorVal = (m['colorVal'] as double).clamp(0.0, 1.0);
              final color = colorVal >= 0.9
                  ? AppTheme.accentTeal
                  : colorVal >= 0.75
                  ? AppTheme.primaryBlue
                  : AppTheme.destructive;
              return Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: color.withOpacity(0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(m['icon'] as IconData, color: color, size: 26),
                      const SizedBox(height: 8),
                      Text(
                        m['display'] as String,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        m['label'] as String,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.mutedForeground,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        m['subtitle'] as String,
                        style: const TextStyle(
                          fontSize: 10,
                          color: Color(0xFF94A3B8),
                          fontStyle: FontStyle.italic,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildRadarChart(LanguageProvider lang) {
    // Radar chart only makes sense for classification (4+ meaningful axes).
    // For regression show a simple bar-style card with R²/MAE/RMSE instead.
    if (_taskType == 'regression') {
      return _buildRegressionScoreCard(lang);
    }

    // AUC-ROC is read from results if present, otherwise omitted from radar
    final aucRoc = results['aucRoc'];
    final data = [
      RadarData(lang.t('Accuracy', 'Exactitude'), results['accuracy']! * 100),
      RadarData(lang.t('Precision', 'Précision'), results['precision']! * 100),
      RadarData(lang.t('Recall', 'Rappel'), results['recall']! * 100),
      RadarData('F1-Score', results['f1Score']! * 100),
      if (aucRoc != null) RadarData('AUC-ROC', aucRoc * 100),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              lang.t('Performance Radar', 'Radar de performance'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 300,
              child: RadarChart(
                RadarChartData(
                  radarShape: RadarShape.polygon,
                  dataSets: [
                    RadarDataSet(
                      fillColor: AppTheme.primaryBlue.withOpacity(0.6),
                      borderColor: AppTheme.primaryBlue,
                      entryRadius: 4,
                      dataEntries: data
                          .map((d) => RadarEntry(value: d.value))
                          .toList(),
                    ),
                  ],
                  tickCount: 5,
                  ticksTextStyle: const TextStyle(
                    fontSize: 10,
                    color: Colors.grey,
                  ),
                  radarBackgroundColor: Colors.transparent,
                  titleTextStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                  titlePositionPercentageOffset: 0.2,
                  getTitle: (index, angle) {
                    if (index < data.length) {
                      return RadarChartTitle(
                        text: data[index].label,
                        angle: angle,
                      );
                    }
                    return RadarChartTitle(text: '');
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Shown instead of the radar chart when the task is regression.
  Widget _buildRegressionScoreCard(LanguageProvider lang) {
    final r2 = _regressionR2;
    final mae = _regressionMae;
    final rmse = _regressionRmse;

    // Each row: metric name, French description, value string, color
    final r2Color = (r2 ?? 0) >= 0.9
        ? AppTheme.accentTeal
        : (r2 ?? 0) >= 0.7
        ? AppTheme.primaryBlue
        : AppTheme.destructive;

    Widget row(String name, String subtitle, String value, Color color) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0C4A6E),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                value,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.show_chart,
                  color: Color(0xFF0369A1),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  lang.t('Regression Metrics', 'Métriques de régression'),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: Color(0xFF0C4A6E),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            if (mae != null)
              row(
                'MAE (Mean Absolute Error)',
                lang.t(
                  'Average of absolute errors — easy to interpret',
                  'Moyenne des erreurs absolues — Facile à interpréter',
                ),
                mae.toStringAsFixed(6),
                AppTheme.primaryBlue,
              ),
            if (mae != null) const Divider(height: 1, indent: 4),
            if (mae != null)
              row(
                'MSE (Mean Squared Error)',
                lang.t(
                  'Penalises large errors heavily',
                  'Pénalise fortement les grandes erreurs',
                ),
                (mae * mae).toStringAsFixed(6),
                AppTheme.primaryBlue,
              ),
            if (rmse != null) const Divider(height: 1, indent: 4),
            if (rmse != null)
              row(
                'RMSE (Root Mean Squared Error)',
                lang.t(
                  'Square root of MSE — same unit as target variable',
                  'Racine du MSE (même unité que la variable)',
                ),
                rmse.toStringAsFixed(6),
                AppTheme.primaryBlue,
              ),
            if (r2 != null) const Divider(height: 1, indent: 4),
            if (r2 != null)
              row(
                'R² (Coefficient de détermination)',
                lang.t(
                  'Overall model quality — between 0 and 1',
                  'Mesure la qualité globale du modèle (entre 0 et 1)',
                ),
                r2.toStringAsFixed(6),
                r2Color,
              ),
            if (r2 == null && mae == null && rmse == null)
              Text(
                lang.t(
                  'Regression diagnostics not available.',
                  'Diagnostics de régression non disponibles.',
                ),
                style: TextStyle(color: AppTheme.mutedForeground),
              ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F9FF),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                lang.t(
                  'R² close to 1.0 = excellent fit. MAE and RMSE closer to 0 = lower prediction error.',
                  'R² proche de 1.0 = excellent ajustement. MAE et RMSE proches de 0 = erreur de prédiction faible.',
                ),
                style: const TextStyle(fontSize: 12, color: Color(0xFF0E7490)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons(LanguageProvider lang) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        OutlinedButton(
          onPressed: () async {
            await _discardUnsavedModel();
            setState(() {
              trained = false;
              _taskType = 'classification';
              _selectedTaskType = 'classification';
              _regressionR2 = null;
              _regressionMae = null;
              _regressionRmse = null;
              _resetHyperparams();
            });
          },
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: AppTheme.border),
          ),
          child: Text(lang.t('Reset', 'Réinitialiser')),
        ),
        const SizedBox(width: 12),
        if (trained)
          ElevatedButton.icon(
            onPressed: _openSaveDialog,
            icon: const Icon(Icons.save),
            label: Text(lang.saveModel),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryBlue,
            ),
          ),
      ],
    );
  }

  // ── UPDATED: added model name field ─────────────────────────────────────
  Widget _buildSaveDialog(LanguageProvider lang) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: StatefulBuilder(
        builder: (context, setStateDialog) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      lang.t('Save Model to Library', 'Enregistrer le modèle'),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => saveDialogOpen = false),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  lang.t(
                    'Save your trained model to the library for future use.',
                    'Enregistrez votre modèle dans la bibliothèque pour une utilisation future.',
                  ),
                  style: const TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 24),

                // ── Model name ──
                Text(
                  lang.t('Model Name', 'Nom du modèle'),
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 8),
                TextField(
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    hintText: lang.t('e.g. Ocean RF v1', 'ex. Ocean RF v1'),
                  ),
                  onChanged: (value) => modelName = value,
                ),
                const SizedBox(height: 16),

                // ── Description ──
                Text(
                  lang.t('Description', 'Description'),
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 8),
                TextField(
                  maxLines: 3,
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    hintText: lang.t(
                      'Enter a description for your model',
                      'Décrivez votre modèle',
                    ),
                  ),
                  onChanged: (value) => modelDescription = value,
                ),
                const SizedBox(height: 16),

                // ── Visibility ──
                Text(
                  lang.t('Visibility', 'Visibilité'),
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ListTile(
                        title: Text(lang.privateBadge),
                        leading: Icon(
                          modelVisibility == 'private'
                              ? Icons.visibility_off
                              : Icons.visibility_off_outlined,
                          color: modelVisibility == 'private'
                              ? AppTheme.primaryBlue
                              : Colors.grey,
                        ),
                        selected: modelVisibility == 'private',
                        onTap: () =>
                            setStateDialog(() => modelVisibility = 'private'),
                        tileColor: modelVisibility == 'private'
                            ? Colors.blue.shade50
                            : null,
                      ),
                    ),
                    Expanded(
                      child: ListTile(
                        title: Text(lang.publicBadge),
                        leading: Icon(
                          modelVisibility == 'public'
                              ? Icons.visibility
                              : Icons.visibility_outlined,
                          color: modelVisibility == 'public'
                              ? AppTheme.primaryBlue
                              : Colors.grey,
                        ),
                        selected: modelVisibility == 'public',
                        onTap: () =>
                            setStateDialog(() => modelVisibility = 'public'),
                        tileColor: modelVisibility == 'public'
                            ? Colors.blue.shade50
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => _saveModel(lang),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryBlue,
                    ),
                    child: Text(lang.saveModel),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ── Param definition helpers ──────────────────────────────────────────────────
enum _ParamType { number, select }

class _ParamDef {
  final String key;
  final String label;
  final _ParamType type;
  final List<String>? options;
  const _ParamDef(this.key, this.label, this.type, {this.options});
}

class RadarData {
  final String label;
  final double value;
  RadarData(this.label, this.value);
}