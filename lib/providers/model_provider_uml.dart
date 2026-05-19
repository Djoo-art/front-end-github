import 'package:flutter/material.dart';
import '../models/domain_models.dart';
import '../services/api_service.dart';
import '../services/preprocessing_engine.dart';
import 'auth_provider.dart';

class ModelProviderUML extends ChangeNotifier {
  final AuthProvider _authProvider;

  List<DatasetOriginal> _originalDatasets = [];
  List<DatasetOriginal> _communityDatasets = [];
  List<DatasetPreprocesed> _preprocessedDatasets = [];
  List<TrainedModel> _publicModels = [];
  List<TrainedModel> _myModels = [];
  TrainedModel? _activeModel;
  List<Observation> _observations = [];
  bool _isLoadingObservations = false;
  Dataset? _currentDataset;
  bool _isLoadingDatasets = false;
  String? _error;
  bool _apiAvailable = true;

  List<MapEntry<String, double>> _featureImportance = [];

  // ── Getters ───────────────────────────────────────────────────
  List<DatasetOriginal> get originalDatasets => _originalDatasets;
  List<DatasetOriginal> get communityDatasets => _communityDatasets;
  List<DatasetPreprocesed> get preprocessedDatasets => _preprocessedDatasets;
  List<TrainedModel> get publicModels => _publicModels;
  List<TrainedModel> get myModels => _myModels;
  TrainedModel? get activeModel => _activeModel;
  Dataset? get currentDataset => _currentDataset;
  bool get isLoadingDatasets => _isLoadingDatasets;
  String? get error => _error;
  bool get apiAvailable => _apiAvailable;
  List<MapEntry<String, double>> get featureImportance => _featureImportance;
  List<Observation> get observations => _observations;
  bool get isLoadingObservations => _isLoadingObservations;

  // Count imported datasets (those with "(imported)" in the name)
  int get communitySharesCount =>
      _originalDatasets.where((ds) => ds.name.contains('(imported)')).length;

  ModelProviderUML({required AuthProvider authProvider})
    : _authProvider = authProvider {
    _authProvider.addListener(_onAuthChanged);
    if (_authProvider.isAuthenticated) _loadAll();
  }

  void updateAuth(AuthProvider authProvider) {
    // Kept for ProxyProvider compatibility
  }

  // ─────────────────────────────────────────────
  // AUTH LISTENER
  // ─────────────────────────────────────────────

  void _onAuthChanged() {
    if (_authProvider.isAuthenticated) {
      _loadAll();
    } else {
      _originalDatasets = [];
      _communityDatasets = [];
      _preprocessedDatasets = [];
      _publicModels = [];
      _myModels = [];
      _activeModel = null;
      _currentDataset = null;
      _featureImportance = [];
      notifyListeners();
    }
  }

  Future<void> _loadAll() async {
    // Check if API is available before attempting to load
    _apiAvailable = await ApiConfig.isApiAvailable();
    if (!_apiAvailable) {
      _error = 'Backend API is not available. Some features may be limited.';
      debugPrint(_error);
      notifyListeners();
      return;
    }

    await Future.wait([
      _loadMyDatasets(),
      _loadPublicDatasets(),
      _loadMyPreprocessed(),
      _loadPublicModels(),
      _loadMyModels(),
    ]);
  }

  // ─────────────────────────────────────────────
  // DATASETS — LOAD
  // ─────────────────────────────────────────────

