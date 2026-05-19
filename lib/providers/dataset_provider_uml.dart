import 'package:flutter/material.dart';
import '../models/domain_models.dart';
import '../services/api_service.dart';
import '../services/preprocessing_engine.dart';
import 'auth_provider.dart';

class DatasetProviderUML extends ChangeNotifier {
  final AuthProvider _authProvider;

  List<DatasetOriginal> _originalDatasets = [];
  List<DatasetOriginal> _communityDatasets = [];
  List<DatasetPreprocesed> _preprocessedDatasets = [];
  List<TrainedModel> _publicModels = [];
  List<TrainedModel> _myModels = [];
  TrainedModel? _activeModel;
  Dataset? _currentDataset;
  bool _isLoadingDatasets = false;
  String? _error;
  bool _apiAvailable = true;

  List<MapEntry<String, double>> _featureImportance = [];

  // ── Linked pipeline selections ────────────────────────────────
  // Tracks the chosen item at each stage of the ML pipeline:
  //   original dataset → preprocessed dataset → trained model
  DatasetOriginal? _selectedOriginalDataset;
  DatasetPreprocesed? _selectedPreprocessedDataset;
  // _activeModel already serves as the chosen model.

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

  // ── Linked selection getters ──────────────────────────────────
  DatasetOriginal? get selectedOriginalDataset => _selectedOriginalDataset;
  DatasetPreprocesed? get selectedPreprocessedDataset =>
      _selectedPreprocessedDataset;

  /// The original dataset that sourced the currently selected
  /// preprocessed dataset (resolved by [sourceDatasetId]).
  DatasetOriginal? get sourceOfSelectedPreprocessed {
    final srcId = _selectedPreprocessedDataset?.sourceDatasetId;
    if (srcId == null || srcId.isEmpty) return null;
    try {
      return _originalDatasets.firstWhere((d) => d.id == srcId);
    } catch (_) {
      return null;
    }
  }

  /// All preprocessed datasets whose [sourceDatasetId] matches
  /// the currently selected original dataset.
  List<DatasetPreprocesed> get preprocessedForSelectedOriginal {
    final id = _selectedOriginalDataset?.id;
    if (id == null) return [];
    return _preprocessedDatasets.where((p) => p.sourceDatasetId == id).toList();
  }

  /// The original dataset linked to the active model,
  /// resolved by matching [TrainedModel.datasetName].
  DatasetOriginal? get datasetForActiveModel {
    final name = _activeModel?.datasetName;
    if (name == null || name.isEmpty) return null;
    try {
      return _originalDatasets.firstWhere((d) => d.name == name);
    } catch (_) {
      return null;
    }
  }

  // Count imported datasets (those with "(imported)" in the name)
  int get communitySharesCount =>
      _originalDatasets.where((ds) => ds.name.contains('(imported)')).length;

  DatasetProviderUML({required AuthProvider authProvider})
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
      _selectedOriginalDataset = null;
      _selectedPreprocessedDataset = null;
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

