import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────────────────────────
// CONFIG
// ─────────────────────────────────────────────
class ApiConfig {
  static const String baseUrl = 'http://127.0.0.1:8000';
  // Flutter web  → 127.0.0.1
  // Android emu  → 10.0.2.2
  // Real device  → your machine's LAN IP e.g. 192.168.x.x

  static bool _isHealthy = false;
  static DateTime? _lastCheck;
  static const Duration _cacheDuration = Duration(seconds: 30);

  static Future<bool> checkHealth() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(seconds: 5));
      _isHealthy = res.statusCode == 200;
    } catch (_) {
      _isHealthy = false;
    }
    _lastCheck = DateTime.now();
    return _isHealthy;
  }

  static Future<bool> isApiAvailable() async {
    final now = DateTime.now();
    if (_lastCheck != null && now.difference(_lastCheck!) < _cacheDuration) {
      return _isHealthy;
    }
    return checkHealth();
  }
}

// ─────────────────────────────────────────────
// TOKEN STORAGE  — persisted with shared_preferences
// ─────────────────────────────────────────────
class TokenStorage {
  static const _key = 'auth_token';
  static String? _cachedToken;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _cachedToken = prefs.getString(_key);
  }

  static Future<void> save(String token) async {
    _cachedToken = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, token);
  }

  static String? get() => _cachedToken;

  static Future<void> clear() async {
    _cachedToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

// ─────────────────────────────────────────────
// BASE CLIENT
// ─────────────────────────────────────────────
class ApiClient {
  static Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (TokenStorage.get() != null)
      'Authorization': 'Bearer ${TokenStorage.get()}',
  };

  static Future<dynamic> get(
    String path, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    try {
      final res = await http
          .get(Uri.parse('${ApiConfig.baseUrl}$path'), headers: _headers)
          .timeout(timeout);
      return _handle(res);
    } on TimeoutException catch (_) {
      // Use a path-aware message so dataset/model endpoints don't wrongly
      // blame SAGE/PFI/SHAP when they are the ones that timed out.
      final isXai =
          path.contains('/feature-importance') ||
          path.contains('/explain/') ||
          path.contains('/shap-dependence');
      throw ApiException(
        504,
        isXai
            ? 'Request timed out after \${timeout.inSeconds}s. '
                  'The XAI computation (SAGE/PFI/SHAP) may still be running on '
                  'the server. Try again in a moment or reduce the dataset size.'
            : 'Request timed out after \${timeout.inSeconds}s. '
                  'The server is taking too long to respond. '
                  'Please try again — if the problem persists the server may be '
                  'busy with a background computation.',
      );
    } catch (e) {
      final errorStr = e.toString();
      if (errorStr.contains('SocketException') ||
          errorStr.contains('Connection refused') ||
          errorStr.contains('Failed to fetch')) {
        throw ApiException(
          503,
          'Cannot connect to backend at ${ApiConfig.baseUrl}. '
          'Please check the server is running.',
        );
      }
      rethrow;
    }
  }

  static Future<dynamic> post(
    String path,
    Map<String, dynamic> body, {
    Duration timeout = const Duration(seconds: 120),
  }) async {
    try {
      final jsonBody = jsonEncode(body);
      final res = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}$path'),
            headers: _headers,
            body: jsonBody,
          )
          .timeout(timeout);
      return _handle(res);
    } on TimeoutException catch (_) {
      throw ApiException(
        504,
        'Connection timeout. Backend server at ${ApiConfig.baseUrl} is not responding. '
        'Please ensure the backend service is running and accessible. '
        'For Android emulator, update .env to use 10.0.2.2 instead of 127.0.0.1. '
        'For real devices, use your machine\'s LAN IP address.',
      );
    } catch (e) {
      final errorStr = e.toString();
      if (errorStr.contains('SocketException') ||
          errorStr.contains('Connection refused') ||
          errorStr.contains('Failed to fetch')) {
        throw ApiException(
          503,
          'Cannot connect to backend server at ${ApiConfig.baseUrl}. '
          'Please check:\n'
          '1. Backend service is running (e.g., python -m uvicorn main:app --host 0.0.0.0 --port 8000)\n'
          '2. Correct hostname: Use 127.0.0.1 for web, 10.0.2.2 for Android emulator, or your LAN IP for real devices\n'
          '3. Firewall/network settings allow connection\n\n'
          'Original error: $errorStr',
        );
      } else if (errorStr.contains('Invalid argument') ||
          errorStr.contains('string')) {
        throw ApiException(
          400,
          'Request payload too large. This can happen with very large datasets. '
          'Try preprocessing fewer features or a smaller dataset.',
        );
      }
      rethrow;
    }
  }

  static Future<dynamic> put(String path, {Map<String, dynamic>? body}) async {
    final res = await http
        .put(
          Uri.parse('${ApiConfig.baseUrl}$path'),
          headers: _headers,
          body: body != null ? jsonEncode(body) : null,
        )
        .timeout(const Duration(seconds: 30));
    return _handle(res);
  }

  static Future<dynamic> delete(String path) async {
    final res = await http
        .delete(Uri.parse('${ApiConfig.baseUrl}$path'), headers: _headers)
        .timeout(const Duration(seconds: 30));
    return _handle(res);
  }

  static dynamic _handle(http.Response res) {
    if (res.statusCode == 401) {
      TokenStorage.clear();
      throw ApiException(401, 'Session expired. Please log in again.');
    }
    if (res.body.isEmpty) {
      if (res.statusCode >= 200 && res.statusCode < 300) return {};
      throw ApiException(res.statusCode, 'Empty response');
    }
    final data = jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    final detail = data['detail'] ?? 'Unknown error';
    throw ApiException(res.statusCode, detail.toString());
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String message;
  ApiException(this.statusCode, this.message);

  @override
  String toString() => 'ApiException($statusCode): $message';
}