  Future<void> _loadMyDatasets() async {
    try {
      final list = await DatasetService.getMyDatasets();
      final user = _authProvider.currentChercheur;
      _originalDatasets = list.map((d) => _mapOriginal(d, user)).toList();
      notifyListeners();
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        _originalDatasets = [];
        _apiAvailable = false;
      }
      _error = e.message;
      debugPrint('Error loading my datasets: $e');
    }
  }

  Future<void> _loadPublicDatasets() async {
    try {
      final list = await DatasetService.getPublicDatasets();
      _communityDatasets = list.map((d) => _mapOriginal(d, null)).toList();
      notifyListeners();
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        _communityDatasets = [];
        _apiAvailable = false;
      }
      debugPrint('Error loading public datasets: $e');
    }
  }

  Future<void> reloadDatasets() async {
    _isLoadingDatasets = true;
    notifyListeners();
    await _loadMyDatasets();
    await _loadPublicDatasets();
    _isLoadingDatasets = false;
    notifyListeners();
  }

  // ─────────────────────────────────────────────
  // DATASETS — UPLOAD
  // ─────────────────────────────────────────────

  Future<DatasetOriginal?> uploadDataset({
    required String name,
    required String description,
    required String taskType,
    required String targetVariable,
    required List<String> features,
    required Map<String, String> columnTypes,
    required List<Map<String, dynamic>> rows,
    bool isPublic = false,
  }) async {
    final user = _authProvider.currentChercheur;
    if (user == null) throw Exception('Not authenticated');

    _isLoadingDatasets = true;
    notifyListeners();

    try {
      final data = await DatasetService.uploadDataset(
        name: name,
        description: description,
        taskType: taskType,
        targetVariable: targetVariable,
        features: features,
        columnTypes: columnTypes,
        rowCount: rows.length,
        rows: rows,
        isPublic: isPublic,
      );
      final dataset = _mapOriginal(data, user);
      _originalDatasets.insert(0, dataset);
      notifyListeners();
      return dataset;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return null;
    } finally {
      _isLoadingDatasets = false;
      notifyListeners();
    }
  }

  // ─────────────────────────────────────────────
  // DATASETS — UPDATE TARGET
  // ─────────────────────────────────────────────

  Future<void> updateDatasetTargetVariable(
    DatasetOriginal dataset,
    String target,
  ) async {
    try {
      await DatasetService.updateTarget(dataset.path, target);
      final idx = _originalDatasets.indexWhere((d) => d.path == dataset.path);
      if (idx != -1) {
        _originalDatasets[idx] = DatasetOriginal(
          id: dataset.id,
          name: dataset.name,
          type: dataset.type,
          path: dataset.path,
          features: dataset.features,
          owner: dataset.owner,
          creationDate: dataset.creationDate,
          targetVariable: target,
          columnTypes: dataset.columnTypes,
          rowCount: dataset.rowCount,
          description: dataset.description,
          isPublic: dataset.isPublic,
        );
        notifyListeners();
      }
    } on ApiException catch (e) {
      _error = e.message;
    }
  }

  // ─────────────────────────────────────────────
  // DATASETS — DELETE
  // ─────────────────────────────────────────────

  Future<void> deleteDataset(String id) async {
    try {
      await DatasetService.deleteDataset(id);
      _originalDatasets.removeWhere((d) => d.path == id);
      if (_currentDataset is DatasetOriginal &&
          (_currentDataset as DatasetOriginal).path == id) {
        _currentDataset = null;
      }
      notifyListeners();
    } on ApiException catch (e) {
      _error = e.message;
    }
  }

  // ─────────────────────────────────────────────
  // PREPROCESSING
  // ─────────────────────────────────────────────

  Future<void> _loadMyPreprocessed() async {
    try {
      final list = await DatasetService.getMyPreprocessed();
      final user = _authProvider.currentChercheur;
      _preprocessedDatasets = list
          .map((d) => _mapPreprocessed(d, user))
          .toList();
      notifyListeners();
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        _preprocessedDatasets = [];
        _apiAvailable = false;
      }
      debugPrint('Error loading preprocessed: $e');
    }
  }

  Future<DatasetPreprocesed?> preprocessDataset({
    required DatasetOriginal dataset,
    required List<PreprocessingStep> steps,
    required String targetVariable,
    required List<String> selectedFeatures,
    String? newName,
  }) async {
    final user = _authProvider.currentChercheur;
    if (user == null) throw Exception('Not authenticated');

    _isLoadingDatasets = true;
    notifyListeners();

    try {
      // Apply local preprocessing engine first
      final rawRows = await DatasetService.getRows(
        dataset.path,
        limit: dataset.rowCount,
      );

      final allRows = List<Map<String, dynamic>>.from(
        (rawRows['rows'] as List).map((r) => Map<String, dynamic>.from(r)),
      );

      final filteredColumnTypes = {
        for (final f in selectedFeatures)
          if (dataset.columnTypes.containsKey(f)) f: dataset.columnTypes[f]!,
      };

      String missingMethod = 'Simple Imputation';
      bool outlierEnabled = false;
      String outlierMethod = 'IQR';
      bool normalizationEnabled = false;
      String normMethod = 'Min-Max Scaling';
      bool encodingEnabled = false;
      String encodingMethod = 'One-Hot Encoding';

      for (final step in steps) {
        final params = step.parameters;
        switch (step.method) {
          case 'Simple Imputation':
          case 'KNN Imputation':
          case 'Median':
          case 'Mean':
          case 'Drop Rows':
            missingMethod = step.method;
            break;
          case 'Outlier Detection':
            outlierEnabled = true;
            outlierMethod = params['method'] ?? 'IQR';
            break;
          case 'Min-Max Scaling':
          case 'Standard Scaling (Z-score)':
          case 'Robust Scaling':
          case 'Max Abs Scaling':
          case 'L2 Normalization':
          case 'Quantile Transformation':
          case 'Power Transformation':
            normalizationEnabled = true;
            normMethod = step.method;
            break;
          case 'One-Hot Encoding':
          case 'Label Encoding':
          case 'Ordinal Encoding':
          case 'Target Encoding':
          case 'Frequency Encoding':
          case 'Binary Encoding':
            encodingEnabled = true;
            encodingMethod = step.method;
            break;
        }
      }

      final processedRows = PreprocessingEngine.applyPreprocessing(
        rows: allRows,
        features: selectedFeatures,
        columnTypes: filteredColumnTypes,
        missingMethod: missingMethod,
        outlierEnabled: outlierEnabled,
        outlierMethod: outlierMethod,
        normalizationEnabled: normalizationEnabled,
        normMethod: normMethod,
        encodingEnabled: encodingEnabled,
        encodingMethod: encodingMethod,
        targetVariable: targetVariable,
      );

      final newFeatures = processedRows.isNotEmpty
          ? processedRows.first.keys.toList()
          : selectedFeatures;

      final newColumnTypes = <String, String>{};
      if (processedRows.isNotEmpty) {
        for (final key in processedRows.first.keys) {
          if (key == targetVariable) {
            newColumnTypes[key] =
                filteredColumnTypes[targetVariable] ?? 'string';
          } else if (key.contains('_')) {
            newColumnTypes[key] = 'int';
          } else {
            newColumnTypes[key] = filteredColumnTypes[key] ?? 'double';
          }
        }
      }

      // Save to FastAPI — send only metadata. Backend will apply preprocessing to source data.
      // DO NOT send processedRows (causes JSON string length overflow with large datasets)
      final data = await DatasetService.preprocessDataset(
        sourceDatasetId: dataset.path,
        steps: steps.map((s) => s.toJson()).toList(),
        targetVariable: targetVariable,
        selectedFeatures: newFeatures,
        newName: newName ?? '${dataset.name} (Preprocessed)',
        // Do not include processedRows - let backend apply preprocessing
        newFeatures: newFeatures,
        newColumnTypes: newColumnTypes,
      );

      final preprocessed = _mapPreprocessed(data, user);
      _preprocessedDatasets.insert(0, preprocessed);
      notifyListeners();
      return preprocessed;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return null;
    } finally {
      _isLoadingDatasets = false;
      notifyListeners();
    }
  }

  // ─────────────────────────────────────────────
  // PREPROCESSED — RENAME
  // ─────────────────────────────────────────────

  // BUG FIX: parameter was `int id` but DatasetPreprocesed.id is a String (UUID).
  // The old signature caused `d.id == id` to always be false (String != int),
  // so the in-memory list was never updated and the UI never reflected the rename.
  Future<void> renamePreprocessedDataset(String id, String newName) async {
    // Update locally in the list
    final idx = _preprocessedDatasets.indexWhere((d) => d.id == id);
    if (idx != -1) {
      final old = _preprocessedDatasets[idx];
      _preprocessedDatasets[idx] = DatasetPreprocesed(
        id: old.id,
        name: newName,
        type: old.type,
        path: old.path,
        features: old.features,
        owner: old.owner,
        preprocessingDate: old.preprocessingDate,
        appliedSteps: old.appliedSteps,
        sourceDatasetId: old.sourceDatasetId,
        targetVariable: old.targetVariable,
        columnTypes: old.columnTypes,
        rowCount: old.rowCount,
        description: old.description,
      );
      // Also update currentDataset if it's the same one
      if (_currentDataset is DatasetPreprocesed &&
          (_currentDataset as DatasetPreprocesed).id == id) {
        _currentDataset = _preprocessedDatasets[idx];
      }
      notifyListeners();
    }
    // Best-effort API call — persists rename in backend
    try {
      await DatasetService.renamePreprocessed(id, newName);
    } catch (_) {}
  }

  // ─────────────────────────────────────────────
  // TRAINED MODELS
  // ─────────────────────────────────────────────

  Future<void> _loadPublicModels() async {
    try {
      final list = await ModelService.getPublicModels();
      _publicModels = list.map((d) => _mapModel(d)).toList();
      _publicModels.sort((a, b) {
        final sa = a.taskType == 'regression'
            ? (a.r2 ?? 0.0)
            : (a.accuracy ?? 0.0);
        final sb = b.taskType == 'regression'
            ? (b.r2 ?? 0.0)
            : (b.accuracy ?? 0.0);
        return sb.compareTo(sa);
      });
      notifyListeners();
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        _publicModels = [];
        _apiAvailable = false;
      } else {
        debugPrint('Error loading public models: $e');
      }
    }
  }

  Future<void> _loadMyModels() async {
    try {
      final list = await ModelService.getMyModels();
      _myModels = list.map((d) => _mapModel(d)).toList();
      _myModels.sort((a, b) {
        final sa = a.taskType == 'regression'
            ? (a.r2 ?? 0.0)
            : (a.accuracy ?? 0.0);
        final sb = b.taskType == 'regression'
            ? (b.r2 ?? 0.0)
            : (b.accuracy ?? 0.0);
        return sb.compareTo(sa);
      });
      notifyListeners();
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        _myModels = [];
        _apiAvailable = false;
      } else {
        debugPrint('Error loading my models: $e');
      }
    }
  }

  Future<void> reloadPublicModels() => _loadPublicModels();
  Future<void> reloadMyModels() => _loadMyModels();

  /// Patches a model already in [_myModels] with known metric values.
  /// Used after reload when the backend GET doesn't yet return all fields
  /// (e.g. r2/mae/rmse for regression models).
  void patchModelMetrics(
    String modelId, {
    String? taskType,
    double? r2,
    double? mae,
    double? rmse,
    double? accuracy,
    double? precision,
    double? recall,
    double? f1Score,
  }) {
    void patch(List<TrainedModel> list) {
      final idx = list.indexWhere((m) => m.id == modelId);
      if (idx == -1) return;
      final m = list[idx];
      list[idx] = TrainedModel(
        id: m.id,
        name: m.name,
        modelType: m.modelType,
        accuracy: accuracy ?? m.accuracy,
        precision: precision ?? m.precision,
        recall: recall ?? m.recall,
        f1Score: f1Score ?? m.f1Score,
        taskType: taskType ?? m.taskType,
        r2: r2 ?? m.r2,
        mae: mae ?? m.mae,
        rmse: rmse ?? m.rmse,
        datasetName: m.datasetName,
        ownerName: m.ownerName,
        isPublic: m.isPublic,
        createdAt: m.createdAt,
        hyperparameters: m.hyperparameters,
      );
    }

    patch(_myModels);
    patch(_publicModels);
    notifyListeners();
  }

  Future<void> saveTrainedModel(
    TrainedModel model, {
    String? description,
    String? taskType,
    double? accuracy,
    double? precision,
    double? recall,
    double? f1Score,
    double? r2,
    double? mae,
    double? rmse,
  }) async {
    final user = _authProvider.currentChercheur;
    if (user == null) throw Exception('Not authenticated');

    try {
      final data = await ModelService.saveModel(
        name: model.name ?? '',
        description: description ?? '',
        modelType: model.modelType ?? '',
        accuracy: accuracy ?? model.accuracy ?? 0.0,
        datasetName: model.datasetName ?? '',
        isPublic: model.isPublic,
        hyperparameters: model.hyperparameters,
        taskType: taskType,
        precision: precision,
        recall: recall,
        f1Score: f1Score,
        r2: r2,
        mae: mae,
        rmse: rmse,
      );
      final saved = _mapModel(data);
      _myModels.insert(0, saved);
      if (model.isPublic == true) _publicModels.insert(0, saved);
      notifyListeners();
    } on ApiException catch (e) {
      _error = e.message;
    }
  }

  /// Update an existing trained model with new metrics and metadata.
  /// Mirrors the API's updateModel signature for full compatibility.
  Future<void> updateTrainedModel(
    String modelId, {
    String? name,
    String? description,
    bool? isPublic,
    String? taskType,
    double? accuracy,
    double? precision,
    double? recall,
    double? f1Score,
    double? r2,
    double? mae,
    double? rmse,
  }) async {
    try {
      await ModelService.updateModel(
        modelId,
        name: name,
        description: description,
        isPublic: isPublic,
        taskType: taskType,
        accuracy: accuracy,
        precision: precision,
        recall: recall,
        f1Score: f1Score,
        r2: r2,
        mae: mae,
        rmse: rmse,
      );
      // Refresh the model lists to reflect changes
      await Future.wait([_loadMyModels(), _loadPublicModels()]);
    } on ApiException catch (e) {
      _error = e.message;
    }
  }

  void setActiveModel(TrainedModel model) {
    _activeModel = model;
    notifyListeners();
  }

  Future<void> deleteModel(String id) async {
    try {
      await ModelService.deleteModel(id);
      _myModels.removeWhere((m) => m.id == id);
      _publicModels.removeWhere((m) => m.id == id);
      if (_activeModel?.id == id) _activeModel = null;
      notifyListeners();
    } on ApiException catch (e) {
      _error = e.message;
    }
  }

  // ─────────────────────────────────────────────
  // CURRENT DATASET
  // ─────────────────────────────────────────────

  void setCurrentDataset(Dataset dataset) {
    _currentDataset = dataset;
    _computeFeatureImportance(dataset);
    notifyListeners();
  }

  // BUG FIX: id was `int` but dataset IDs are UUID strings — changed to String
  // to avoid the `String != int` comparison always returning false.
  Future<void> loadDataset(String id) async {
    try {
      _currentDataset = _originalDatasets.firstWhere((d) => d.id == id);
    } catch (_) {
      try {
        _currentDataset = _preprocessedDatasets.firstWhere((d) => d.id == id);
      } catch (_) {}
    }
    notifyListeners();
  }

  // ─────────────────────────────────────────────
  // FEATURE IMPORTANCE (local computation)
  // ─────────────────────────────────────────────

  // FIX 6: The old implementation generated fake scores from column-name hash
  // codes, which produced meaningless (and misleading) importance charts.
  // Real feature importance is now supplied exclusively by the backend after
  // training via [setFeatureImportanceFromTraining].  When a dataset is
  // selected before any model has been trained we simply show nothing rather
  // than fabricated numbers.
  void _computeFeatureImportance(Dataset dataset) {
    // Do not generate fake hash-based scores.  The UI should remain empty
    // until the backend returns real importance values post-training.
    _featureImportance = [];
  }

  // ─────────────────────────────────────────────
  // MAPPERS: API JSON → Domain Models
  // ─────────────────────────────────────────────

  DatasetOriginal _mapOriginal(Map<String, dynamic> d, Chercheur? user) {
    return DatasetOriginal(
      id: d['id'].toString(),
      name: d['name'] ?? '',
      type: d['task_type'] ?? 'Classification',
      path: d['id'].toString(),
      features: List<String>.from(d['features'] ?? []),
      owner:
          user ??
          Chercheur(
            id: d['owner_id']?.toString() ?? '',
            name: d['owner_name'] ?? 'Unknown',
            email: '',
            password: '',
            institution: '',
            researchArea: '',
          ),
      creationDate: DateTime.tryParse(d['created_at'] ?? '') ?? DateTime.now(),
      targetVariable: d['target_variable'] ?? '',
      columnTypes: Map<String, String>.from(d['column_types'] ?? {}),
      rowCount: int.tryParse(d['row_count']?.toString() ?? '') ?? 0,
      description: d['description'] ?? '',
      isPublic: d['is_public'] ?? false,
    );
  }

  DatasetPreprocesed _mapPreprocessed(Map<String, dynamic> d, Chercheur? user) {
    return DatasetPreprocesed(
      id: d['id'].toString(),
      name: d['name'] ?? '',
      type: d['task_type'] ?? 'Classification',
      path: d['id'].toString(),
      features: List<String>.from(d['features'] ?? []),
      owner:
          user ??
          Chercheur(
            id: d['owner_id']?.toString() ?? '',
            name: d['owner_name'] ?? 'Unknown',
            email: '',
            password: '',
            institution: '',
            researchArea: '',
          ),
      preprocessingDate:
          DateTime.tryParse(d['created_at'] ?? '') ?? DateTime.now(),
      appliedSteps: (d['applied_steps'] as List? ?? [])
          .map((s) => PreprocessingStep.fromJson(Map<String, dynamic>.from(s)))
          .toList(),
      sourceDatasetId: d['source_dataset_id']?.toString() ?? '',
      targetVariable: d['target_variable'] ?? '',
      columnTypes: Map<String, String>.from(d['column_types'] ?? {}),
      rowCount: int.tryParse(d['row_count']?.toString() ?? '') ?? 0,
      description: d['description'] ?? '',
    );
  }

  // ─────────────────────────────────────────────
  // FEATURE IMPORTANCE — from real training
  // ─────────────────────────────────────────────

  void setFeatureImportanceFromTraining(
    List<MapEntry<String, double>> importance,
  ) {
    _featureImportance = importance;
    notifyListeners();
  }

  // ── Observation methods ──────────────────────────────────────

  Future<void> loadObservations(String modelId) async {
    _isLoadingObservations = true;
    notifyListeners();
    try {
      final result = await ObservationService.getObservations(modelId);
      // API returns { samples: [...], feature_cols: [...] }
      final samples = result['samples'] as List? ?? [];
      _observations = samples
          .map((d) => Observation.fromMap(d as Map<String, dynamic>))
          .toList();
    } on ApiException catch (e) {
      debugPrint('Error loading observations: $e');
      _observations = [];
    } finally {
      _isLoadingObservations = false;
      notifyListeners();
    }
  }

  Future<Observation?> addObservation({
    required String modelId,
    required Map<String, dynamic> data,
  }) async {
    try {
      final result = await ObservationService.addObservation(
        modelId: modelId,
        data: data,
      );
      final obs = Observation.fromMap(result);
      _observations = Observation.addObservation(obs, _observations);
      notifyListeners();
      return obs;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return null;
    }
  }

  Future<void> deleteObservation(String observationId) async {
    try {
      await ObservationService.deleteObservation(observationId);
      _observations.removeWhere((o) => o.id == observationId);
      notifyListeners();
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
    }
  }

  Observation? selectObservation(String id) => _observations
      .cast<Observation?>()
      .firstWhere((o) => o?.id == id, orElse: () => null);

  void clearObservations() {
    _observations = [];
    notifyListeners();
  }

  TrainedModel _mapModel(Map<String, dynamic> d) {
    return TrainedModel(
      id: d['id'].toString(),
      name: d['name'] ?? '',
      modelType: d['model_type'] ?? '',
      accuracy: (d['accuracy'] as num?)?.toDouble(),
      // FIX 4: backend stores these as 'precision_score' and 'recall_score',
      // not 'precision' / 'recall' — use both keys so either schema works.
      precision: ((d['precision_score'] ?? d['precision']) as num?)?.toDouble(),
      recall: ((d['recall_score'] ?? d['recall']) as num?)?.toDouble(),
      f1Score: (d['f1_score'] as num?)?.toDouble(),
      taskType: d['task_type'] as String?,
      r2: (d['r2'] as num?)?.toDouble(),
      mae: (d['mae'] as num?)?.toDouble(),
      rmse: (d['rmse'] as num?)?.toDouble(),
      datasetName: d['dataset_name'] ?? '',
      ownerName: d['owner_name'] ?? '',
      isPublic: d['is_public'] ?? false,
      createdAt: DateTime.tryParse(d['created_at'] ?? '') ?? DateTime.now(),
      hyperparameters: d['hyperparameters'] != null
          ? Map<String, dynamic>.from(d['hyperparameters'])
          : null,
    );
  }
}
