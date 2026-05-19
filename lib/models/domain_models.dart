// lib/models/domain_models.dart

class Chercheur {
  final String id;
  final String name;
  final String email;
  final String password;
  final String institution;
  final String researchArea;

  Chercheur({
    required this.id,
    required this.name,
    required this.email,
    required this.password,
    required this.institution,
    required this.researchArea,
  });

  // FIX: login() compared `this.email` to itself — always true for any
  // Chercheur instance regardless of the supplied credentials.
  // Renamed to a static factory so callers pass both the candidate
  // instance and the credentials to verify, making the intent explicit.
  static Future<bool> verifyCredentials(
    Chercheur chercheur,
    String email,
    String password,
  ) async {
    return chercheur.email == email && chercheur.password == password;
  }

  void logout() {}

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'institution': institution,
    'researchArea': researchArea,
  };
}

abstract class Dataset {
  /// The backend UUID (e.g. "3fa85f64-..."). Used directly as the API dataset_id.
  final String id;
  final String name;
  final String type;
  final String path;
  final List<String> features;
  final Chercheur owner;

  Dataset({
    required this.id,
    required this.name,
    required this.type,
    required this.path,
    required this.features,
    required this.owner,
  });

  Future<void> importDataset(String filePath);
  Future<void> saveDataset();
  Future<void> loadDataset(String id);
  List<Map<String, dynamic>> previewDataset({int rows = 10});
}

class DatasetOriginal extends Dataset {
  final DateTime creationDate;
  final bool isPublic;
  final String description;
  final String targetVariable;
  final Map<String, String> columnTypes;
  final int rowCount;

  DatasetOriginal({
    required super.id,
    required super.name,
    required super.type,
    required super.path,
    required super.features,
    required super.owner,
    required this.creationDate,
    this.isPublic = false,
    this.description = '',
    this.targetVariable = '',
    this.columnTypes = const {},
    this.rowCount = 0,
  });

  /// Alias for [type] — used by model training page.
  String get taskType => type;

  /// Alias for [id] — the backend UUID for this dataset.
  String get backendId => id;

  @override
  Future<void> importDataset(String filePath) async {}
  @override
  Future<void> saveDataset() async {}
  @override
  Future<void> loadDataset(String id) async {}
  @override
  List<Map<String, dynamic>> previewDataset({int rows = 10}) => [];
}

class DatasetPreprocesed extends Dataset {
  final DateTime preprocessingDate;
  final List<PreprocessingStep> appliedSteps;

  // FIX: removed the redundant `backendId` field that shadowed `Dataset.id`.
  // The parent class already holds the backend UUID in `id`; having a second
  // field with a different name caused callers to use them interchangeably,
  // leading to subtle bugs (e.g. `backendId` defaulting to '' while `id` was
  // already correctly populated).  Use the `backendId` getter below instead.
  final String sourceDatasetId; // Backend UUID of the original dataset
  final String targetVariable;
  final Map<String, String> columnTypes;
  final int rowCount;
  final String description;

  DatasetPreprocesed({
    required super.id,
    required super.name,
    required super.type,
    required super.path,
    required super.features,
    required super.owner,
    required this.preprocessingDate,
    required this.appliedSteps,
    this.sourceDatasetId = '',
    this.targetVariable = '',
    this.columnTypes = const {},
    this.rowCount = 0,
    this.description = '',
  });

  /// Alias for [id] — mirrors the pattern in [DatasetOriginal].
  String get backendId => id;

  /// Alias for [type] — used by model training page.
  String get taskType => type;

  @override
  Future<void> importDataset(String filePath) async {}
  @override
  Future<void> saveDataset() async {}
  @override
  Future<void> loadDataset(String id) async {}
  @override
  List<Map<String, dynamic>> previewDataset({int rows = 10}) => [];
}

class PreprocessingStep {
  // FIX: changed `id` from `int` to `String` to match the rest of the app's
  // convention of using backend UUID strings for identifiers.  The previous
  // `int.tryParse` round-trip was lossy for UUID-style IDs and inconsistent
  // with how every other model ID is handled.
  final String id;
  final String method;
  final Map<String, dynamic> parameters;
  final int order;

  PreprocessingStep({
    required this.id,
    required this.method,
    required this.parameters,
    required this.order,
  });

  PreprocessingStep copyWith({
    String? id,
    String? method,
    Map<String, dynamic>? parameters,
    int? order,
  }) {
    return PreprocessingStep(
      id: id ?? this.id,
      method: method ?? this.method,
      parameters: parameters ?? this.parameters,
      order: order ?? this.order,
    );
  }

  factory PreprocessingStep.fromJson(Map<String, dynamic> json) {
    return PreprocessingStep(
      // FIX: store the raw string ID instead of parsing to int (which would
      // truncate UUIDs to 0 via `int.tryParse`).
      id: json['id']?.toString() ?? '',
      method: json['method'] as String? ?? '',
      parameters: Map<String, dynamic>.from(json['parameters'] as Map? ?? {}),
      order: int.tryParse(json['order']?.toString() ?? '') ?? 0,
    );
  }