// ─────────────────────────────────────────────
// AUTH SERVICE
// ─────────────────────────────────────────────
class AuthService {
  static Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String name,
    required String institution,
    required String researchArea,
  }) async {
    final data = await ApiClient.post('/auth/register', {
      'email': email,
      'password': password,
      'name': name,
      'institution': institution,
      'research_area': researchArea,
    });
    if (data['access_token'] != null) {
      await TokenStorage.save(data['access_token']);
    }
    return data;
  }

  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final data = await ApiClient.post('/auth/login', {
      'email': email,
      'password': password,
    });
    await TokenStorage.save(data['access_token']);
    return data;
  }

  static Future<void> logout() => TokenStorage.clear();

  static bool get isLoggedIn => TokenStorage.get() != null;
}

// ─────────────────────────────────────────────
// DATASET SERVICE
// ─────────────────────────────────────────────
class DatasetService {
  /// Converts every cell value to a JSON-safe primitive.
  /// Fixes TextSpan crash when uploading Excel files with rich-text cells.
  static dynamic _sanitizeValue(dynamic v) {
    if (v == null) return null;
    if (v is String || v is int || v is double || v is bool) return v;
    if (v is DateTime) return v.toIso8601String();
    try {
      // TextSpan has toPlainText()
      return (v as dynamic).toPlainText() as String;
    } catch (_) {
      return v.toString();
    }
  }

  static List<Map<String, dynamic>> _sanitizeRows(
    List<Map<String, dynamic>> rows,
  ) {
    return rows
        .map(
          (row) =>
              row.map((key, value) => MapEntry(key, _sanitizeValue(value))),
        )
        .toList();
  }

  static Future<Map<String, dynamic>> uploadDataset({
    required String name,
    required String description,
    required String taskType,
    String? targetVariable,
    required List<String> features,
    required Map<String, String> columnTypes,
    required int rowCount,
    required List<Map<String, dynamic>> rows,
    bool isPublic = false,
  }) async {
    return await ApiClient.post('/datasets/upload', {
      'name': name,
      'description': description,
      'task_type': taskType,
      'target_variable': targetVariable,
      'features': features,
      'column_types': columnTypes,
      'row_count': rowCount,
      'rows': _sanitizeRows(rows),
      'is_public': isPublic,
    }, timeout: const Duration(seconds: 300));
  }

  static Future<List<dynamic>> getMyDatasets() async {
    return await ApiClient.get('/datasets/my');
  }

  static Future<List<dynamic>> getPublicDatasets() async {
    return await ApiClient.get('/datasets/public');
  }

  static Future<Map<String, dynamic>> getRows(
    String datasetId, {
    int limit = 100000,
    int offset = 0,
  }) async {
    return await ApiClient.get(
      '/datasets/$datasetId/rows?limit=$limit&offset=$offset',
    );
  }

