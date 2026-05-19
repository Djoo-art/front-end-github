import 'package:flutter/material.dart';
import '../models/domain_models.dart';
import '../services/api_service.dart';

// ── Method scope constants ─────────────────────────────────────
// Keep in sync with XAIMethod enum in explainability_page.dart.
const _globalMethods = {'SAGE', 'PFI'};
const _localMethods = {'SHAP', 'LIME'};

class ExplanationProvider extends ChangeNotifier {
  // ── State ──────────────────────────────────────────────────────
  GlobalExplanation? _globalExplanation;
  LocalExplanation? _localExplanation;
  bool _isLoadingGlobal = false;
  bool _isLoadingLocal = false;
  String? _globalError;
  String? _localError;

  // ── Getters ───────────────────────────────────────────────────
  GlobalExplanation? get globalExplanation => _globalExplanation;
  LocalExplanation? get localExplanation => _localExplanation;
  bool get isLoadingGlobal => _isLoadingGlobal;
  bool get isLoadingLocal => _isLoadingLocal;
  String? get globalError => _globalError;
  String? get localError => _localError;
  bool get isLoading => _isLoadingGlobal || _isLoadingLocal;

  // ── Global explanation (SAGE / PFI) ──────────────────────────

  /// Calls the real backend XAI endpoint based on [method]:
  ///   SAGE → GET /models/{id}/feature-importance/sage
  ///   PFI  → GET /models/{id}/feature-importance/pfi
  Future<GlobalExplanation?> generateGlobalExplanation(
    Model model,
    String method,
  ) async {
    assert(
      _globalMethods.contains(method.toUpperCase()),
      'generateGlobalExplanation called with non-global method "$method". '
      'Expected one of: $_globalMethods',
    );

    _isLoadingGlobal = true;
    _globalError = null;
    notifyListeners();

    try {
      final modelId = model.id.toString();
      final methodUpper = method.toUpperCase();

      Map<String, dynamic> response;

      if (methodUpper == 'SAGE') {
        response = await ExplainabilityService.getFeatureImportanceSage(
          modelId: modelId,
          datasetType:
              'preprocessed', // global XAI always uses the preprocessed dataset
        );
      } else {
        // PFI
        response = await ExplainabilityService.getFeatureImportancePfi(
          modelId: modelId,
          datasetType:
              'preprocessed', // global XAI always uses the preprocessed dataset
        );
      }

      // Parse the items list returned by the backend:
      // { "model_id": "...", "method": "sage", "items": [{"feature": "...", "importance": 0.35}, ...] }
      final rawItems = response['items'] as List<dynamic>? ?? [];

      final featureImportanceList = rawItems.map((item) {
        return {
          'feature': item['feature'] as String,
          'value': (item['importance'] as num).toDouble(),
          if (item['std'] != null) 'std': (item['std'] as num).toDouble(),
        };
      }).toList();

      final Map<String, dynamic> data;

      if (methodUpper == 'SAGE') {
        data = {
          'feature_importance': featureImportanceList,
          'sage_values': featureImportanceList
              .map((f) => {'feature': f['feature'], 'sage_value': f['value']})
              .toList(),
          'method_note':
              'Marginal contribution averaged over all feature coalitions.',
        };
      } else {
        // PFI: backend also returns std per feature
        data = {
          'feature_importance': featureImportanceList,
          'permutation_drops': rawItems.map((item) {
            final mean = (item['importance'] as num).toDouble();
            final std = item['std'] != null
                ? (item['std'] as num).toDouble()
                : mean * 0.12;
            return {
              'feature': item['feature'] as String,
              'mean_drop': mean,
              'std_drop': std,
            };
          }).toList(),
          'method_note':
              'Mean accuracy drop after random permutation of each feature.',
        };
      }

      final explanation = GlobalExplanation(
        id: DateTime.now().millisecondsSinceEpoch,
        method: method,
        data: data,
        model: model,
      );

      _globalExplanation = explanation;
      _isLoadingGlobal = false;
      notifyListeners();
      return explanation;
    } on ApiException catch (e) {
      _globalError = e.message;
      _isLoadingGlobal = false;
      notifyListeners();
      return null;
    } catch (e) {
      _globalError = e.toString();
      _isLoadingGlobal = false;
      notifyListeners();
      return null;
    }
  }

  // ── Local explanation (SHAP / LIME) ──────────────────────────