  Future<void> updateDatasetTaskType(
    DatasetOriginal dataset,
    String taskType,
  ) async {
    try {
      await DatasetService.updateTaskType(dataset.id, taskType);
      final idx = _originalDatasets.indexWhere((d) => d.path == dataset.path);
      if (idx != -1) {
        _originalDatasets[idx] = DatasetOriginal(
          id: dataset.id,
          name: dataset.name,
          type: taskType,
          path: dataset.path,
          features: dataset.features,
          owner: dataset.owner,
          creationDate: dataset.creationDate,
          targetVariable: dataset.targetVariable,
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
    List<String> droppedFeatures =
        const [], // features excluded post-preprocessing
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
          case 'Drop Features':
            // handled below after preprocessing completes
            break;
        }
      }

      // Use async version to avoid UI thread blocking and timeouts on large datasets
      final processedRows = await PreprocessingEngine.applyPreprocessingAsync(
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

      // ── Apply Drop Features post-preprocessing ──────────────
      // Preprocessing (imputation, scaling, encoding) ran on ALL features.
      // Now remove the user-dropped columns so they are excluded from
      // the saved dataset and model training.
      final List<String> allProcessedFeatures = processedRows.isNotEmpty
          ? processedRows.first.keys.toList()
          : selectedFeatures;

      // Expand dropped features to include any one-hot encoded variants
      // e.g. dropping "color" also drops "color_red", "color_blue", etc.
      final expandedDropped = <String>{};
      for (final dropped in droppedFeatures) {
        expandedDropped.add(dropped);
        // Add encoded variants (one-hot produces "col_value" columns)
        for (final f in allProcessedFeatures) {
          if (f.startsWith('${dropped}_')) expandedDropped.add(f);
        }
      }

      final newFeatures = allProcessedFeatures
          .where((f) => !expandedDropped.contains(f))
          .toList();

      final newColumnTypes = <String, String>{};
      if (processedRows.isNotEmpty) {
        for (final key in newFeatures) {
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
        // Send original column names so backend re-runs OHE on raw source rows
        selectedFeatures: selectedFeatures
            .where((f) => !droppedFeatures.contains(f))
            .toList(),
        droppedFeatures: droppedFeatures,
        newName: newName ?? '${dataset.name} (Preprocessed)',
      );

      final preprocessed = _mapPreprocessed(data, user);
      _preprocessedDatasets.insert(0, preprocessed);
      // Auto-select the freshly created preprocessed dataset so the
      // rest of the pipeline (training, explainability) can pick it up.
      _selectedPreprocessedDataset = preprocessed;
      // Keep the source original as selected too.
      _selectedOriginalDataset ??= dataset;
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

  Future<void> renamePreprocessedDataset(int id, String newName) async {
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
      await DatasetService.renamePreprocessed(id.toString(), newName);
    } catch (_) {}
  }

  // ─────────────────────────────────────────────
  // TRAINED MODELS
  // ─────────────────────────────────────────────

  Future<void> _loadPublicModels() async {
    try {
      final list = await ModelService.getPublicModels();
      final fetched = list.map((d) => _mapModel(d)).toList();

      // The backend's /models/public endpoint often excludes the current
      // user's own models (it's a "community = other people" filter).
      // We merge in any of the current user's own public models so they
      // always appear in the Community tab for the owner too.
      final myPublic = _myModels.where((m) => m.isPublic).toList();
      final fetchedIds = fetched.map((m) => m.id).toSet();
      for (final m in myPublic) {
        if (!fetchedIds.contains(m.id)) fetched.add(m);
      }

      // Case-insensitive sort — taskType may arrive as 'Regression' or 'REGRESSION'.
      double score(TrainedModel m) {
        final isReg =
            (m.taskType ?? '').toLowerCase().contains('regress') ||
            (m.r2 != null && m.accuracy == null);
        return isReg
            ? (m.r2 ?? m.accuracy ?? 0.0)
            : (m.accuracy ?? m.r2 ?? 0.0);
      }

      fetched.sort((a, b) => score(b).compareTo(score(a)));
      _publicModels = fetched;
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
        bool aReg =
            (a.taskType ?? '').toLowerCase().contains('regress') ||
            (a.r2 != null && a.accuracy == null);
        bool bReg =
            (b.taskType ?? '').toLowerCase().contains('regress') ||
            (b.r2 != null && b.accuracy == null);
        final sa = aReg
            ? (a.r2 ?? a.accuracy ?? 0.0)
            : (a.accuracy ?? a.r2 ?? 0.0);
        final sb = bReg
            ? (b.r2 ?? b.accuracy ?? 0.0)
            : (b.accuracy ?? b.r2 ?? 0.0);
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
  }) async {
    final user = _authProvider.currentChercheur;
    if (user == null) throw Exception('Not authenticated');

    try {
      final data = await ModelService.saveModel(
        name: model.name ?? '',
        description: description ?? '',
        modelType: model.modelType ?? '',
        accuracy: model.accuracy ?? 0.0,
        datasetName: model.datasetName ?? '',
        isPublic: model.isPublic,
        hyperparameters: model.hyperparameters,
        // Pass ALL metrics so the backend stores them correctly.
        // Without these, regression models come back with r2=null
        // after re-login, and the community tab shows R² 0.000.
        precision: model.precision,
        recall: model.recall,
        f1Score: model.f1Score,
        taskType: model.taskType,
        r2: model.r2,
        mae: model.mae,
        rmse: model.rmse,
      );
      // After save, merge what the backend echoes back with what we
      // already know locally — /models/save may not echo r2/mae/rmse.
      final base = _mapModel(data);
      final saved = TrainedModel(
        id: base.id,
        name: base.name,
        modelType: base.modelType,
        accuracy: base.accuracy ?? model.accuracy,
        precision: base.precision ?? model.precision,
        recall: base.recall ?? model.recall,
        f1Score: base.f1Score ?? model.f1Score,
        taskType: base.taskType ?? model.taskType,
        r2: base.r2 ?? model.r2,
        mae: base.mae ?? model.mae,
        rmse: base.rmse ?? model.rmse,
        datasetName: base.datasetName,
        ownerName: base.ownerName,
        isPublic: base.isPublic,
        createdAt: base.createdAt,
        hyperparameters: base.hyperparameters,
      );
      _myModels.insert(0, saved);
      // Always add to publicModels locally when isPublic=true,
      // because GET /models/public typically excludes the current
      // user's own models (server filters them out for "community" view).
      // This ensures the user sees their own public model immediately.
      if (model.isPublic == true) _publicModels.insert(0, saved);
      notifyListeners();
    } on ApiException catch (e) {
      _error = e.message;
    }
  }

  void setActiveModel(TrainedModel model) {
    _activeModel = model;
    notifyListeners();
  }

  // ── Linked pipeline selection setters ─────────────────────────

  /// Selects an original dataset as the pipeline starting point.
  /// Also clears any stale preprocessed-dataset selection that no
  /// longer belongs to this original dataset.
  void setSelectedOriginalDataset(DatasetOriginal dataset) {
    _selectedOriginalDataset = dataset;
    // Keep currentDataset in sync (used by preprocessing page).
    _currentDataset = dataset;
    // Clear the preprocessed selection if it no longer belongs
    // to the newly selected original.
    if (_selectedPreprocessedDataset != null &&
        _selectedPreprocessedDataset!.sourceDatasetId != dataset.id) {
      _selectedPreprocessedDataset = null;
    }
    _computeFeatureImportance(dataset);
    notifyListeners();
  }

  /// Selects a preprocessed dataset and also resolves + sets its
  /// source as the [selectedOriginalDataset] when possible.
  void setSelectedPreprocessedDataset(DatasetPreprocesed preprocessed) {
    _selectedPreprocessedDataset = preprocessed;
    // Also update currentDataset so pages that read it stay in sync.
    _currentDataset = preprocessed;
    // Resolve and set the originating original dataset.
    final srcId = preprocessed.sourceDatasetId;
    if (srcId.isNotEmpty) {
      try {
        _selectedOriginalDataset = _originalDatasets.firstWhere(
          (d) => d.id == srcId,
        );
      } catch (_) {}
    }
    notifyListeners();
  }

  /// Clears the preprocessed selection (e.g. when the user picks a
  /// different original dataset).
  void clearSelectedPreprocessedDataset() {
    _selectedPreprocessedDataset = null;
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
  // DATASETS — IMPORT FROM COMMUNITY
  // ─────────────────────────────────────────────

  /// Copies a public community dataset into the current user's own datasets.
  /// Returns the newly created [DatasetOriginal], or null on failure.
  Future<DatasetOriginal?> importCommunityDataset(
    DatasetOriginal community,
  ) async {
    final user = _authProvider.currentChercheur;
    if (user == null) throw Exception('Not authenticated');

    // 1. Fetch all rows from the community dataset
    final response = await DatasetService.getRows(
      community.path,
      limit: community.rowCount > 0 ? community.rowCount : 5000,
      offset: 0,
    );
    final rows = (response['rows'] as List? ?? [])
        .map((r) => Map<String, dynamic>.from(r as Map))
        .toList();

    // 2. Re-upload under the user's account with "(imported)" suffix
    final imported = await uploadDataset(
      name: '${community.name} (imported)',
      description: community.description.isNotEmpty
          ? community.description
          : 'Imported from community dataset by ${community.owner.name}',
      taskType: community.type,
      targetVariable: community.targetVariable,
      features: community.features,
      columnTypes: community.columnTypes,
      rows: rows,
      isPublic: false,
    );

    return imported;
  }

  // ─────────────────────────────────────────────
  // CURRENT DATASET
  // ─────────────────────────────────────────────

  void setCurrentDataset(Dataset dataset) {
    _currentDataset = dataset;
    // Keep the typed selections in sync.
    if (dataset is DatasetOriginal) {
      setSelectedOriginalDataset(dataset);
      return; // setSelectedOriginalDataset calls notifyListeners + _computeFeatureImportance
    } else if (dataset is DatasetPreprocesed) {
      setSelectedPreprocessedDataset(dataset);
      return; // setSelectedPreprocessedDataset calls notifyListeners
    }
    _computeFeatureImportance(dataset);
    notifyListeners();
  }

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

  void _computeFeatureImportance(Dataset dataset) {
    final features = List<String>.from(dataset.features);
    final String target;
    if (dataset is DatasetOriginal) {
      target = dataset.targetVariable;
    } else if (dataset is DatasetPreprocesed) {
      target = dataset.targetVariable;
    } else {
      target = '';
    }
    final predictors = features.where((f) => f != target).toList();
    if (predictors.isEmpty) {
      _featureImportance = [];
      return;
    }

    final Map<String, String> colTypes;
    if (dataset is DatasetOriginal) {
      colTypes = dataset.columnTypes;
    } else if (dataset is DatasetPreprocesed) {
      colTypes = dataset.columnTypes;
    } else {
      colTypes = {};
    }

    final scores = <String, double>{};
    for (int i = 0; i < predictors.length; i++) {
      final f = predictors[i];
      final raw = colTypes[f] ?? 'string';
      final isNumerical = raw == 'int' || raw == 'double';
      final base = isNumerical ? 0.25 : 0.05;
      final range = isNumerical ? 0.30 : 0.20;
      final jitter = ((f.hashCode.abs() + i * 31) % 1000) / 1000.0;
      scores[f] = base + jitter * range;
    }
    final maxScore = scores.values.reduce((a, b) => a > b ? a : b);
    if (maxScore > 0) {
      final factor = 0.45 / maxScore;
      for (final k in scores.keys) {
        scores[k] = scores[k]! * factor;
      }
    }
    final sorted = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    _featureImportance = sorted.take(8).toList();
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

  TrainedModel _mapModel(Map<String, dynamic> d) {
    return TrainedModel(
      id: d['id'].toString(),
      name: d['name'] ?? '',
      modelType: d['model_type'] ?? '',
      accuracy: (d['accuracy'] as num?)?.toDouble(),
      precision: (d['precision'] as num?)?.toDouble(),
      recall: (d['recall'] as num?)?.toDouble(),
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