  static Future<Map<String, dynamic>> getPreprocessedRows(
    String datasetId, {
    int limit = 1000,
    int offset = 0,
  }) async {
    return await ApiClient.get(
      '/datasets/preprocessed/$datasetId/rows?limit=$limit&offset=$offset',
    );
  }

  static Future<void> updateTarget(String datasetId, String target) async {
    await ApiClient.put(
      '/datasets/$datasetId/target?target=${Uri.encodeComponent(target)}',
    );
  }

  static Future<void> updateTaskType(String datasetId, String taskType) async {
    await ApiClient.put(
      '/datasets/$datasetId/task_type',
      body: {'task_type': taskType},
    );
  }

  static Future<void> deleteDataset(String datasetId) async {
    await ApiClient.delete('/datasets/$datasetId');
  }

  static Future<Map<String, dynamic>> preprocessDataset({
    required String sourceDatasetId,
    required List<Map<String, dynamic>> steps,
    required String targetVariable,
    required List<String> selectedFeatures,
    List<String> droppedFeatures =
        const [], // excluded post-preprocessing & from training
    String? newName,
    @Deprecated('Not forwarded to backend; server computes this itself.')
    List<Map<String, dynamic>> processedRows = const [],
    @Deprecated('Not forwarded to backend; server computes this itself.')
    List<String> newFeatures = const [],
    @Deprecated('Not forwarded to backend; server computes this itself.')
    Map<String, String> newColumnTypes = const {},
  }) async {
    return await ApiClient.post(
      '/datasets/preprocess',
      {
        'source_dataset_id': sourceDatasetId,
        'steps': steps,
        'target_variable': targetVariable,
        'selected_features': selectedFeatures,
        'dropped_features':
            droppedFeatures, // backend drops these after preprocessing
        'new_name': newName,
      },
      timeout: const Duration(
        seconds: 300,
      ), // 5 minutes for preprocessing (local + backend computation)
    );
  }

  static Future<List<dynamic>> getMyPreprocessed({int limit = 100}) async {
    return await ApiClient.get('/datasets/preprocessed/my?limit=$limit');
  }

  static Future<void> renamePreprocessed(
    String datasetId,
    String newName,
  ) async {
    await ApiClient.put(
      '/datasets/preprocessed/$datasetId/rename',
      body: {'name': newName},
    );
  }
}

// ─────────────────────────────────────────────
// MODEL SERVICE
// ─────────────────────────────────────────────
class ModelService {
  static Future<Map<String, dynamic>> trainModel({
    required String datasetId,
    required String algorithm,
    required String targetVariable,
    required double trainSplit,
    String taskType = 'classification',
    Map<String, dynamic>? hyperparameters,
    List<String> featureColumns = const [],
    String? name,
    String? description,
    bool isPublic = false,
  }) async {
    return await ApiClient.post('/models/train', {
      'dataset_id': datasetId,
      'algorithm': algorithm,
      'target_variable': targetVariable,
      'train_split': trainSplit,
      'task_type': taskType,
      'hyperparameters': hyperparameters ?? {},
      'feature_columns': featureColumns,
      'name': name ?? '',
      'description': description ?? '',
      'is_public': isPublic,
    });
  }