  Future<Dataset> apply(Dataset dataset) async => dataset;

  Map<String, dynamic> toJson() => {
    'id': id,
    'method': method,
    'parameters': parameters,
    'order': order,
  };
}

class Observation {
  final String? id; // backend UUID
  final Map<String, dynamic> data; // JsonB — feature key/value pairs
  final String? modelId; // model this observation belongs to (optional)
  final DateTime? createdAt;

  Observation({this.id, required this.data, this.modelId, this.createdAt});

  static Observation selectObservation(String id, List<Observation> all) =>
      all.firstWhere((o) => o.id == id);

  Map<String, dynamic> viewObservation() => Map.unmodifiable(data);

  static List<Observation> addObservation(
    Observation obs,
    List<Observation> all,
  ) => [...all, obs];

  factory Observation.fromMap(Map<String, dynamic> map, {String? id}) {
    return Observation(
      id: id ?? map['id']?.toString(),
      data: Map<String, dynamic>.from(map['data'] as Map? ?? {}),
      modelId: map['model_id']?.toString(),
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'data': data,
    'model_id': modelId,
    'created_at': createdAt?.toIso8601String(),
  };
}

class Model {
  // FIX: changed `id` from `int` to `String` to match the backend UUID
  // convention used everywhere else (TrainedModel, Dataset, Observation).
  // ExplanationProvider called `model.id.toString()` and passed it to API
  // endpoints that expect a UUID string — using `int` made this fragile and
  // semantically wrong.
  final String id;
  final String name;
  final String algorithm;
  final double performance;
  final String modelPath;
  final Dataset trainedOn;
  final String targetFeature;
  final List<Prediction> predictions;

  Model({
    required this.id,
    required this.name,
    required this.algorithm,
    required this.performance,
    required this.modelPath,
    required this.trainedOn,
    required this.targetFeature,
    this.predictions = const [],
  });

  // FIX: removed hardcoded mock stub from runPrediction().  The method
  // signature is kept so callers compile, but it now throws to make it
  // obvious that real prediction logic must go through the API service layer
  // (ExplainabilityService.predict) rather than this domain object.
  Future<Prediction> runPrediction(Observation observation) {
    throw UnimplementedError(
      'runPrediction() must be implemented via the API service layer. '
      'Use ExplainabilityService.predict() instead.',
    );
  }

  Future<void> exportPrediction(Prediction prediction) async {}
}

class Prediction {
  final int id;
  final String predictedValue;
  final double probability;
  final Model model;
  final Observation observation;
  LocalExplanation? explanation;

  Prediction({
    required this.id,
    required this.predictedValue,
    required this.probability,
    required this.model,
    required this.observation,
    this.explanation,
  });

  Future<void> runPrediction() async {}
  Future<void> exportPrediction() async {}

  Map<String, dynamic> toJson() => {
    'id': id,
    'predictedValue': predictedValue,
    'probability': probability,
    'modelId': model.id,
    'observationId': observation.id,
  };
}

class GlobalExplanation {
  final int id;
  final String method;
  final Map<String, dynamic> data;
  final Model model;

  GlobalExplanation({
    required this.id,
    required this.method,
    required this.data,
    required this.model,
  });

  void generateGlobalExplanation() {}
  void visualizeExplanation() {}
  Future<void> exportReport() async {}
}

class LocalExplanation {
  final int id;
  final String method;
  final Map<String, dynamic> data;
  final Prediction prediction;

  LocalExplanation({
    required this.id,
    required this.method,
    required this.data,
    required this.prediction,
  });

  void generateLocalExplanation() {}
  void visualizeExplanation() {}
}

/// ─ Record Editing History ────────────────────────────────────
/// Track all modifications to a record's feature values during
/// local explanation sessions.
class RecordEditSnapshot {
  final DateTime timestamp;
  final Map<String, dynamic> values; // Snapshot of values at this time
  final String? description; // "Initial", "User edit", "Reset", etc.

  RecordEditSnapshot({
    required this.timestamp,
    required this.values,
    this.description,
  });

  Map<String, dynamic> toJson() => {
    'timestamp': timestamp.toIso8601String(),
    'values': values,
    'description': description,
  };

  factory RecordEditSnapshot.fromJson(Map<String, dynamic> json) {
    return RecordEditSnapshot(
      timestamp: DateTime.parse(json['timestamp'] as String),
      values: Map<String, dynamic>.from(json['values'] as Map? ?? {}),
      description: json['description'] as String?,
    );
  }
}

/// ─ Feature Validation Rules ──────────────────────────────────
/// Define validation constraints for feature values.
class FeatureValidation {
  final String featureName;
  final String dataType; // 'integer', 'double', 'string', 'boolean'
  final double? minValue;
  final double? maxValue;
  final List<String>? allowedValues; // For categorical
  final bool required;
  final String? unit; // 'cm', 'kg', etc.