  /// Calls the real backend XAI endpoint based on [method]:
  ///   SHAP → POST /models/{id}/explain/local
  ///   LIME → POST /models/{id}/explain/local/lime
  Future<LocalExplanation?> generateLocalExplanation(
    Prediction prediction,
    String method,
  ) async {
    assert(
      _localMethods.contains(method.toUpperCase()),
      'generateLocalExplanation called with non-local method "$method". '
      'Expected one of: $_localMethods',
    );

    _isLoadingLocal = true;
    _localError = null;
    notifyListeners();

    try {
      final modelId = prediction.model.id.toString();
      final methodUpper = method.toUpperCase();

      final observationData = Map<String, dynamic>.from(
        prediction.observation.data,
      );

      // Normalise all values to the types the backend expects.
      // inverse_transform may return ints, strings, or nulls; cast defensively.
      for (final key in observationData.keys.toList()) {
        final v = observationData[key];
        if (v == null) {
          observationData[key] = 0.0;
        } else if (v is! num) {
          observationData[key] = double.tryParse(v.toString()) ?? 0.0;
        }
      }

      Map<String, dynamic> response;

      if (methodUpper == 'SHAP') {
        response = await ExplainabilityService.explainLocal(
          modelId: modelId,
          observation: observationData,
        );
      } else {
        // LIME
        response = await ExplainabilityService.explainLocalLime(
          modelId: modelId,
          observation: observationData,
        );
      }

      // Backend returns:
      // {
      //   "model_id": "...",
      //   "method": "shap" | "lime",
      //   "feature_contributions": {"temperature": 0.12, "salinity": -0.05, ...},
      //   "base_value": 0.43,
      //   "predicted_value": 0.78,
      //   "local_r2": 0.91   ← LIME only, now forwarded by the fixed router
      // }
      final rawContributions =
          response['feature_contributions'] as Map<String, dynamic>? ?? {};
      final baseValue = (response['base_value'] as num?)?.toDouble() ?? 0.0;
      final predictedValue =
          (response['predicted_value'] as num?)?.toDouble() ?? 0.0;

      // FIX: local_r2 was always 0.0 because the router schema was missing
      // the field and Pydantic silently dropped it. Now that the router is
      // fixed, we read it properly.
      final localR2 = (response['local_r2'] as num?)?.toDouble();

      final contributions =
          rawContributions.entries.map((e) {
            return {'feature': e.key, 'value': (e.value as num).toDouble()};
          }).toList()..sort(
            (a, b) => (b['value'] as double).abs().compareTo(
              (a['value'] as double).abs(),
            ),
          );

      final Map<String, dynamic> data;

      if (methodUpper == 'SHAP') {
        data = {
          'contributions': contributions,
          'shap_values': contributions
              .map(
                (c) => {
                  'feature': c['feature'],
                  'shap_value': c['value'],
                  'feature_value': (observationData[c['feature']] is num)
                      ? (observationData[c['feature']] as num).toDouble()
                      : double.tryParse(
                              observationData[c['feature']]?.toString() ?? '',
                            ) ??
                            0.0,
                },
              )
              .toList(),
          'base_value': baseValue,
          'predicted_value': predictedValue,
          'method_note': 'SHAP values sum to prediction − base_value.',
        };
      } else {
        // LIME
        data = {
          'contributions': contributions,
          'lime_weights': contributions
              .map(
                (c) => {
                  'feature': c['feature'],
                  'weight': c['value'],
                  'feature_value': (observationData[c['feature']] is num)
                      ? (observationData[c['feature']] as num).toDouble()
                      : double.tryParse(
                              observationData[c['feature']]?.toString() ?? '',
                            ) ??
                            0.0,
                },
              )
              .toList(),
          'intercept': baseValue,
          // FIX: local_r2 now carries the real value from the engine.
          'local_r2': localR2 ?? 0.0,
          'predicted_value': predictedValue,
          'method_note':
              'Linear approximation fitted in the neighbourhood of this sample.',
        };
      }

      final explanation = LocalExplanation(
        id: DateTime.now().millisecondsSinceEpoch,
        method: method,
        data: data,
        prediction: prediction,
      );

      _localExplanation = explanation;
      prediction.explanation = explanation;
      _isLoadingLocal = false;
      notifyListeners();
      return explanation;
    } on ApiException catch (e) {
      _localError = e.message;
      _isLoadingLocal = false;
      notifyListeners();
      return null;
    } catch (e) {
      _localError = e.toString();
      _isLoadingLocal = false;
      notifyListeners();
      return null;
    }
  }

  // ── Helpers ───────────────────────────────────────────────────

  void clearErrors() {
    _globalError = null;
    _localError = null;
    notifyListeners();
  }

  void clearExplanations() {
    _globalExplanation = null;
    _localExplanation = null;
    notifyListeners();
  }
}