  static Future<void> updateModel(
    String modelId, {
    String? name,
    String? description,
    bool? isPublic,
    double? accuracy,
    double? precision,
    double? recall,
    double? f1Score,
    String? taskType,
    double? r2,
    double? mae,
    double? mse,
    double? rmse,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name;
    if (description != null) body['description'] = description;
    if (isPublic != null) body['is_public'] = isPublic;
    if (accuracy != null) body['accuracy'] = accuracy;
    if (precision != null) body['precision'] = precision;
    if (recall != null) body['recall'] = recall;
    if (f1Score != null) body['f1_score'] = f1Score;
    if (taskType != null) body['task_type'] = taskType;
    if (r2 != null) body['r2'] = r2;
    if (mae != null) body['mae'] = mae;
    if (mse != null)         body['mse'] = mse;
    if (rmse != null) body['rmse'] = rmse;
    await ApiClient.put('/models/$modelId', body: body);
  }

  static Future<Map<String, dynamic>> saveModel({
    required String name,
    required String description,
    required String modelType,
    required double accuracy,
    required String datasetName,
    bool isPublic = false,
    Map<String, dynamic>? hyperparameters,
    double? precision,
    double? recall,
    double? f1Score,
    String? taskType,
    double? r2,
    double? mae,
    double? rmse,
  }) async {
    final body = <String, dynamic>{
      'name': name,
      'description': description,
      'model_type': modelType,
      'accuracy': accuracy,
      'dataset_name': datasetName,
      'is_public': isPublic,
    };
    if (hyperparameters != null) body['hyperparameters'] = hyperparameters;
    if (precision != null) body['precision'] = precision;
    if (recall != null) body['recall'] = recall;
    if (f1Score != null) body['f1_score'] = f1Score;
    if (taskType != null) body['task_type'] = taskType;
    if (r2 != null) body['r2'] = r2;
    if (mae != null) body['mae'] = mae;
    if (rmse != null) body['rmse'] = rmse;
    return await ApiClient.post('/models/save', body);
  }

  static Future<List<dynamic>> getMyModels() async {
    return await ApiClient.get('/models/my');
  }

  static Future<List<dynamic>> getPublicModels() async {
    return await ApiClient.get('/models/public');
  }

  static Future<void> deleteModel(String modelId) async {
    await ApiClient.delete('/models/$modelId');
  }

  static Future<Map<String, dynamic>> predict({
    required String modelId,
    required Map<String, dynamic> observation,
  }) async {
    return await ApiClient.post('/models/predict', {
      'model_id': modelId,
      'observation': observation,
    });
  }
}

// ─────────────────────────────────────────────
// OBSERVATION SERVICE
// ─────────────────────────────────────────────
class ObservationService {
  static Future<Map<String, dynamic>> addObservation({
    required String modelId,
    required Map<String, dynamic> data,
  }) async {
    return await ApiClient.post('/observations', {
      'model_id': modelId,
      'data': data,
    });
  }

  static Future<Map<String, dynamic>> getObservations(String modelId) async {
    final raw = await ApiClient.get('/observations?model_id=$modelId');
    // Backend returns { feature_cols: [...], samples: [...] }.
    // Normalise in case an older server returns a bare List.
    if (raw is List) {
      return {'samples': raw, 'feature_cols': <String>[]};
    }
    return raw as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> getObservation(String id) async {
    return await ApiClient.get('/observations/$id');
  }

  static Future<void> deleteObservation(String id) async {
    await ApiClient.delete('/observations/$id');
  }
}

// ─────────────────────────────────────────────
// USER SERVICE
// ─────────────────────────────────────────────
class UserService {
  static Future<Map<String, dynamic>> getProfile() async {
    return await ApiClient.get('/users/profile');
  }

  static Future<Map<String, dynamic>> updateProfile({
    String? name,
    String? institution,
    String? researchArea,
    String? bio,
    String? orcid,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name;
    if (institution != null) body['institution'] = institution;
    if (researchArea != null) body['research_area'] = researchArea;
    if (bio != null) body['bio'] = bio;
    if (orcid != null) body['orcid'] = orcid;
    return await ApiClient.put('/users/profile', body: body);
  }

  static Future<Map<String, dynamic>> updateEmail({
    required String newEmail,
    required String password,
  }) async {
    return await ApiClient.put(
      '/users/email',
      body: {'new_email': newEmail, 'password': password},
    );
  }

  static Future<void> deleteAccount({required String password}) async {
    await ApiClient.post('/users/delete', {'password': password});
  }

  static Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await ApiClient.put(
      '/users/profile/password',
      body: {'current_password': currentPassword, 'new_password': newPassword},
    );
  }
}

// ─────────────────────────────────────────────
// EXPLAINABILITY SERVICE
// ─────────────────────────────────────────────
class ExplainabilityService {
  // ── Global: native / SHAP importance ─────────────────────────────────────

  /// GET /models/{modelId}/feature-importance
  ///
  /// Returns the model-native (tree importance / coef) or SHAP mean |φ|
  /// importances. No background data needed – the router attaches it.
  static Future<Map<String, dynamic>> getFeatureImportanceNative({
    required String modelId,
  }) async {
    return await ApiClient.get('/models/$modelId/feature-importance');
  }