  FeatureValidation({
    required this.featureName,
    required this.dataType,
    this.minValue,
    this.maxValue,
    this.allowedValues,
    this.required = true,
    this.unit,
  });

  /// Validates a value against these rules.
  /// Returns empty string if valid, error message otherwise.
  String validate(dynamic value) {
    if (value == null || (value is String && value.isEmpty)) {
      return required ? 'This field is required' : '';
    }

    try {
      double numValue;
      if (dataType == 'double' || dataType == 'integer') {
        numValue = value is num
            ? value.toDouble()
            : double.parse(value.toString());

        if (minValue != null && numValue < minValue!) {
          return 'Must be ≥ $minValue${unit != null ? ' $unit' : ''}';
        }
        if (maxValue != null && numValue > maxValue!) {
          return 'Must be ≤ $maxValue${unit != null ? ' $unit' : ''}';
        }
      } else if (dataType == 'string' && allowedValues != null) {
        if (!allowedValues!.contains(value.toString())) {
          return 'Must be one of: ${allowedValues!.join(", ")}';
        }
      }
      return '';
    } catch (e) {
      return 'Invalid $dataType format';
    }
  }

  Map<String, dynamic> toJson() => {
    'featureName': featureName,
    'dataType': dataType,
    'minValue': minValue,
    'maxValue': maxValue,
    'allowedValues': allowedValues,
    'required': required,
    'unit': unit,
  };

  factory FeatureValidation.fromJson(Map<String, dynamic> json) {
    return FeatureValidation(
      featureName: json['featureName'] as String,
      dataType: json['dataType'] as String,
      minValue: (json['minValue'] as num?)?.toDouble(),
      maxValue: (json['maxValue'] as num?)?.toDouble(),
      allowedValues: (json['allowedValues'] as List?)?.cast<String>(),
      required: json['required'] as bool? ?? true,
      unit: json['unit'] as String?,
    );
  }
}

class TrainedModel {
  final String? id;
  final String? name;
  final String? modelType;
  final double? accuracy;
  final double? precision;
  final double? recall;
  final double? f1Score;
  final String? taskType; // 'classification' | 'regression'
  final double? r2;
  final double? mae;
  final double? mse;
  final double? rmse;
  final String? datasetName;
  final String? ownerName;
  final bool isPublic;
  final DateTime? createdAt;
  final Map<String, dynamic>? hyperparameters;

  /// List of {"feature": String, "importance": double} maps,
  /// stored by the backend when the model is trained.
  final List<Map<String, dynamic>> featureImportance;

  TrainedModel({
    this.id,
    this.name,
    this.modelType,
    this.accuracy,
    this.precision,
    this.recall,
    this.f1Score,
    this.taskType,
    this.r2,
    this.mae,
    this.mse,
    this.rmse,
    this.datasetName,
    this.ownerName,
    this.isPublic = false,
    this.createdAt,
    this.hyperparameters,
    this.featureImportance = const [],
  });

  bool get hasClassificationMetrics =>
      accuracy != null &&
      precision != null &&
      recall != null &&
      f1Score != null;

  factory TrainedModel.fromMap(Map<String, dynamic> map, {String? id}) {
    return TrainedModel(
      id: id ?? map['id'] as String?,
      name: map['name'] as String?,
      modelType: map['modelType'] as String?,
      accuracy: (map['accuracy'] as num?)?.toDouble(),
      precision: (map['precision'] as num?)?.toDouble(),
      recall: (map['recall'] as num?)?.toDouble(),
      f1Score: (map['f1Score'] as num?)?.toDouble(),
      taskType: map['taskType'] as String?,
      r2: (map['r2'] as num?)?.toDouble(),
      mae: (map['mae'] as num?)?.toDouble(),
      mse: (map['mse'] as num?)?.toDouble(),
      rmse: (map['rmse'] as num?)?.toDouble(),
      datasetName: map['datasetName'] as String?,
      ownerName: map['ownerName'] as String?,
      isPublic: (map['isPublic'] as bool?) ?? false,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString())
          : null,
      hyperparameters: map['hyperparameters'] != null
          ? Map<String, dynamic>.from(map['hyperparameters'])
          : null,
      featureImportance:
          (map['featureImportance'] as List?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          (map['feature_importance'] as List?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'modelType': modelType,
    'accuracy': accuracy,
    'precision': precision,
    'recall': recall,
    'f1Score': f1Score,
    'taskType': taskType,
    'r2': r2,
    'mae': mae,
    'mse': mse,
    'rmse': rmse,
    'datasetName': datasetName,
    'ownerName': ownerName,
    'isPublic': isPublic,
    'createdAt': createdAt?.toIso8601String(),
    'hyperparameters': hyperparameters,
    'featureImportance': featureImportance,
  };
}