  /// Alias for [getFeatureImportanceNative] kept for backwards compatibility.
  static Future<Map<String, dynamic>> getFeatureImportance({
    required String modelId,
  }) => getFeatureImportanceNative(modelId: modelId);

  // ── Global: SAGE ──────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> getFeatureImportanceSage({
    required String modelId,
    String datasetType = 'original',
  }) async {
    return await ApiClient.get(
      '/models/$modelId/feature-importance/sage?dataset_type=$datasetType',
      timeout: const Duration(minutes: 5),
    );
  }

  // ── Global: PFI ───────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> getFeatureImportancePfi({
    required String modelId,
    int nRepeats = 10,
    String datasetType = 'original',
  }) async {
    return await ApiClient.get(
      '/models/$modelId/feature-importance/pfi?n_repeats=$nRepeats&dataset_type=$datasetType',
      timeout: const Duration(minutes: 5),
    );
  }

  // ── Global: SHAP Dependence plot ──────────────────────────────────────────

  static Future<Map<String, dynamic>> getShapDependence({
    required String modelId,
    required String feature,
    String? interactionFeature,
    String datasetType = 'original',
  }) async {
    var url =
        '/models/$modelId/shap-dependence?feature=${Uri.encodeComponent(feature)}&dataset_type=$datasetType';
    if (interactionFeature != null) {
      url += '&interaction_feature=${Uri.encodeComponent(interactionFeature)}';
    }
    return await ApiClient.get(url, timeout: const Duration(minutes: 3));
  }

  /// Alias for [getShapDependence] using the uppercase acronym spelling.
  static Future<Map<String, dynamic>> getSHAPDependence({
    required String modelId,
    required String feature,
    String? interactionFeature,
    String datasetType = 'original',
  }) => getShapDependence(
    modelId: modelId,
    feature: feature,
    interactionFeature: interactionFeature,
    datasetType: datasetType,
  );

  // ── Local: SHAP explanation ───────────────────────────────────────────────

  static Future<Map<String, dynamic>> explainLocal({
    required String modelId,
    required Map<String, dynamic> observation,
    List<Map<String, dynamic>>? backgroundRows,
    int numFeatures = 10,
  }) async {
    return await ApiClient.post('/models/$modelId/explain/local', {
      'observation': observation,
      'background_rows': ?backgroundRows,
      'num_features': numFeatures,
    });
  }

  // ── Local: LIME explanation ───────────────────────────────────────────────

  static Future<Map<String, dynamic>> explainLocalLime({
    required String modelId,
    required Map<String, dynamic> observation,
    List<Map<String, dynamic>>? backgroundRows,
    int numFeatures = 10,
  }) async {
    return await ApiClient.post('/models/$modelId/explain/local/lime', {
      'observation': observation,
      'background_rows': ?backgroundRows,
      'num_features': numFeatures,
    });
  }

  // ── Predict ───────────────────────────────────────────────────────────────

  /// POST /models/{modelId}/predict
  /// Sends preprocessed feature values and returns {"prediction": <value>}.
  static Future<Map<String, dynamic>> predict({
    required String modelId,
    required Map<String, dynamic> observation,
  }) async {
    return await ApiClient.post('/models/$modelId/predict', {
      'observation': observation,
    });
  }

  // ── Observations for a model (Local tab) ──────────────────────────────────

  /// Fetches observations for the Local Explanation tab.
  ///
  /// Strategy (in order):
  ///   1. GET /models/{modelId}/observations  — model-scoped endpoint
  ///   2. GET /observations?dataset_id={datasetId}  — dataset-scoped fallback
  ///      (used when model_id is NULL in the observations table, i.e. rows were
  ///       stored via dataset_id rather than model_id)
  ///   3. GET /observations?model_id={modelId}  — legacy fallback
  ///
  /// All shapes (List or Map) are normalised to { 'samples': [...], 'feature_cols': [...] }.
  static Future<Map<String, dynamic>> getModelObservations({
    required String modelId,
    String? datasetId,
    int limit = 100,
  }) async {
    // Helper: normalise any raw response to { samples, feature_cols }.
    Map<String, dynamic> normalise(dynamic raw) {
      if (raw is List) {
        debugPrint(
          '📥 [Observations] List(\${raw.length}) → wrapping as samples',
        );
        return {'samples': raw, 'feature_cols': <String>[]};
      }
      if (raw is Map<String, dynamic>) return raw;
      debugPrint('📥 [Observations] unexpected type: \${raw.runtimeType}');
      return {'samples': <dynamic>[], 'feature_cols': <String>[]};
    }

    bool isEmpty(Map<String, dynamic> m) {
      final s = m['samples'];
      return s == null || (s is List && s.isEmpty);
    }

    // 1. Model-scoped endpoint.
    try {
      final raw = await ApiClient.get(
        '/models/$modelId/observations?limit=$limit',
        timeout: const Duration(seconds: 30),
      );
      final result = normalise(raw);
      debugPrint(
        '📥 [Observations] /models route → \${(result["samples"] as List?)?.length ?? 0} rows',
      );
      if (!isEmpty(result)) return result;
    } catch (e) {
      debugPrint('📥 [Observations] /models route failed: $e');
    }

    // 2. Dataset-scoped fallback (covers NULL model_id rows).
    if (datasetId != null && datasetId.isNotEmpty) {
      try {
        final raw = await ApiClient.get(
          '/observations?dataset_id=$datasetId&limit=$limit',
          timeout: const Duration(seconds: 30),
        );
        final result = normalise(raw);
        debugPrint(
          '📥 [Observations] /observations?dataset_id route → \${(result["samples"] as List?)?.length ?? 0} rows',
        );
        if (!isEmpty(result)) return result;
      } catch (e) {
        debugPrint(
          '📥 [Observations] /observations?dataset_id route failed: $e',
        );
      }
    }

    // 3. Legacy model_id query param fallback.
    try {
      final raw = await ApiClient.get(
        '/observations?model_id=$modelId&limit=$limit',
        timeout: const Duration(seconds: 30),
      );
      final result = normalise(raw);
      debugPrint(
        '📥 [Observations] /observations?model_id route → \${(result["samples"] as List?)?.length ?? 0} rows',
      );
      return result;
    } catch (e) {
      debugPrint('📥 [Observations] all routes failed: $e');
      return {'samples': <dynamic>[], 'feature_cols': <String>[]};
    }
  }

  // ── Auto-fill observations from dataset rows ──────────────────────────────

  /// POST /models/{modelId}/observations/fill
  ///
  /// Bulk-inserts all dataset rows into the observations table for this model,
  /// keyed by their 1-based index as num_enregistrement.
  /// Idempotent — already-existing rows are skipped automatically.
  ///
  /// Returns { inserted, skipped, total_in_dataset }.
  static Future<Map<String, dynamic>> fillObservations({
    required String modelId,
    int limit = 500,
  }) async {
    return await ApiClient.post(
      '/models/$modelId/observations/fill?limit=$limit',
      {},
      timeout: const Duration(seconds: 60),
    );
  }

  /// Upload preprocessed dataset and generate explainability graphs
  static Future<Map<String, dynamic>> uploadPreprocessedForExplainability({
    required String modelId,
    required String preprocessedDatasetId,
  }) async {
    try {
      final response = await ApiClient.post(
        '/models/$modelId/explainability/upload-dataset',
        {'preprocessedDatasetId': preprocessedDatasetId},
      );
      // Returns: { featureImportance, dependenceData, observations }
      return response;
    } catch (e) {
      debugPrint('Error uploading preprocessed data: $e');
      rethrow;
    }
  }

  /// Generate local explanation for specific observation instance
  static Future<Map<String, dynamic>> getLocalExplanation({
    required String modelId,
    required int observationId, // numero d'enregistrement
    required String method, // SHAP, LIME, etc.
  }) async {
    try {
      final response = await ApiClient.get(
        '/models/$modelId/explainability/local/$observationId?method=$method',
      );
      // Returns: { observation, prediction, shapValues, lime, etc. }
      return response;
    } catch (e) {
      debugPrint('Error fetching local explanation: $e');
      rethrow;
    }
  }

  /// Get local SHAP explanation for an observation
  static Future<Map<String, dynamic>> explainObservationShap({
    required String modelId,
    required int recordId,
  }) async {
    try {
      final response = await ApiClient.post('/models/$modelId/explain/local', {
        'record_id': recordId,
      });
      // Safe values: NaN/Inf already converted to 0.0 by backend
      return response;
    } catch (e) {
      debugPrint('Error explaining observation (SHAP): $e');
      rethrow;
    }
  }

  /// Get local LIME explanation for an observation
  static Future<Map<String, dynamic>> explainObservationLime({
    required String modelId,
    required int recordId,
  }) async {
    try {
      final response = await ApiClient.post(
        '/models/$modelId/explain/local/lime',
        {'record_id': recordId},
      );
      // Safe values: NaN/Inf already converted to 0.0 by backend
      return response;
    } catch (e) {
      debugPrint('Error explaining observation (LIME): $e');
      rethrow;
    }
  }

  /// Fetch a specific observation by num_enregistrement from the backend.
  /// Returns the observation data with feature values from the database.
  ///
  /// GET /models/{modelId}/observations/by-num-enregistrement/{numEnregistrement}
  /// Returns: { observation_id, num_enregistrement, data: { feature1: value1, ... } }
  /// Fetch a single observation by its num_enregistrement (row number).
  ///
  /// Tries three routes in order so it works regardless of which version
  /// of the backend is deployed:
  ///   1. GET /models/{id}/observations/by-num?num_enregistrement={N}   ← current backend
  ///   2. GET /observations/single?model_id={id}&num_enregistrement={N}
  ///   3. GET /models/{id}/observations — full list, pick matching row
  ///
  /// Always returns a single { observation_id, num_enregistrement, data } map
  /// (extracted from the { feature_cols, samples } envelope if needed).
  static Future<Map<String, dynamic>> getObservationByNumEnregistrement({
    required String modelId,
    required int numEnregistrement,
  }) async {
    // Helper: extract first sample from { feature_cols, samples } envelope.
    Map<String, dynamic>? extractSample(dynamic raw) {
      if (raw is Map<String, dynamic>) {
        final samples = raw['samples'];
        if (samples is List && samples.isNotEmpty) {
          return Map<String, dynamic>.from(samples.first as Map);
        }
        // Already a flat observation map (no envelope)
        if (raw.containsKey('data') || raw.containsKey('observation_id')) {
          return raw;
        }
      }
      return null;
    }

    // 1. Primary route: /models/{modelId}/observations/by-num?num_enregistrement={N}
    try {
      final raw = await ApiClient.get(
        '/models/$modelId/observations/by-num?num_enregistrement=$numEnregistrement',
        timeout: const Duration(seconds: 30),
      );
      final sample = extractSample(raw);
      if (sample != null) {
        debugPrint(
          'getObservationByNumEnregistrement: route 1 OK '
          '(num=$numEnregistrement)',
        );
        return sample;
      }
    } catch (e) {
      debugPrint(
        'getObservationByNumEnregistrement: route 1 failed ($e), trying route 2 (fallback)',
      );
    }

    // 2. Fallback: /observations/single?model_id={id}&num_enregistrement={N}
    try {
      final raw = await ApiClient.get(
        '/observations/single'
        '?model_id=$modelId'
        '&num_enregistrement=$numEnregistrement',
        timeout: const Duration(seconds: 30),
      );
      final sample = extractSample(raw);
      if (sample != null) {
        debugPrint(
          'getObservationByNumEnregistrement: route 2 OK '
          '(num=$numEnregistrement)',
        );
        return sample;
      }
    } catch (e) {
      debugPrint(
        'getObservationByNumEnregistrement: route 2 failed ($e), trying route 3',
      );
    }

    // 3. Last resort: fetch all observations and find matching row.
    try {
      final raw = await ApiClient.get(
        '/models/$modelId/observations?limit=500',
        timeout: const Duration(seconds: 30),
      );
      if (raw is Map<String, dynamic>) {
        final samples = raw['samples'] as List<dynamic>? ?? [];
        final match = samples.cast<Map<String, dynamic>>().firstWhere(
          (s) => s['num_enregistrement'] == numEnregistrement,
          orElse: () => samples.isNotEmpty
              ? Map<String, dynamic>.from(samples.first as Map)
              : <String, dynamic>{},
        );
        if (match.isNotEmpty) {
          debugPrint(
            'getObservationByNumEnregistrement: route 3 OK '
            '(num=$numEnregistrement)',
          );
          return match;
        }
      }
    } catch (e) {
      debugPrint('getObservationByNumEnregistrement: all routes failed: $e');
    }

    throw ApiException(
      404,
      'Observation with num_enregistrement=$numEnregistrement not found '
      'for model $modelId.',
    );
  }
}