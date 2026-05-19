import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/auth_provider.dart';
import '../providers/dataset_provider_uml.dart';
import '../providers/language_provider.dart';
import '../models/domain_models.dart';
import '../services/api_service.dart';

// ═══════════════════════════════════════════════════════════════
// COLOR PALETTE  (unchanged)
// ═══════════════════════════════════════════════════════════════

class _XC {
  static const primaryBlue = Color(0xFF0369A1);
  static const hoverBlue = Color(0xFF075985);
  static const secondaryCyan = Color(0xFF06B6D4);
  static const lightBlue = Color(0xFFBAE6FD);
  static const backgroundBlue = Color(0xFFF0F9FF);
  static const paleBlue = Color(0xFFE0F2FE);
  static const textPrimary = Color(0xFF0C4A6E);
  static const textSecondary = Color(0xFF0E7490);
  static const successGreen = Color(0xFF16A34A);
  static const successLight = Color(0xFFF0FDFA);
  static const dangerRed = Color(0xFFDC2626);
  static const warningBg = Color(0xFFFEF3C7);
  static const warningText = Color(0xFF92400E);
  static const warningAccent = Color(0xFFF59E0B);

  static const blueGradient = LinearGradient(
    colors: [paleBlue, successLight],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
}

// ═══════════════════════════════════════════════════════════════
// DATA MODELS  (unchanged)
// ═══════════════════════════════════════════════════════════════

class _FeatureImportance {
  final String feature;
  final double importance;
  final double shap;
  const _FeatureImportance(this.feature, this.importance, this.shap);
}

class _LocalExplanation {
  final String feature;
  final double value;
  final double impact;
  final double shap;
  final bool positive;
  const _LocalExplanation(
    this.feature,
    this.value,
    this.impact,
    this.positive, {
    this.shap = 0.0,
  });
}

class _DependencePoint {
  final double value, shap, abundance;
  const _DependencePoint(this.value, this.shap, this.abundance);

  Color get color => abundance > 250
      ? _XC.primaryBlue
      : abundance > 220
      ? _XC.secondaryCyan
      : _XC.successGreen;
}

class _Observation {
  final int id;
  final String species, prediction;
  final double confidence;
  final Map<String, double> featureValues;
  const _Observation(
    this.id,
    this.species,
    this.prediction,
    this.confidence, {
    this.featureValues = const {},
  });
  String get displayText => 'Enregistrement #$id';
}

// ═══════════════════════════════════════════════════════════════
// XAI METHOD ENUM  (unchanged)
// ═══════════════════════════════════════════════════════════════

enum XAIMethod {
  sage,
  pfi,
  shap,
  lime,
  permutation,
  pdp,
  ice,
  ale,
  anchors,
  counterfactual,
  gradcam,
}

enum XAIScope { global, local, advanced }

extension XAIMethodScope on XAIMethod {
  XAIScope get scope {
    switch (this) {
      case XAIMethod.sage:
      case XAIMethod.pfi:
        return XAIScope.global;
      case XAIMethod.shap:
      case XAIMethod.lime:
        return XAIScope.local;
      default:
        return XAIScope.advanced;
    }
  }

  bool get isGlobal => scope == XAIScope.global;
  bool get isLocal => scope == XAIScope.local;
}

extension XAIMethodExt on XAIMethod {
  String get emoji {
    switch (this) {
      case XAIMethod.sage:
        return '🌐';
      case XAIMethod.pfi:
        return '🔀';
      case XAIMethod.shap:
        return '🎯';
      case XAIMethod.lime:
        return '🔬';
      case XAIMethod.permutation:
        return '🔀';
      case XAIMethod.pdp:
        return '📊';
      case XAIMethod.ice:
        return '❄️';
      case XAIMethod.ale:
        return '📈';
      case XAIMethod.anchors:
        return '⚓';
      case XAIMethod.counterfactual:
        return '🔄';
      case XAIMethod.gradcam:
        return '🎨';
    }
  }

  String displayName(LanguageProvider lang) {
    switch (this) {
      case XAIMethod.sage:
        return 'SAGE';
      case XAIMethod.pfi:
        return lang.t('PFI', 'PFI');
      case XAIMethod.shap:
        return lang.t('SHAP Values', 'Valeurs SHAP');
      case XAIMethod.lime:
        return 'LIME';
      case XAIMethod.permutation:
        return lang.t('Permutation Importance', 'Importance par permutation');
      case XAIMethod.pdp:
        return lang.t(
          'Partial Dependence Plot',
          'Graphe de dépendance partielle',
        );
      case XAIMethod.ice:
        return lang.t('ICE Plots', 'Graphes ICE');
      case XAIMethod.ale:
        return lang.t('ALE Plots', 'Graphes ALE');
      case XAIMethod.anchors:
        return lang.t('Anchors', 'Ancres');
      case XAIMethod.counterfactual:
        return lang.t('Counterfactual', 'Contrefactuel');
      case XAIMethod.gradcam:
        return 'Grad-CAM';
    }
  }

  String shortDescription(LanguageProvider lang) {
    switch (this) {
      case XAIMethod.sage:
        return lang.t(
          'Global Shapley-based importance',
          'Importance globale par Shapley',
        );
      case XAIMethod.pfi:
        return lang.t(
          'Permutation Feature Importance',
          'Importance par permutation',
        );
      case XAIMethod.shap:
        return lang.t(
          'Game-theoretic approach',
          'Approche par théorie des jeux',
        );
      case XAIMethod.lime:
        return lang.t(
          'Local interpretable approximations',
          'Approximations locales interprétables',
        );
      case XAIMethod.permutation:
        return lang.t('Feature shuffling importance', 'Importance par mélange');
      case XAIMethod.pdp:
        return lang.t(
          'Marginal effect visualization',
          'Visualisation des effets marginaux',
        );
      case XAIMethod.ice:
        return lang.t(
          'Individual conditional expectation',
          'Espérance conditionnelle individuelle',
        );
      case XAIMethod.ale:
        return lang.t('Accumulated local effects', 'Effets locaux accumulés');
      case XAIMethod.anchors:
        return lang.t('Rule-based explanations', 'Explications par règles');
      case XAIMethod.counterfactual:
        return lang.t(
          'What-if scenario analysis',
          'Analyse de scénarios hypothétiques',
        );
      case XAIMethod.gradcam:
        return lang.t(
          'Gradient-based attention',
          'Attention basée sur le gradient',
        );
    }
  }

  String fullDescription(LanguageProvider lang) {
    switch (this) {
      case XAIMethod.sage:
        return lang.t(
          'SAGE (Shapley Additive Global importancE) measures each feature\'s average marginal contribution to the model\'s predictive power across the entire dataset. It provides globally consistent importance scores grounded in cooperative game theory.',
          'SAGE mesure la contribution marginale moyenne de chaque variable à la puissance prédictive globale du modèle. Il fournit des scores d\'importance cohérents basés sur la théorie des jeux coopératifs.',
        );
      case XAIMethod.pfi:
        return lang.t(
          'Permutation Feature Importance (PFI) measures the decrease in model performance when a feature\'s values are randomly shuffled, breaking its relationship with the target. It is model-agnostic and easy to interpret.',
          'PFI mesure la baisse de performance du modèle lorsque les valeurs d\'une variable sont mélangées aléatoirement, rompant sa relation avec la cible. Il est agnostique au modèle et facile à interpréter.',
        );
      case XAIMethod.shap:
        return lang.t(
          'SHapley Additive exPlanations provide consistent and theoretically sound feature attributions based on cooperative game theory. Ideal for both global and local interpretability.',
          'Les SHAP fournissent des attributions cohérentes basées sur la théorie des jeux coopératifs. Idéal pour l\'interprétabilité globale et locale.',
        );
      case XAIMethod.lime:
        return lang.t(
          'Local Interpretable Model-agnostic Explanations approximate complex models locally with simpler interpretable models. Best for understanding individual predictions.',
          'LIME approxime les modèles complexes localement avec des modèles simples. Idéal pour comprendre les prédictions individuelles.',
        );
      default:
        return shortDescription(lang);
    }
  }

  String tooltipTags(LanguageProvider lang) {
    switch (this) {
      case XAIMethod.sage:
        return lang.t(
          '✓ Global • Game-theoretic • Dataset-level importance',
          '✓ Global • Théorie des jeux • Importance au niveau du jeu de données',
        );
      case XAIMethod.pfi:
        return lang.t(
          '✓ Model-agnostic • Global importance • Easy to understand',
          '✓ Agnostique • Importance globale • Facile à comprendre',
        );
      case XAIMethod.shap:
        return lang.t(
          '✓ Model-agnostic • Global & Local • High accuracy',
          '✓ Agnostique • Global & Local • Haute précision',
        );
      case XAIMethod.lime:
        return lang.t(
          '✓ Model-agnostic • Local explanations • Intuitive',
          '✓ Agnostique • Explications locales • Intuitif',
        );
      case XAIMethod.permutation:
        return lang.t(
          '✓ Model-agnostic • Global importance • Easy to understand',
          '✓ Agnostique • Importance globale • Facile',
        );
      case XAIMethod.pdp:
        return lang.t(
          '✓ Model-agnostic • Global trends • Easy visualization',
          '✓ Agnostique • Tendances globales • Facile',
        );
      case XAIMethod.ice:
        return lang.t(
          '✓ Model-agnostic • Individual effects • Detect interactions',
          '✓ Agnostique • Effets individuels • Interactions',
        );
      case XAIMethod.ale:
        return lang.t(
          '✓ Model-agnostic • Handles correlations • Unbiased',
          '✓ Agnostique • Corrélations • Non biaisé',
        );
      case XAIMethod.anchors:
        return lang.t(
          '✓ Model-agnostic • Rule-based • High precision',
          '✓ Agnostique • Règles • Haute précision',
        );
      case XAIMethod.counterfactual:
        return lang.t(
          '✓ Model-agnostic • Actionable insights • What-if',
          '✓ Agnostique • Insights actionnables • Si-alors',
        );
      case XAIMethod.gradcam:
        return lang.t(
          '✓ Neural networks only • Visual attention • Spatial',
          '✓ Réseaux de neurones • Attention visuelle • Spatial',
        );
    }
  }
}

// ═══════════════════════════════════════════════════════════════
// MOCK FALLBACK DATA  (used only when no model is active)
// ═══════════════════════════════════════════════════════════════

const _kDependenceData = {
  'temperature': [
    _DependencePoint(10.2, -0.32, 120),
    _DependencePoint(12.5, -0.25, 145),
    _DependencePoint(14.8, -0.18, 170),
    _DependencePoint(16.2, -0.08, 185),
    _DependencePoint(17.5, 0.02, 210),
    _DependencePoint(18.5, 0.12, 245),
    _DependencePoint(19.2, 0.18, 265),
    _DependencePoint(20.1, 0.25, 290),
    _DependencePoint(21.5, 0.32, 310),
    _DependencePoint(22.3, 0.38, 330),
  ],
  'salinity': [
    _DependencePoint(32.5, -0.15, 98),
    _DependencePoint(33.8, -0.08, 134),
    _DependencePoint(34.2, 0.02, 167),
    _DependencePoint(35.1, 0.10, 201),
    _DependencePoint(35.8, 0.14, 234),
    _DependencePoint(36.4, 0.08, 189),
    _DependencePoint(37.0, -0.05, 145),
    _DependencePoint(37.5, -0.12, 112),
  ],
  'depth': [
    _DependencePoint(5, 0.25, 278),
    _DependencePoint(10, 0.18, 245),
    _DependencePoint(15, 0.08, 201),
    _DependencePoint(20, -0.05, 167),
    _DependencePoint(25, -0.15, 134),
    _DependencePoint(30, -0.22, 98),
    _DependencePoint(40, -0.30, 72),
    _DependencePoint(50, -0.35, 55),
  ],
  'abundance': [
    _DependencePoint(50, -0.28, 50),
    _DependencePoint(100, -0.15, 100),
    _DependencePoint(150, -0.02, 150),
    _DependencePoint(200, 0.10, 200),
    _DependencePoint(250, 0.22, 250),
    _DependencePoint(300, 0.30, 300),
    _DependencePoint(350, 0.35, 350),
    _DependencePoint(400, 0.38, 400),
  ],
};

const _kObservations = [
  _Observation(
    1,
    'Phaeodactylum tricornutum',
    'High abundance',
    0.94,
    featureValues: {
      'abundance': 245,
      'temperature': 18.5,
      'salinity': 35.2,
      'depth': 10.0,
    },
  ),
  _Observation(
    2,
    'Skeletonema costatum',
    'Medium abundance',
    0.89,
    featureValues: {
      'abundance': 162,
      'temperature': 16.1,
      'salinity': 34.8,
      'depth': 20.0,
    },
  ),
  _Observation(
    3,
    'Chaetoceros affinis',
    'High abundance',
    0.92,
    featureValues: {
      'abundance': 221,
      'temperature': 19.3,
      'salinity': 35.7,
      'depth': 8.0,
    },
  ),
];

// ═══════════════════════════════════════════════════════════════
// PAGE
// ═══════════════════════════════════════════════════════════════

class ExplainabilityPage extends StatefulWidget {
  final TrainedModel? initialModel;
  const ExplainabilityPage({super.key, this.initialModel});

  @override
  State<ExplainabilityPage> createState() => _ExplainabilityPageState();
}

class _ExplainabilityPageState extends State<ExplainabilityPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // ── Feature/observation selection ──────────────────────────
  String _selectedFeature = 'temperature';
  int _selectedObservationId = 1;

  // ── Live data from API ─────────────────────────────────────
  // Global
  List<_FeatureImportance> _sageItems = [];
  List<_FeatureImportance> _pfiItems = [];
  List<_DependencePoint> _dependencePoints = [];
  bool _isLoadingSage = false;
  bool _isLoadingPfi = false;
  bool _isLoadingDependence = false;
  String? _sageError;
  String? _pfiError;
  String? _dependenceError;

  // Local
  List<_LocalExplanation> _shapExplanations = [];
  List<_LocalExplanation> _limeExplanations = [];
  bool _isLoadingShap = false;
  bool _isLoadingLime = false;
  String? _shapError;
  String? _limeError;

  // Predict
  bool _isLoadingPredict = false;
  String? _predictResult;
  String? _predictError;

  // Real rows fetched from the dataset table for the Local tab dropdown.
  List<_Observation> _datasetObservations = [];
  bool _isLoadingObservations = false;

  // Tracks which model ID was last fetched so we don't re-fetch on every
  // rebuild if the model hasn't changed.
  String? _lastFetchedModelId;
  String? _lastFetchedFeature;

  // ── Model & dataset selection ──────────────────────────────
  TrainedModel? _selectedModel;
  final String _datasetType =
      'preprocessed'; // global tab: preprocessed dataset for XAI

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    if (widget.initialModel != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final provider = Provider.of<DatasetProviderUML>(
          context,
          listen: false,
        );
        provider.setActiveModel(widget.initialModel!);
        // Kick off first fetch now that the model is set.
        _fetchAll(widget.initialModel!.id?.toString() ?? '');
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ── API fetch helpers ──────────────────────────────────────

  /// Fetches SAGE, PFI, initial SHAP/LIME for the first observation,
  /// and the SHAP dependence for [_selectedFeature].
  Future<void> _fetchAll(String modelId) async {
    if (modelId == _lastFetchedModelId) return;
    _lastFetchedModelId = modelId;
    _lastFetchedFeature = null;

    // Clear stale observations from the previous model immediately.
    setState(() {
      _datasetObservations = [];
      _selectedObservationId = 1;
    });

    // Fetch SAGE/PFI first — we need the real feature column names
    // before we can extract values from dataset rows.
    await Future.wait([_fetchSage(modelId), _fetchPfi(modelId)]);

    // Resolve the correct first feature from the API response.
    if (_sageItems.isNotEmpty) {
      _selectedFeature = _sageItems.first.feature;
    } else if (_pfiItems.isNotEmpty) {
      _selectedFeature = _pfiItems.first.feature;
    }

    // Load real dataset rows from the observations table (Local tab source).
    // Pass the model's dataset ID so the fallback strategy can use
    // GET /observations?dataset_id=... when model-scoped rows are absent.
    final activeModel = Provider.of<DatasetProviderUML>(
      context,
      listen: false,
    ).activeModel;
    // Access datasetId dynamically to guard against different field names.
    String? datasetId;
    try {
      datasetId = (activeModel as dynamic)?.datasetId?.toString();
    } catch (_) {
      datasetId = null;
    }
    _fetchObservations(modelId, datasetId: datasetId);

    await _fetchDependence(modelId, _selectedFeature);
  }

  Future<void> _fetchSage(String modelId) async {
    setState(() {
      _isLoadingSage = true;
      _sageError = null;
    });
    try {
      // _datasetType is forwarded via the query param so the backend picks
      // the correct background dataset (original vs preprocessed).
      final raw = await ExplainabilityService.getFeatureImportanceSage(
        modelId: modelId,
        datasetType: _datasetType,
      );
      setState(() {
        _sageItems = _parseImportanceItems(raw);
        _isLoadingSage = false;
      });
    } catch (e) {
      setState(() {
        _sageError = e.toString();
        _isLoadingSage = false;
      });
    }
  }

  Future<void> _fetchPfi(String modelId) async {
    setState(() {
      _isLoadingPfi = true;
      _pfiError = null;
    });
    try {
      final raw = await ExplainabilityService.getFeatureImportancePfi(
        modelId: modelId,
        datasetType: _datasetType,
      );
      setState(() {
        _pfiItems = _parseImportanceItems(raw);
        _isLoadingPfi = false;
      });
    } catch (e) {
      setState(() {
        _pfiError = e.toString();
        _isLoadingPfi = false;
      });
    }
  }

  Future<void> _fetchDependence(String modelId, String feature) async {
    if (feature == _lastFetchedFeature) return;
    _lastFetchedFeature = feature;
    setState(() {
      _isLoadingDependence = true;
      _dependenceError = null;
    });
    try {
      final raw = await ExplainabilityService.getSHAPDependence(
        modelId: modelId,
        feature: feature,
        datasetType: _datasetType,
      );
      final points = (raw['points'] as List<dynamic>? ?? []).map((p) {
        return _DependencePoint(
          (p['value'] as num).toDouble(),
          (p['shap'] as num).toDouble(),
          (p['color_value'] as num).toDouble(),
        );
      }).toList();
      setState(() {
        _dependencePoints = points;
        _isLoadingDependence = false;
      });
    } catch (e) {
      setState(() {
        _dependenceError = e.toString();
        _isLoadingDependence = false;
      });
    }
  }

  Future<void> _fetchShap(
    String modelId,
    Map<String, double> obsFeatureValues,
  ) async {
    setState(() {
      _isLoadingShap = true;
      _shapError = null;
    });
    try {
      final raw = await ExplainabilityService.explainLocal(
        modelId: modelId,
        observation: obsFeatureValues.cast<String, dynamic>(),
      );
      setState(() {
        _shapExplanations = _parseLocalExplanations(raw, obsFeatureValues);
        _isLoadingShap = false;
      });
    } catch (e) {
      setState(() {
        _shapError = e.toString();
        _isLoadingShap = false;
      });
    }
  }

  Future<void> _fetchLime(
    String modelId,
    Map<String, double> obsFeatureValues,
  ) async {
    setState(() {
      _isLoadingLime = true;
      _limeError = null;
    });
    try {
      final raw = await ExplainabilityService.explainLocalLime(
        modelId: modelId,
        observation: obsFeatureValues.cast<String, dynamic>(),
      );
      setState(() {
        _limeExplanations = _parseLocalExplanations(raw, obsFeatureValues);
        _isLoadingLime = false;
      });
    } catch (e) {
      setState(() {
        _limeError = e.toString();
        _isLoadingLime = false;
      });
    }
  }

  Future<void> _fetchPredict(
    String modelId,
    Map<String, double> obsFeatureValues,
  ) async {
    setState(() {
      _isLoadingPredict = true;
      _predictError = null;
      _predictResult = null;
    });
    try {
      final raw = await ExplainabilityService.predict(
        modelId: modelId,
        observation: obsFeatureValues.cast<String, dynamic>(),
      );
      setState(() {
        // Prefer the human-readable label; fall back to raw prediction value.
        _predictResult =
            raw['prediction_label']?.toString() ??
            raw['prediction']?.toString() ??
            '—';
        _isLoadingPredict = false;
      });
    } catch (e) {
      setState(() {
        _predictError = e.toString();
        _isLoadingPredict = false;
      });
    }
  }

  /// LOCAL TAB: Fetches rows from the **observations table** via
  /// [ExplainabilityService.getModelObservations] (GET /models/{id}/observations).
  ///
  /// The endpoint returns:
  ///   { model_id, feature_cols, samples: [{ observation_id, num_enregistrement, data }] }
  ///
  /// `num_enregistrement` is the real record number stored in the observations
  /// table — this is what the user sees in the Local tab dropdown.
  ///
  /// [datasetId] is forwarded to the fallback chain so that
  /// GET /observations?dataset_id=... can be tried when the model-scoped
  /// endpoint returns no rows.
  Future<void> _fetchObservations(String modelId, {String? datasetId}) async {
    setState(() => _isLoadingObservations = true);

    try {
      Map<String, dynamic> raw =
          await ExplainabilityService.getModelObservations(
            modelId: modelId,
            datasetId: datasetId, // enables dataset_id fallback strategy
          );

      List<Map<String, dynamic>> samples =
          (raw['samples'] as List<dynamic>? ?? [])
              .map((s) => Map<String, dynamic>.from(s as Map))
              .toList();

      // ── Auto-fill: if no observations yet, seed them from the dataset ──────
      if (samples.isEmpty) {
        debugPrint(
          '📋 [Observations] Table empty — auto-filling from dataset…',
        );
        try {
          final fillResult = await ExplainabilityService.fillObservations(
            modelId: modelId,
          );
          debugPrint(
            '✅ [Observations] Fill: '
            'inserted=${fillResult["inserted"]} '
            'skipped=${fillResult["skipped"]}',
          );
          // Re-fetch after fill.
          raw = await ExplainabilityService.getModelObservations(
            modelId: modelId,
          );
          samples = (raw['samples'] as List<dynamic>? ?? [])
              .map((s) => Map<String, dynamic>.from(s as Map))
              .toList();
        } catch (fillErr) {
          debugPrint('⚠️ [Observations] Fill failed (non-fatal): $fillErr');
        }
      }

      final featureCols = (raw['feature_cols'] as List<dynamic>? ?? [])
          .cast<String>();

      debugPrint(
        '📥 [Observations] ${samples.length} samples, '
        'feature_cols=${featureCols.length}: $featureCols',
      );

      final observations = <_Observation>[];
      for (int i = 0; i < samples.length; i++) {
        final sample = samples[i];

        final numEnregistrement =
            int.tryParse(sample['num_enregistrement']?.toString() ?? '') ??
            (i + 1);

        final dataMap = sample['data'] is Map
            ? Map<String, dynamic>.from(sample['data'] as Map)
            : <String, dynamic>{};

        final featureValues = <String, double>{};
        final cols = featureCols.isNotEmpty
            ? featureCols
            : dataMap.keys.toList();
        for (final col in cols) {
          final v = dataMap[col];
          featureValues[col] = v == null
              ? 0.0
              : double.tryParse(v.toString()) ?? 0.0;
        }

        debugPrint(
          '  → row $numEnregistrement: '
          '${featureValues.entries.take(3).map((e) => "${e.key}=${e.value}").join(", ")}…',
        );

        observations.add(
          _Observation(
            numEnregistrement,
            '—',
            '—',
            1.0,
            featureValues: featureValues,
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _datasetObservations = observations;
        _isLoadingObservations = false;
        if (observations.isNotEmpty) {
          _selectedObservationId = observations.first.id;
          _fetchShap(modelId, observations.first.featureValues);
          _fetchLime(modelId, observations.first.featureValues);
        }
      });
    } catch (e) {
      debugPrint('❌ [Observations] ERROR: $e');
      if (mounted) setState(() => _isLoadingObservations = false);
    }
  }

  // ── Parsers ────────────────────────────────────────────────

  static List<_FeatureImportance> _parseImportanceItems(
    Map<String, dynamic> raw,
  ) {
    final items = raw['items'] as List<dynamic>? ?? [];
    return items.map((item) {
      final importance = (item['importance'] as num).toDouble();
      return _FeatureImportance(
        item['feature'] as String,
        importance,
        importance, // shap ≈ importance for bar chart scaling
      );
    }).toList();
  }

  static List<_LocalExplanation> _parseLocalExplanations(
    Map<String, dynamic> raw,
    Map<String, double> obsValues,
  ) {
    final contributions =
        raw['feature_contributions'] as Map<String, dynamic>? ?? {};
    if (contributions.isEmpty) return [];

    // Sort by |shap| descending
    final entries = contributions.entries.toList()
      ..sort(
        (a, b) => (b.value as num).abs().compareTo((a.value as num).abs()),
      );

    final maxAbs = entries.isEmpty
        ? 1.0
        : entries
              .map((e) => (e.value as num).abs())
              .reduce((a, b) => a > b ? a : b);

    return entries.map((e) {
      final shap = (e.value as num).toDouble();
      final featureValue = obsValues[e.key] ?? 0.0;
      return _LocalExplanation(
        e.key,
        featureValue,
        shap / (maxAbs == 0 ? 1.0 : maxAbs), // normalised impact
        shap >= 0,
        shap: shap,
      );
    }).toList();
  }

  // ── Helpers ────────────────────────────────────────────────

  List<String> _liveFeatures(DatasetProviderUML provider) {
    // Prefer features from SAGE response (most complete); fall back to
    // PFI, then provider model, then mock keys.
    if (_sageItems.isNotEmpty) return _sageItems.map((e) => e.feature).toList();
    if (_pfiItems.isNotEmpty) return _pfiItems.map((e) => e.feature).toList();
    final model = provider.activeModel;
    if (model != null && model.featureImportance.isNotEmpty) {
      return model.featureImportance
          .map((e) => e['feature'].toString())
          .toList();
    }
    return _kDependenceData.keys.toList();
  }

  List<_DependencePoint> _currentDependenceData() {
    // Use live API data when available; fall back to mock.
    if (_dependencePoints.isNotEmpty) return _dependencePoints;
    if (_kDependenceData.containsKey(_selectedFeature)) {
      return _kDependenceData[_selectedFeature]!;
    }
    return [];
  }

  /// Build the observation list for the Local tab.
  ///
  /// FIX: When a real model is selected and it has feature importance data,
  /// we create a single dynamic observation whose feature values come from
  /// the first real backend row (or zeros if unavailable). The mock
  /// _kObservations are kept as fallback when no model is active.
  List<_Observation> _liveObservations() {
    // Prefer real rows fetched from the dataset table.
    if (_datasetObservations.isNotEmpty) return _datasetObservations;

    final features = _sageItems.isNotEmpty
        ? _sageItems.map((e) => e.feature).toList()
        : _pfiItems.isNotEmpty
        ? _pfiItems.map((e) => e.feature).toList()
        : <String>[];

    if (features.isEmpty) return _kObservations;

    // Fallback: single zero-initialised observation while rows are loading.
    final featureValues = <String, double>{for (final f in features) f: 0.0};
    return [
      _Observation(
        1,
        _selectedModel?.name ?? 'Sample',
        'Prediction',
        1.0,
        featureValues: featureValues,
      ),
    ];
  }

  _Observation _selectedObservation(List<_Observation> obs) => obs.firstWhere(
    (o) => o.id == _selectedObservationId,
    orElse: () => obs.first,
  );

  String _featureLabel(String feature, LanguageProvider lang) {
    switch (feature) {
      case 'temperature':
        return lang.t('Temperature (°C)', 'Température (°C)');
      case 'salinity':
        return lang.t('Salinity (PSU)', 'Salinité (PSU)');
      case 'depth':
        return lang.t('Depth (m)', 'Profondeur (m)');
      case 'abundance':
        return lang.t('Abundance', 'Abondance');
      default:
        return feature;
    }
  }

  String _featureDescription(String feature, LanguageProvider lang) {
    switch (feature) {
      case 'abundance':
        return lang.t(
          'Primary driver of species classification',
          'Facteur principal de classification des espèces',
        );
      case 'temperature':
        return lang.t(
          'Strong thermal preference indicator',
          'Fort indicateur de préférence thermique',
        );
      case 'salinity':
        return lang.t(
          'Osmotic regulation influence',
          'Influence de la régulation osmotique',
        );
      case 'depth':
        return lang.t(
          'Light availability proxy',
          'Indicateur de disponibilité de la lumière',
        );
      default:
        // FIX: return a generic description for any real model feature
        // instead of an empty string that leaves the card text blank.
        return lang.t(
          'Contribution to model prediction',
          'Contribution à la prédiction du modèle',
        );
    }
  }

  String _localInterpretation(
    String feature,
    bool positive,
    LanguageProvider lang,
  ) {
    switch (feature) {
      case 'abundance':
        return lang.t(
          'High abundance strongly predicts this classification',
          'Une abondance élevée prédit fortement cette classification',
        );
      case 'temperature':
        return lang.t(
          'Temperature slightly below optimal range',
          'Température légèrement en dessous de la plage optimale',
        );
      case 'salinity':
        return lang.t(
          'Normal salinity levels support prediction',
          'Les niveaux de salinité normaux soutiennent la prédiction',
        );
      case 'depth':
        return lang.t(
          'Shallow depth slightly reduces confidence',
          'La faible profondeur réduit légèrement la confiance',
        );
      default:
        // FIX: generic fallback so _FeatureContributionItem never shows blank.
        return positive
            ? lang.t(
                'This feature pushes the prediction higher',
                'Cette variable tire la prédiction vers le haut',
              )
            : lang.t(
                'This feature pushes the prediction lower',
                'Cette variable tire la prédiction vers le bas',
              );
    }
  }

  String _dependenceInterpretation(LanguageProvider lang) {
    switch (_selectedFeature) {
      case 'temperature':
        return lang.t(
          'The plot shows a positive relationship between temperature and SHAP values. Higher temperatures increase predicted abundance. The relationship is strongest above 18°C.',
          'Le graphe montre une relation positive entre la température et les valeurs SHAP.',
        );
      case 'salinity':
        return lang.t(
          'Optimal salinity range (34–36 PSU) shows positive contributions, while extreme values negatively impact predictions.',
          'La plage de salinité optimale (34–36 PSU) montre des contributions positives.',
        );
      case 'depth':
        return lang.t(
          'A clear negative relationship: shallow waters have positive SHAP values while deeper waters show negative impact on abundance predictions.',
          'Une relation négative claire : les eaux peu profondes ont des valeurs SHAP positives.',
        );
      case 'abundance':
        return lang.t(
          'Higher abundance values positively influence predictions, creating a self-reinforcing pattern in the model.',
          'Des valeurs d\'abondance plus élevées influencent positivement les prédictions.',
        );
      default:
        // FIX: generic fallback so the interpretation box is never empty.
        return lang.t(
          'The SHAP dependence plot shows how this feature value affects the model output. Points above zero indicate a positive contribution; points below zero indicate a negative one.',
          'Le graphe montre comment la valeur de cette variable affecte la sortie du modèle. Les points au-dessus de zéro indiquent une contribution positive ; en dessous, une contribution négative.',
        );
    }
  }

  // ── Build ─────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final lang = Provider.of<LanguageProvider>(context);
    final datasetProvider = Provider.of<DatasetProviderUML>(context);
    final activeModel = datasetProvider.activeModel;
    final hasModel = activeModel != null;

    if (!auth.isAuthenticated) return _buildAuthGuard(lang);

    // When the active model changes, trigger a fresh fetch.
    if (hasModel) {
      final modelId = activeModel.id?.toString() ?? '';
      if (modelId != _lastFetchedModelId) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _fetchAll(modelId);
        });
      }
    }

    final liveFeatures = _liveFeatures(datasetProvider);
    if (liveFeatures.isNotEmpty && !liveFeatures.contains(_selectedFeature)) {
      _selectedFeature = liveFeatures.first;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Page header ────────────────────────────────────
          Text(
            lang.explainability,
            style: GoogleFonts.poppins(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: _XC.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            lang.explainabilitySub,
            style: GoogleFonts.poppins(fontSize: 15, color: _XC.textSecondary),
          ),
          const SizedBox(height: 20),

          // ── No model warning ───────────────────────────────
          if (!hasModel) ...[
            _InfoAlert(
              icon: Icons.model_training_outlined,
              title: lang.t('No model selected', 'Aucun modèle sélectionné'),
              message: lang.t(
                'Go to Model Library, open a model card, and tap "Use Model" to start analysing it here.',
                'Allez dans la Bibliothèque de modèles, ouvrez une fiche et appuyez sur "Utiliser le modèle" pour commencer l\'analyse.',
              ),
              bgColor: _XC.warningBg,
              borderColor: _XC.warningAccent,
              iconColor: _XC.warningAccent,
              textColor: _XC.warningText,
            ),
            const SizedBox(height: 24),
          ],

          // ── Active model banner ────────────────────────────
          if (hasModel) ...[
            _InfoAlert(
              icon: Icons.model_training,
              title: lang.t('Analysing model', 'Analyse du modèle'),
              message: lang.t(
                'Analysing: ${activeModel.name}  •  ${activeModel.modelType}  •  ${activeModel.taskType}',
                'Analyse : ${activeModel.name}  •  ${activeModel.modelType}  •  ${activeModel.taskType}',
              ),
              bgColor: _XC.paleBlue,
              borderColor: _XC.primaryBlue,
              iconColor: _XC.primaryBlue,
              textColor: _XC.textPrimary,
            ),
            const SizedBox(height: 24),

            // ── Tab bar ──────────────────────────────────────
            Container(
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: _XC.lightBlue)),
              ),
              child: TabBar(
                controller: _tabController,
                labelColor: _XC.primaryBlue,
                unselectedLabelColor: _XC.textSecondary,
                indicatorColor: _XC.primaryBlue,
                indicatorWeight: 2,
                labelStyle: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                unselectedLabelStyle: GoogleFonts.poppins(fontSize: 14),
                tabs: [
                  Tab(text: lang.globalExplanation),
                  Tab(text: lang.localExplanation),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // ── Tab content ──────────────────────────────────
            // Only build and show the currently selected tab child.
            // This avoids ANY viewport/intrinsic height conflict because
            // there is no TabBarView, no IndexedStack — just a direct widget swap.
            ListenableBuilder(
              listenable: _tabController,
              builder: (context, _) {
                final liveObs = _liveObservations();
                if (_tabController.index == 0) {
                  // ── Global tab ──────────────────────────────
                  return _GlobalTab(
                    selectedFeature: _selectedFeature,
                    dependenceData: _currentDependenceData(),
                    availableFeatures: liveFeatures,
                    sageItems: _sageItems,
                    pfiItems: _pfiItems,
                    isLoadingSage: _isLoadingSage,
                    isLoadingPfi: _isLoadingPfi,
                    isLoadingDependence: _isLoadingDependence,
                    sageError: _sageError,
                    pfiError: _pfiError,
                    dependenceError: _dependenceError,
                    onFeatureChanged: (f) {
                      setState(() => _selectedFeature = f);
                      if (hasModel) {
                        _lastFetchedFeature = null;
                        _fetchDependence(activeModel.id?.toString() ?? '', f);
                      }
                    },
                    featureLabel: (f) => _featureLabel(f, lang),
                    featureDescription: (f) => _featureDescription(f, lang),
                    interpretation: _dependenceInterpretation(lang),
                    lang: lang,
                  );
                }
                // ── Local tab ─────────────────────────────────
                return _LocalTab(
                  selectedObservationId: _selectedObservationId,
                  observations: liveObs,
                  isLoadingObservations: _isLoadingObservations,
                  modelId: activeModel.id?.toString() ?? '',
                  shapExplanations: _shapExplanations,
                  limeExplanations: _limeExplanations,
                  isLoadingShap: _isLoadingShap,
                  isLoadingLime: _isLoadingLime,
                  shapError: _shapError,
                  limeError: _limeError,
                  selectedFeature: _selectedFeature,
                  dependenceData: _dependencePoints,
                  availableFeatures: liveFeatures,
                  onFeatureChanged: (f) {
                    setState(() => _selectedFeature = f);
                    if (hasModel) {
                      _lastFetchedFeature = null;
                      _fetchDependence(activeModel.id?.toString() ?? '', f);
                    }
                  },
                  featureLabel: (f) => _featureLabel(f, lang),
                  interpretation: _dependenceInterpretation(lang),
                  isLoadingDependence: _isLoadingDependence,
                  dependenceError: _dependenceError,
                  onObservationChanged: (id) {
                    setState(() => _selectedObservationId = id);
                    if (hasModel) {
                      final obs = _selectedObservation(liveObs);
                      final modelId = activeModel.id?.toString() ?? '';
                      _fetchShap(modelId, obs.featureValues);
                      _fetchLime(modelId, obs.featureValues);
                    }
                  },
                  onExplainWithEdited: (editedValues) {
                    if (hasModel) {
                      final modelId = activeModel.id?.toString() ?? '';
                      _fetchShap(modelId, editedValues);
                      _fetchLime(modelId, editedValues);
                    }
                  },
                  onPredictWithEdited: (editedValues) {
                    if (hasModel) {
                      _fetchPredict(
                        activeModel.id?.toString() ?? '',
                        editedValues,
                      );
                    }
                  },
                  isLoadingPredict: _isLoadingPredict,
                  predictResult: _predictResult,
                  predictError: _predictError,
                  localInterpretation: (f, p) =>
                      _localInterpretation(f, p, lang),
                  lang: lang,
                );
              },
            ),
            const SizedBox(height: 24),

            // ── Action buttons ───────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: () {
                    final features = _liveFeatures(
                      Provider.of<DatasetProviderUML>(context, listen: false),
                    );
                    setState(() {
                      _selectedFeature = features.isNotEmpty
                          ? features.first
                          : 'temperature';
                      _selectedObservationId = 1;
                    });
                  },
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: _XC.lightBlue),
                    foregroundColor: _XC.primaryBlue,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(lang.t('Reset', 'Réinitialiser')),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  // ── "Generate Explanations" now re-fetches all data ──
                  onPressed:
                      (_isLoadingSage ||
                          _isLoadingPfi ||
                          _isLoadingShap ||
                          _isLoadingLime)
                      ? null
                      : () {
                          final modelId = activeModel.id?.toString() ?? '';
                          // Force re-fetch by clearing the cache key.
                          _lastFetchedModelId = null;
                          _lastFetchedFeature = null;
                          _fetchAll(modelId);
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _XC.primaryBlue,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: _XC.primaryBlue.withValues(
                      alpha: 0.6,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    minimumSize: const Size(0, 48),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child:
                      (_isLoadingSage ||
                          _isLoadingPfi ||
                          _isLoadingShap ||
                          _isLoadingLime)
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          lang.t(
                            'Generate Explanations',
                            'Générer les explications',
                          ),
                        ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAuthGuard(LanguageProvider lang) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: _InfoAlert(
        icon: Icons.warning_amber_rounded,
        title: lang.t('Sign in required', 'Connexion requise'),
        message: lang.t(
          'You need to be signed in to access Explainability features.',
          'Vous devez être connecté pour accéder aux fonctionnalités d\'explicabilité.',
        ),
        bgColor: _XC.warningBg,
        borderColor: _XC.warningAccent,
        iconColor: _XC.warningAccent,
        textColor: _XC.warningText,
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// REUSABLE INFO ALERT
// ═══════════════════════════════════════════════════════════════

class _InfoAlert extends StatelessWidget {
  final IconData icon;
  final String title, message;
  final Color bgColor, borderColor, iconColor, textColor;

  const _InfoAlert({
    required this.icon,
    required this.title,
    required this.message,
    required this.bgColor,
    required this.borderColor,
    required this.iconColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: GoogleFonts.poppins(fontSize: 14, color: textColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// GLOBAL TAB  – now accepts live SAGE/PFI lists + loading states
// ═══════════════════════════════════════════════════════════════

class _GlobalTab extends StatefulWidget {
  final String selectedFeature;
  final List<_DependencePoint> dependenceData;
  final List<String> availableFeatures;

  // ── Live data (NEW) ──────────────────────────────────────
  final List<_FeatureImportance> sageItems;
  final List<_FeatureImportance> pfiItems;
  final bool isLoadingSage;
  final bool isLoadingPfi;
  final bool isLoadingDependence;
  final String? sageError;
  final String? pfiError;
  final String? dependenceError;

  final ValueChanged<String> onFeatureChanged;
  final String Function(String) featureLabel;
  final String Function(String) featureDescription;
  final String interpretation;
  final LanguageProvider lang;

  const _GlobalTab({
    required this.selectedFeature,
    required this.dependenceData,
    required this.availableFeatures,
    required this.sageItems,
    required this.pfiItems,
    required this.isLoadingSage,
    required this.isLoadingPfi,
    required this.isLoadingDependence,
    this.sageError,
    this.pfiError,
    this.dependenceError,
    required this.onFeatureChanged,
    required this.featureLabel,
    required this.featureDescription,
    required this.interpretation,
    required this.lang,
  });

  @override
  State<_GlobalTab> createState() => _GlobalTabState();
}

class _GlobalTabState extends State<_GlobalTab>
    with SingleTickerProviderStateMixin {
  late TabController _methodTabController;

  @override
  void initState() {
    super.initState();
    _methodTabController = TabController(length: 2, vsync: this);
    // Drive rebuild when sub-tab changes.
    _methodTabController.addListener(() {
      if (!_methodTabController.indexIsChanging) setState(() {});
    });
  }

  @override
  void dispose() {
    _methodTabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Method sub-tabs: SAGE | PFI ─────────────────────
        Container(
          decoration: BoxDecoration(
            color: _XC.backgroundBlue,
            borderRadius: BorderRadius.circular(10),
          ),
          child: TabBar(
            controller: _methodTabController,
            labelColor: _XC.primaryBlue,
            unselectedLabelColor: _XC.textSecondary,
            indicator: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _XC.lightBlue),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            indicatorSize: TabBarIndicatorSize.tab,
            dividerColor: Colors.transparent,
            labelStyle: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            unselectedLabelStyle: GoogleFonts.poppins(fontSize: 13),
            tabs: const [
              Tab(text: '🌐  SAGE'),
              Tab(text: '🔀  PFI'),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Show only the active sub-tab — no IndexedStack, no viewport.
        if (_methodTabController.index == 0)
          _buildMethodColumn(
            method: XAIMethod.sage,
            items: widget.sageItems,
            isLoading: widget.isLoadingSage,
            error: widget.sageError,
            lang: lang,
          )
        else
          _buildMethodColumn(
            method: XAIMethod.pfi,
            items: widget.pfiItems,
            isLoading: widget.isLoadingPfi,
            error: widget.pfiError,
            lang: lang,
          ),
      ],
    );
  }

  Widget _buildMethodColumn({
    required XAIMethod method,
    required List<_FeatureImportance> items,
    required bool isLoading,
    required String? error,
    required LanguageProvider lang,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _MethodInfoBanner(method: method, lang: lang),
        const SizedBox(height: 16),

        // ── Feature importance card with live data ─────────
        _FeatureImportanceCard(
          items: items,
          isLoading: isLoading,
          error: error,
          featureDescription: widget.featureDescription,
          lang: lang,
        ),
        const SizedBox(height: 24),

        // ── SHAP Dependence plot (global tab) ──────────────
        _DependencePlotCard(
          selectedFeature: widget.selectedFeature,
          dependenceData: widget.dependenceData,
          availableFeatures: widget.availableFeatures,
          onFeatureChanged: widget.onFeatureChanged,
          featureLabel: widget.featureLabel,
          interpretation: widget.interpretation,
          isLoading: widget.isLoadingDependence,
          error: widget.dependenceError,
          lang: lang,
        ),
      ],
    );
  }
}

// ── Method Info Banner (unchanged) ────────────────────────────

class _MethodInfoBanner extends StatelessWidget {
  final XAIMethod method;
  final LanguageProvider lang;
  const _MethodInfoBanner({required this.method, required this.lang});

  @override
  Widget build(BuildContext context) {
    final isGlobal = method.isGlobal;
    final accentColor = isGlobal ? _XC.primaryBlue : _XC.successGreen;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: _XC.blueGradient,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accentColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Text(method.emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      method.displayName(lang),
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: _XC.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        isGlobal
                            ? lang.t('Global', 'Global')
                            : lang.t('Local', 'Local'),
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: accentColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  method.shortDescription(lang),
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: _XC.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  method.tooltipTags(lang),
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: accentColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// FEATURE IMPORTANCE CARD  – driven by live [items] + loading
// ═══════════════════════════════════════════════════════════════

class _FeatureImportanceCard extends StatelessWidget {
  // ── NEW parameters (live data) ─────────────────────────────
  final List<_FeatureImportance> items;
  final bool isLoading;
  final String? error;
  // ── Unchanged ───────────────────────────────────────────────
  final String Function(String) featureDescription;
  final LanguageProvider lang;

  const _FeatureImportanceCard({
    required this.items,
    required this.isLoading,
    this.error,
    required this.featureDescription,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<DatasetProviderUML>(context);
    final data = items;

    final rawMax = data.isEmpty
        ? 0.4
        : data.map((f) => f.shap).reduce((a, b) => a > b ? a : b);
    final maxY = ((rawMax / 0.1).ceil() * 0.1).clamp(0.1, 1.0);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _XC.lightBlue),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                lang.t('Feature Importance', 'Importance des variables'),
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _XC.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: lang.t(
                  'Shows which environmental variables have the strongest influence on predictions.',
                  'Montre quelles variables ont la plus forte influence.',
                ),
                child: const Icon(
                  Icons.info_outline,
                  size: 16,
                  color: _XC.textSecondary,
                ),
              ),
              // ── Live data indicator ──────────────────────────
              const Spacer(),
              if (isLoading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _XC.primaryBlue,
                  ),
                )
              else if (error == null && items.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: _XC.successGreen.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _XC.successGreen.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        size: 12,
                        color: _XC.successGreen,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        lang.t('Live', 'En direct'),
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          color: _XC.successGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),

          // Dataset chip
          if (provider.currentDataset != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  const Icon(
                    Icons.dataset_outlined,
                    size: 13,
                    color: _XC.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    lang.t('Dataset: ', 'Jeu de données : ') +
                        provider.currentDataset!.name,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: _XC.textSecondary,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),

          Text(
            lang.t(
              'Overall feature contributions to model predictions',
              'Contributions globales des variables aux prédictions',
            ),
            style: GoogleFonts.poppins(fontSize: 13, color: _XC.textSecondary),
          ),
          const SizedBox(height: 24),

          // Error banner
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _InfoAlert(
                icon: Icons.warning_amber_rounded,
                title: lang.t(
                  'Could not load from server',
                  'Impossible de charger depuis le serveur',
                ),
                message: lang.t(
                  'Showing cached data.',
                  'Affichage des données en cache.',
                ),
                bgColor: _XC.warningBg,
                borderColor: _XC.warningAccent,
                iconColor: _XC.warningAccent,
                textColor: _XC.warningText,
              ),
            ),

          // Chart
          if (isLoading && data.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: CircularProgressIndicator(color: _XC.primaryBlue),
              ),
            )
          else if (data.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  lang.t(
                    'Select a dataset in Dataset Management to see feature importance.',
                    'Sélectionnez un jeu de données pour voir l\'importance des variables.',
                  ),
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: _XC.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            Semantics(
              label:
                  'Feature importance bar chart. ${data.length} features shown.',
              image: true,
              child: SizedBox(
                height: (data.length * 42.0).clamp(160.0, 340.0),
                child: _HorizontalBarChart(
                  key: ValueKey(data.map((e) => e.feature).join()),
                  data: data,
                  maxValue: maxY,
                ),
              ),
            ),
          const SizedBox(height: 24),

          // Feature info grid
          if (data.isNotEmpty)
            LayoutBuilder(
              builder: (ctx, constraints) {
                final cols = constraints.maxWidth > 600 ? 2 : 1;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 12,
                    childAspectRatio: 3.5,
                  ),
                  itemCount: data.length,
                  itemBuilder: (_, i) {
                    final f = data[i];
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _XC.backgroundBlue,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                f.feature,
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _XC.textPrimary,
                                ),
                              ),
                              Text(
                                '${(f.importance * 100).toStringAsFixed(1)}%',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: _XC.primaryBlue,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            featureDescription(f.feature),
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: _XC.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// DEPENDENCE PLOT CARD  – now accepts isLoading + error
// ═══════════════════════════════════════════════════════════════

class _DependencePlotCard extends StatefulWidget {
  final String selectedFeature;
  final List<_DependencePoint> dependenceData;
  final List<String> availableFeatures;
  final ValueChanged<String> onFeatureChanged;
  final String Function(String) featureLabel;
  final String interpretation;
  final bool isLoading; // NEW
  final String? error; // NEW
  final LanguageProvider lang;

  const _DependencePlotCard({
    required this.selectedFeature,
    required this.dependenceData,
    required this.availableFeatures,
    required this.onFeatureChanged,
    required this.featureLabel,
    required this.interpretation,
    required this.isLoading,
    this.error,
    required this.lang,
  });

  @override
  State<_DependencePlotCard> createState() => _DependencePlotCardState();
}

class _DependencePlotCardState extends State<_DependencePlotCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<double> _scaleAnim;
  int _visibleDots = 0;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _scaleAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.elasticOut),
    );
    _runEntrance();
  }

  @override
  void didUpdateWidget(_DependencePlotCard old) {
    super.didUpdateWidget(old);
    if (old.selectedFeature != widget.selectedFeature ||
        old.dependenceData != widget.dependenceData) {
      _runEntrance();
    }
  }

  void _runEntrance() {
    setState(() => _visibleDots = 0);
    _animController.reset();
    _animController.forward();
    for (int i = 0; i < widget.dependenceData.length; i++) {
      Future.delayed(Duration(milliseconds: 80 + i * 60), () {
        if (mounted) setState(() => _visibleDots = i + 1);
      });
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final features = widget.availableFeatures;
    final dependenceData = widget.dependenceData;
    final lang = widget.lang;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _XC.lightBlue),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ─────────────────────────────────────────
          Row(
            children: [
              Text(
                lang.t('SHAP Dependence Plot', 'Graphe de dépendance SHAP'),
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _XC.textPrimary,
                ),
              ),
              const Spacer(),
              if (widget.isLoading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _XC.primaryBlue,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            lang.t(
              'SHAP value vs. feature value for selected feature',
              'Valeur SHAP vs. valeur de la variable sélectionnée',
            ),
            style: GoogleFonts.poppins(fontSize: 13, color: _XC.textSecondary),
          ),
          const SizedBox(height: 16),

          // Error banner
          if (widget.error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _InfoAlert(
                icon: Icons.warning_amber_rounded,
                title: lang.t(
                  'Could not load dependence data',
                  'Impossible de charger les données de dépendance',
                ),
                message: lang.t(
                  'Showing fallback data.',
                  'Affichage des données de secours.',
                ),
                bgColor: _XC.warningBg,
                borderColor: _XC.warningAccent,
                iconColor: _XC.warningAccent,
                textColor: _XC.warningText,
              ),
            ),

          // ── Feature dropdown ────────────────────────────────
          DropdownButtonFormField<String>(
            initialValue: features.contains(widget.selectedFeature)
                ? widget.selectedFeature
                : (features.isNotEmpty ? features.first : null),
            decoration: InputDecoration(
              labelText: lang.t('Feature', 'Variable'),
              labelStyle: GoogleFonts.poppins(
                fontSize: 13,
                color: _XC.textSecondary,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: _XC.lightBlue),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: _XC.lightBlue),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: _XC.primaryBlue),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
            items: features
                .map(
                  (f) => DropdownMenuItem(
                    value: f,
                    child: Text(
                      widget.featureLabel(f),
                      style: GoogleFonts.poppins(fontSize: 13),
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) widget.onFeatureChanged(v);
            },
          ),
          const SizedBox(height: 20),

          // ── Scatter plot ────────────────────────────────────
          if (widget.isLoading && dependenceData.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: CircularProgressIndicator(color: _XC.primaryBlue),
              ),
            )
          else if (dependenceData.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Text(
                  lang.t(
                    'No dependence data available.',
                    'Aucune donnée de dépendance disponible.',
                  ),
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: _XC.textSecondary,
                  ),
                ),
              ),
            )
          else ...[
            _buildScatterPlot(dependenceData, lang),
            const SizedBox(height: 16),
            if (widget.interpretation.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _XC.backgroundBlue,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  widget.interpretation,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: _XC.textSecondary,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildScatterPlot(List<_DependencePoint> data, LanguageProvider lang) {
    final xValues = data.map((p) => p.value);
    final yValues = data.map((p) => p.shap);
    final xMin = xValues.reduce((a, b) => a < b ? a : b);
    final xMax = xValues.reduce((a, b) => a > b ? a : b);
    final yMin = yValues.reduce((a, b) => a < b ? a : b) - 0.05;
    final yMax = yValues.reduce((a, b) => a > b ? a : b) + 0.05;

    return SizedBox(
      height: 260,
      child: FadeTransition(
        opacity: _fadeAnim,
        child: ScaleTransition(
          scale: _scaleAnim,
          child: ScatterChart(
            ScatterChartData(
              minX: xMin,
              maxX: xMax,
              minY: yMin,
              maxY: yMax,
              borderData: FlBorderData(
                show: true,
                border: Border.all(color: _XC.lightBlue),
              ),
              gridData: FlGridData(
                show: true,
                getDrawingHorizontalLine: (_) =>
                    const FlLine(color: _XC.lightBlue, strokeWidth: 0.5),
                getDrawingVerticalLine: (_) =>
                    const FlLine(color: _XC.lightBlue, strokeWidth: 0.5),
              ),
              titlesData: FlTitlesData(
                bottomTitles: AxisTitles(
                  axisNameWidget: Text(
                    widget.featureLabel(widget.selectedFeature),
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: _XC.textSecondary,
                    ),
                  ),
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (v, _) => Text(
                      v.toStringAsFixed(1),
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: _XC.textSecondary,
                      ),
                    ),
                  ),
                ),
                leftTitles: AxisTitles(
                  axisNameWidget: Text(
                    lang.t('SHAP Value', 'Valeur SHAP'),
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: _XC.textSecondary,
                    ),
                  ),
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 36,
                    getTitlesWidget: (v, _) => Text(
                      v.toStringAsFixed(2),
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: _XC.textSecondary,
                      ),
                    ),
                  ),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
              ),
              scatterSpots: data.take(_visibleDots).map((p) {
                return ScatterSpot(
                  p.value,
                  p.shap,
                  dotPainter: FlDotCirclePainter(radius: 5, color: p.color),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// HORIZONTAL BAR CHART  (unchanged)
// ═══════════════════════════════════════════════════════════════

class _HorizontalBarChart extends StatefulWidget {
  final List<_FeatureImportance> data;
  final double maxValue;
  const _HorizontalBarChart({
    super.key,
    required this.data,
    this.maxValue = 0.4,
  });

  @override
  State<_HorizontalBarChart> createState() => _HorizontalBarChartState();
}

class _HorizontalBarChartState extends State<_HorizontalBarChart>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  int? _hoveredIndex;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const labelWidth = 90.0;
    const xAxisHeight = 28.0;
    final maxValue = widget.maxValue;
    final tickCount = (maxValue / 0.1).round().clamp(2, 10);
    final xTicks = List.generate(
      tickCount + 1,
      (i) => (i * maxValue / tickCount),
    );

    return AnimatedBuilder(
      animation: _animation,
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final chartWidth = constraints.maxWidth - labelWidth;
            final chartHeight = constraints.maxHeight - xAxisHeight;
            final barCount = widget.data.length;
            final barSpacing = chartHeight / barCount;
            final barHeight = barSpacing * 0.52;
            final barOffset = (barSpacing - barHeight) / 2;

            return Stack(
              children: [
                Positioned(
                  left: labelWidth,
                  top: 0,
                  width: chartWidth,
                  height: chartHeight,
                  child: CustomPaint(
                    painter: _BarChartGridPainter(
                      ticks: xTicks,
                      maxValue: maxValue,
                      gridColor: _XC.lightBlue,
                    ),
                  ),
                ),

                ...widget.data.asMap().entries.map((e) {
                  final i = e.key;
                  final top = i * barSpacing + barOffset + barHeight / 2 - 10;
                  return Positioned(
                    left: 0,
                    top: top,
                    width: labelWidth - 10,
                    child: Text(
                      e.value.feature,
                      textAlign: TextAlign.right,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: _hoveredIndex == i
                            ? _XC.primaryBlue
                            : _XC.textPrimary,
                        fontWeight: _hoveredIndex == i
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
                  );
                }),

                ...widget.data.asMap().entries.map((e) {
                  final i = e.key;
                  final barW =
                      (e.value.shap / maxValue) * chartWidth * _animation.value;
                  final top = i * barSpacing + barOffset;
                  final isHovered = _hoveredIndex == i;

                  return Positioned(
                    left: labelWidth,
                    top: top,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      onEnter: (_) => setState(() => _hoveredIndex = i),
                      onExit: (_) => setState(() => _hoveredIndex = null),
                      child: Tooltip(
                        message:
                            '${e.value.feature}: ${(e.value.shap * 100).toStringAsFixed(1)}%',
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: barW,
                          height: barHeight,
                          decoration: BoxDecoration(
                            color: isHovered ? _XC.hoverBlue : _XC.primaryBlue,
                            borderRadius: const BorderRadius.only(
                              topRight: Radius.circular(5),
                              bottomRight: Radius.circular(5),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),

                ...xTicks.map((tick) {
                  final x = labelWidth + (tick / maxValue) * chartWidth;
                  return Positioned(
                    left: x - 12,
                    top: chartHeight + 6,
                    child: SizedBox(
                      width: 24,
                      child: Text(
                        tick.toStringAsFixed(1),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: _XC.textSecondary,
                        ),
                      ),
                    ),
                  );
                }),

                Positioned(
                  left: labelWidth,
                  top: chartHeight,
                  width: chartWidth,
                  height: 1,
                  child: Container(color: _XC.lightBlue),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _BarChartGridPainter extends CustomPainter {
  final List<double> ticks;
  final double maxValue;
  final Color gridColor;
  const _BarChartGridPainter({
    required this.ticks,
    required this.maxValue,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (final tick in ticks) {
      final x = (tick / maxValue) * size.width;
      double y = 0;
      while (y < size.height) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x, (y + 4).clamp(0, size.height)),
          paint,
        );
        y += 8;
      }
    }
  }

  @override
  bool shouldRepaint(_BarChartGridPainter old) => false;
}

// ═══════════════════════════════════════════════════════════════
// LOCAL TAB  – now receives separate SHAP / LIME lists
// ═══════════════════════════════════════════════════════════════

class _LocalTab extends StatefulWidget {
  final int selectedObservationId;
  final List<_Observation> observations;
  final bool isLoadingObservations;
  final ValueChanged<int> onObservationChanged;
  final String
  modelId; // ← NEW: for fetching observations by num_enregistrement

  // ── Live data (NEW) ──────────────────────────────────────
  final List<_LocalExplanation> shapExplanations;
  final List<_LocalExplanation> limeExplanations;
  final bool isLoadingShap;
  final bool isLoadingLime;
  final String? shapError;
  final String? limeError;

  // ── SHAP Dependence (shown only in SHAP sub-tab) ─────────
  final String selectedFeature;
  final List<_DependencePoint> dependenceData;
  final List<String> availableFeatures;
  final ValueChanged<String> onFeatureChanged;
  final String Function(String) featureLabel;
  final String interpretation;
  final bool isLoadingDependence;
  final String? dependenceError;

  final String Function(String, bool) localInterpretation;
  final LanguageProvider lang;
  final void Function(Map<String, double>) onExplainWithEdited;
  final void Function(Map<String, double>) onPredictWithEdited;
  final bool isLoadingPredict;
  final String? predictResult;
  final String? predictError;

  const _LocalTab({
    required this.selectedObservationId,
    required this.observations,
    required this.isLoadingObservations,
    required this.onObservationChanged,
    required this.modelId,
    required this.shapExplanations,
    required this.limeExplanations,
    required this.isLoadingShap,
    required this.isLoadingLime,
    this.shapError,
    this.limeError,
    required this.selectedFeature,
    required this.dependenceData,
    required this.availableFeatures,
    required this.onFeatureChanged,
    required this.featureLabel,
    required this.interpretation,
    required this.isLoadingDependence,
    this.dependenceError,
    required this.localInterpretation,
    required this.lang,
    required this.onExplainWithEdited,
    required this.onPredictWithEdited,
    required this.isLoadingPredict,
    this.predictResult,
    this.predictError,
  });

  @override
  State<_LocalTab> createState() => _LocalTabState();
}

class _LocalTabState extends State<_LocalTab>
    with SingleTickerProviderStateMixin {
  late TabController _methodTabController;

  /// Editable feature values for the currently selected observation.
  /// Initialised when the observation changes; the user can modify them
  /// before requesting a new explanation.
  Map<String, double> _editedValues = {};

  /// TextEditingControllers keyed by feature name so the form fields
  /// retain focus and cursor position while the user types.
  final Map<String, TextEditingController> _controllers = {};

  @override
  void initState() {
    super.initState();
    _methodTabController = TabController(length: 2, vsync: this);
    _methodTabController.addListener(() {
      if (!_methodTabController.indexIsChanging) setState(() {});
    });
    // Initialise controllers for the first observation.
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncControllers());
  }

  @override
  void didUpdateWidget(_LocalTab old) {
    super.didUpdateWidget(old);
    // If the selected observation changed, reset edited values.
    if (old.selectedObservationId != widget.selectedObservationId) {
      _syncControllers();
      return;
    }
    // If feature set changed (new model loaded or observations fetched),
    // reset too. Compare by length + first/last ID to detect content change
    // without relying on object identity which won't fire when the list is
    // rebuilt with the same reference.
    final oldObs = old.observations;
    final newObs = widget.observations;
    if (oldObs.length != newObs.length ||
        (newObs.isNotEmpty &&
            (oldObs.isEmpty ||
                oldObs.first.id != newObs.first.id ||
                oldObs.last.id != newObs.last.id))) {
      _syncControllers();
    }
  }

  /// Syncs [_editedValues] and [_controllers] to the current observation.
  /// No-op when observations have not been loaded yet.
  void _syncControllers() {
    if (widget.observations.isEmpty) return;

    final obs = _selectedObservation;
    _editedValues = Map<String, double>.from(obs.featureValues);
    // Dispose old controllers.
    for (final c in _controllers.values) {
      c.dispose();
    }
    _controllers.clear();
    for (final entry in _editedValues.entries) {
      _controllers[entry.key] = TextEditingController(
        // Show up to 6 significant digits; strip trailing zeros.
        text: entry.value == 0.0
            ? '0'
            : entry.value
                  .toStringAsFixed(6)
                  .replaceAll(RegExp(r'0+$'), '')
                  .replaceAll(RegExp(r'\.$'), ''),
      );
    }
    if (mounted) setState(() {});
  }

  /// Updates edited values when feature values are loaded from the backend.
  /// Called by _LocalMethodView when an observation is successfully loaded.
  void _onFeatureValuesLoaded(Map<String, double> featureValues) {
    debugPrint(
      '📋 [_LocalTab] Updating edited values: ${featureValues.length} features',
    );
    _editedValues = Map<String, double>.from(featureValues);
    // Dispose old controllers
    for (final c in _controllers.values) {
      c.dispose();
    }
    _controllers.clear();
    // Create new controllers with the loaded values
    for (final entry in _editedValues.entries) {
      _controllers[entry.key] = TextEditingController(
        text: entry.value == 0.0
            ? '0'
            : entry.value
                  .toStringAsFixed(6)
                  .replaceAll(RegExp(r'0+$'), '')
                  .replaceAll(RegExp(r'\.$'), ''),
      );
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _methodTabController.dispose();
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  _Observation get _selectedObservation {
    if (widget.observations.isEmpty) {
      // Return a dummy observation with no feature values while loading.
      return const _Observation(0, '—', '—', 1.0, featureValues: {});
    }
    return widget.observations.firstWhere(
      (o) => o.id == widget.selectedObservationId,
      orElse: () => widget.observations.first,
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── SHAP | LIME sub-tab bar ─────────────────────────
        Container(
          decoration: BoxDecoration(
            color: _XC.backgroundBlue,
            borderRadius: BorderRadius.circular(10),
          ),
          child: TabBar(
            controller: _methodTabController,
            labelColor: _XC.successGreen,
            unselectedLabelColor: _XC.textSecondary,
            indicator: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _XC.lightBlue),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            indicatorSize: TabBarIndicatorSize.tab,
            dividerColor: Colors.transparent,
            labelStyle: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            unselectedLabelStyle: GoogleFonts.poppins(fontSize: 13),
            tabs: const [
              Tab(text: '🎯  SHAP'),
              Tab(text: '🔬  LIME'),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Show only the active sub-tab — no IndexedStack, no viewport.
        if (_methodTabController.index == 0)
          _LocalMethodView(
            method: XAIMethod.shap,
            selectedObservationId: widget.selectedObservationId,
            observations: widget.observations,
            isLoadingObservations: widget.isLoadingObservations,
            onObservationChanged: (id) {
              widget.onObservationChanged(id);
            },
            modelId: widget.modelId,
            onFeatureValuesLoaded: _onFeatureValuesLoaded,
            localExplanations: widget.shapExplanations,
            isLoadingExplanations: widget.isLoadingShap,
            explanationError: widget.shapError,
            observation: _selectedObservation,
            editedValues: _editedValues,
            controllers: _controllers,
            onFieldChanged: (feature, value) {
              setState(() => _editedValues[feature] = value);
            },
            onExplainWithEdited: () =>
                widget.onExplainWithEdited(_editedValues),
            onPredictWithEdited: () =>
                widget.onPredictWithEdited(_editedValues),
            isLoadingPredict: widget.isLoadingPredict,
            predictResult: widget.predictResult,
            predictError: widget.predictError,
            localInterpretation: widget.localInterpretation,
            selectedFeature: widget.selectedFeature,
            dependenceData: widget.dependenceData,
            availableFeatures: widget.availableFeatures,
            onFeatureChanged: widget.onFeatureChanged,
            featureLabel: widget.featureLabel,
            interpretation: widget.interpretation,
            isLoadingDependence: widget.isLoadingDependence,
            dependenceError: widget.dependenceError,
            lang: lang,
          )
        else
          _LocalMethodView(
            method: XAIMethod.lime,
            selectedObservationId: widget.selectedObservationId,
            observations: widget.observations,
            isLoadingObservations: widget.isLoadingObservations,
            onObservationChanged: (id) {
              widget.onObservationChanged(id);
            },
            modelId: widget.modelId,
            onFeatureValuesLoaded: _onFeatureValuesLoaded,
            localExplanations: widget.limeExplanations,
            isLoadingExplanations: widget.isLoadingLime,
            explanationError: widget.limeError,
            observation: _selectedObservation,
            editedValues: _editedValues,
            controllers: _controllers,
            onFieldChanged: (feature, value) {
              setState(() => _editedValues[feature] = value);
            },
            onExplainWithEdited: () =>
                widget.onExplainWithEdited(_editedValues),
            onPredictWithEdited: () =>
                widget.onPredictWithEdited(_editedValues),
            isLoadingPredict: widget.isLoadingPredict,
            predictResult: widget.predictResult,
            predictError: widget.predictError,
            localInterpretation: widget.localInterpretation,
            selectedFeature: widget.selectedFeature,
            dependenceData: widget.dependenceData,
            availableFeatures: widget.availableFeatures,
            onFeatureChanged: widget.onFeatureChanged,
            featureLabel: widget.featureLabel,
            interpretation: widget.interpretation,
            isLoadingDependence: widget.isLoadingDependence,
            dependenceError: widget.dependenceError,
            lang: lang,
          ),
      ],
    );
  }
}

// ── Local Method View ──────────────────────────────────────────

class _LocalMethodView extends StatefulWidget {
  final XAIMethod method;
  final int selectedObservationId;
  final _Observation observation;
  final List<_Observation> observations;
  final List<_LocalExplanation> localExplanations;
  final bool isLoadingObservations;
  final bool isLoadingExplanations;
  final String? explanationError;
  final ValueChanged<int> onObservationChanged;
  final String Function(String, bool) localInterpretation;
  final LanguageProvider lang;
  final String
  modelId; // ← NEW: for fetching observations by num_enregistrement
  final void Function(Map<String, double>)?
  onFeatureValuesLoaded; // ← NEW: callback when values are fetched

  // ── Editable form ───────────────────────────────────────────
  final Map<String, double> editedValues;
  final Map<String, TextEditingController> controllers;
  final void Function(String feature, double value) onFieldChanged;
  final VoidCallback onExplainWithEdited;
  final VoidCallback onPredictWithEdited;
  final bool isLoadingPredict;
  final String? predictResult;
  final String? predictError;

  // ── SHAP Dependence (only used when method == shap) ─────────
  final String selectedFeature;
  final List<_DependencePoint> dependenceData;
  final List<String> availableFeatures;
  final ValueChanged<String> onFeatureChanged;
  final String Function(String) featureLabel;
  final String interpretation;
  final bool isLoadingDependence;
  final String? dependenceError;

  const _LocalMethodView({
    required this.method,
    required this.selectedObservationId,
    required this.observation,
    required this.observations,
    required this.localExplanations,
    required this.isLoadingObservations,
    required this.isLoadingExplanations,
    this.explanationError,
    required this.onObservationChanged,
    required this.localInterpretation,
    required this.lang,
    required this.modelId,
    this.onFeatureValuesLoaded,
    required this.editedValues,
    required this.controllers,
    required this.onFieldChanged,
    required this.onExplainWithEdited,
    required this.onPredictWithEdited,
    required this.isLoadingPredict,
    this.predictResult,
    this.predictError,
    required this.selectedFeature,
    required this.dependenceData,
    required this.availableFeatures,
    required this.onFeatureChanged,
    required this.featureLabel,
    required this.interpretation,
    required this.isLoadingDependence,
    this.dependenceError,
  });

  @override
  State<_LocalMethodView> createState() => _LocalMethodViewState();
}

class _LocalMethodViewState extends State<_LocalMethodView> {
  final TextEditingController _rowInputController = TextEditingController();
  String? _rowError;
  bool _isLoadingRow = false;

  @override
  void initState() {
    super.initState();
    _rowInputController.text = widget.selectedObservationId > 0
        ? widget.selectedObservationId.toString()
        : '';
  }

  @override
  void didUpdateWidget(_LocalMethodView old) {
    super.didUpdateWidget(old);
    if (old.selectedObservationId != widget.selectedObservationId &&
        _rowInputController.text != widget.selectedObservationId.toString()) {
      _rowInputController.text = widget.selectedObservationId.toString();
      _rowError = null;
    }
    // Loading finished — clear spinner when the parent echoes the new ID back.
    if (_isLoadingRow &&
        old.selectedObservationId != widget.selectedObservationId) {
      setState(() => _isLoadingRow = false);
    }
  }

  @override
  void dispose() {
    _rowInputController.dispose();
    super.dispose();
  }

  /// Only clears the error text while the user is typing — no side effects.
  void _onRowChanged(String text) {
    if (_rowError != null) setState(() => _rowError = null);
  }

  /// Called when the user taps **Load** (or presses Enter).
  /// Fetches the observation from the backend by num_enregistrement,
  /// loads its feature values, and notifies the parent.
  Future<void> _onLoadRow() async {
    final text = _rowInputController.text.trim();
    final numEnregistrement = int.tryParse(text);
    if (numEnregistrement == null) {
      setState(
        () => _rowError = widget.lang.t(
          'Enter a valid row number',
          'Saisissez un numéro de ligne valide',
        ),
      );
      return;
    }

    if (widget.observations.isEmpty) {
      setState(
        () => _rowError = widget.lang.t(
          'No rows loaded yet',
          'Aucune ligne chargée',
        ),
      );
      return;
    }

    // Validate that the row exists locally (before attempting backend fetch)
    _Observation? localObs;
    try {
      localObs = widget.observations.firstWhere(
        (o) => o.id == numEnregistrement,
      );
    } catch (e) {
      localObs = null;
    }
    if (localObs == null) {
      final minId = widget.observations
          .map((o) => o.id)
          .reduce((a, b) => a < b ? a : b);
      final maxId = widget.observations
          .map((o) => o.id)
          .reduce((a, b) => a > b ? a : b);
      setState(
        () => _rowError = widget.lang.t(
          'Row not found (available: $minId – $maxId)',
          'Ligne introuvable (disponible : $minId – $maxId)',
        ),
      );
      return;
    }

    setState(() {
      _rowError = null;
      _isLoadingRow = true;
    });

    try {
      Map<String, double> featureValues = {};

      // ── Strategy 1: use already-loaded local observation cache ──────────────
      // This avoids a network round-trip and is always correct because
      // _datasetObservations was already inverse-transformed by the backend.
      final localObs = widget.observations.cast<_Observation?>().firstWhere(
        (o) => o?.id == numEnregistrement,
        orElse: () => null,
      );

      if (localObs != null && localObs.featureValues.isNotEmpty) {
        debugPrint(
          '✅ [Load] Using cached observation for row $numEnregistrement '
          '(${localObs.featureValues.length} features)',
        );
        featureValues = Map<String, double>.from(localObs.featureValues);
      } else {
        // ── Strategy 2: fetch from backend /observations/by-num ─────────────
        debugPrint(
          '📥 [Load] Cache miss — fetching row $numEnregistrement from backend…',
        );
        final obsData =
            await ExplainabilityService.getObservationByNumEnregistrement(
              modelId: widget.modelId,
              numEnregistrement: numEnregistrement,
            );

        if (!mounted) return;

        // Response envelope: { feature_cols, samples: [{ observation_id, num_enregistrement, data }] }
        final samples = obsData['samples'] as List<dynamic>? ?? [];
        final sampleMap = samples.isNotEmpty && samples.first is Map
            ? Map<String, dynamic>.from(samples.first as Map)
            : <String, dynamic>{};
        final data = sampleMap['data'] is Map
            ? Map<String, dynamic>.from(sampleMap['data'] as Map)
            : <String, dynamic>{};

        for (final entry in data.entries) {
          featureValues[entry.key.toString()] =
              double.tryParse(entry.value.toString()) ?? 0.0;
        }
        debugPrint(
          '✅ [Load] Backend observation loaded: ${featureValues.length} features',
        );
      }

      if (!mounted) return;

      // Notify parent to update selected observation and pass feature values.
      if (mounted) setState(() => _isLoadingRow = false);
      widget.onObservationChanged(numEnregistrement);
      widget.onFeatureValuesLoaded?.call(featureValues);
    } catch (e) {
      debugPrint('❌ [Load] Error fetching observation: $e');
      if (mounted) {
        setState(
          () => _rowError = widget.lang.t(
            'Failed to load observation: $e',
            'Échec du chargement de l\'observation : $e',
          ),
        );
        _isLoadingRow = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    final sorted = [...widget.localExplanations]
      ..sort((a, b) => b.impact.abs().compareTo(a.impact.abs()));

    // Current observation label (class value).
    final currentLabel = widget.observation.species;
    final minId = widget.observations.isEmpty
        ? 1
        : widget.observations.map((o) => o.id).reduce((a, b) => a < b ? a : b);
    final maxId = widget.observations.isEmpty
        ? 0
        : widget.observations.map((o) => o.id).reduce((a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _MethodInfoBanner(method: widget.method, lang: lang),
        const SizedBox(height: 16),

        // ── Instance selector + editable form ──────────────
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _XC.lightBlue),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  const Icon(
                    Icons.manage_search_rounded,
                    size: 20,
                    color: _XC.primaryBlue,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    lang.selectObservation,
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _XC.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                lang.t(
                  'Type a row number to instantly load its feature values.',
                  'Tapez un numéro de ligne pour charger instantanément ses valeurs.',
                ),
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: _XC.textSecondary,
                ),
              ),
              const SizedBox(height: 16),

              // ── Row number text input ──────────────────────
              if (widget.isLoadingObservations)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _XC.primaryBlue,
                    ),
                  ),
                )
              else ...[
                // ── Input row: number field + Load button + current badge ──
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Number input ───────────────────────
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.observations.isEmpty
                                ? lang.t(
                                    'Instance number',
                                    'Numéro d\'instance',
                                  )
                                : lang.t(
                                    'Instance number ($minId – $maxId)',
                                    'Numéro d\'instance ($minId – $maxId)',
                                  ),
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: _XC.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _rowInputController,
                            keyboardType: TextInputType.number,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: _XC.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: _XC.lightBlue,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: _XC.lightBlue,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: _XC.primaryBlue,
                                  width: 1.5,
                                ),
                              ),
                              errorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: _XC.dangerRed,
                                ),
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              prefixIcon: const Icon(
                                Icons.tag_rounded,
                                size: 18,
                                color: _XC.primaryBlue,
                              ),
                              errorText: _rowError,
                            ),
                            onChanged: _onRowChanged,
                            onFieldSubmitted: (_) => _onLoadRow(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),

                    // ── Load button ────────────────────────
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Invisible spacer matching the label height above field
                        Text(' ', style: GoogleFonts.poppins(fontSize: 12)),
                        const SizedBox(height: 6),
                        SizedBox(
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed:
                                (_isLoadingRow ||
                                    widget.isLoadingObservations ||
                                    widget.observations.isEmpty)
                                ? null
                                : _onLoadRow,
                            icon: _isLoadingRow
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.download_rounded, size: 18),
                            label: Text(
                              lang.t('Load', 'Charger'),
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _XC.primaryBlue,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: _XC.primaryBlue
                                  .withValues(alpha: 0.45),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),

                    // ── Loaded row badge ───────────────────
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            lang.t('Loaded row', 'Ligne chargée'),
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: _XC.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: _isLoadingRow
                                  ? _XC.paleBlue
                                  : _XC.backgroundBlue,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _isLoadingRow
                                    ? _XC.primaryBlue
                                    : _XC.lightBlue,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _isLoadingRow
                                      ? Icons.hourglass_top_rounded
                                      : Icons.table_rows_outlined,
                                  size: 16,
                                  color: _XC.primaryBlue,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _isLoadingRow
                                        ? lang.t('Loading…', 'Chargement…')
                                        : 'Row #${widget.selectedObservationId}'
                                              '${currentLabel.isNotEmpty && currentLabel != '—' ? '  ·  $currentLabel' : ''}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: _XC.textPrimary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // ── Editable feature form ──────────────────
                Row(
                  children: [
                    const Icon(
                      Icons.edit_note_rounded,
                      size: 16,
                      color: _XC.primaryBlue,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      lang.t('Feature Values', 'Valeurs des attributs'),
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _XC.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      lang.t(
                        'Edit & explain custom values',
                        'Modifiez et expliquez des valeurs personnalisées',
                      ),
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: _XC.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Form grid — 2 columns on wide screens
                if (widget.editedValues.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      lang.t(
                        'No feature values available. Select a model and generate explanations first.',
                        'Aucune valeur disponible. Sélectionnez un modèle et générez d\'abord les explications.',
                      ),
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: _XC.textSecondary,
                      ),
                    ),
                  )
                else
                  LayoutBuilder(
                    builder: (ctx, constraints) {
                      final cols = constraints.maxWidth > 600 ? 2 : 1;
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 4.0,
                        ),
                        itemCount: widget.editedValues.length,
                        itemBuilder: (_, i) {
                          final feature = widget.editedValues.keys.toList()[i];
                          return _EditableFeatureField(
                            feature: feature,
                            controller: widget.controllers[feature]!,
                            onChanged: (value) =>
                                widget.onFieldChanged(feature, value),
                            lang: lang,
                          );
                        },
                      );
                    },
                  ),
                const SizedBox(height: 20),

                // ── Predict result banner ──────────────────
                if (widget.predictResult != null || widget.predictError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: widget.predictError != null
                            ? _XC.warningBg
                            : _XC.successLight,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: widget.predictError != null
                              ? _XC.warningAccent
                              : _XC.successGreen,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            widget.predictError != null
                                ? Icons.warning_amber_rounded
                                : Icons.check_circle_outline,
                            size: 18,
                            color: widget.predictError != null
                                ? _XC.warningAccent
                                : _XC.successGreen,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: widget.predictError != null
                                ? Text(
                                    lang.t(
                                      'Prediction failed',
                                      'Échec de la prédiction',
                                    ),
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      color: _XC.warningText,
                                    ),
                                  )
                                : RichText(
                                    text: TextSpan(
                                      style: GoogleFonts.poppins(
                                        fontSize: 13,
                                        color: _XC.textPrimary,
                                      ),
                                      children: [
                                        TextSpan(
                                          text: lang.t(
                                            'Prediction: ',
                                            'Prédiction : ',
                                          ),
                                        ),
                                        TextSpan(
                                          text: widget.predictResult ?? '—',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: _XC.successGreen,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // ── Predict + Explain buttons ──────────────
                Row(
                  children: [
                    // Predict button
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: ElevatedButton.icon(
                          onPressed: widget.isLoadingPredict
                              ? null
                              : widget.onPredictWithEdited,
                          icon: widget.isLoadingPredict
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.bolt_rounded, size: 18),
                          label: Text(
                            lang.t('Predict', 'Prédire'),
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _XC.successGreen,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: _XC.successGreen
                                .withValues(alpha: 0.55),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Explain button
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: ElevatedButton.icon(
                          onPressed: widget.isLoadingExplanations
                              ? null
                              : widget.onExplainWithEdited,
                          icon: widget.isLoadingExplanations
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.psychology_alt_rounded,
                                  size: 18,
                                ),
                          label: Text(
                            lang.t('Explain', 'Expliquer'),
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _XC.primaryBlue,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: _XC.primaryBlue.withValues(
                              alpha: 0.55,
                            ),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),

        // ── Explanation panel ──────────────────────────────
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _XC.lightBlue),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    lang.t(
                      'Feature Contributions',
                      'Contributions des variables',
                    ),
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _XC.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  if (widget.isLoadingExplanations)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _XC.primaryBlue,
                      ),
                    )
                  else if (widget.explanationError == null &&
                      widget.localExplanations.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _XC.successGreen.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _XC.successGreen.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.check_circle_outline,
                            size: 12,
                            color: _XC.successGreen,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            lang.t('Live', 'En direct'),
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              color: _XC.successGreen,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                lang.t(
                  'How each feature influences this specific prediction',
                  'Comment chaque variable influence cette prédiction spécifique',
                ),
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: _XC.textSecondary,
                ),
              ),
              const SizedBox(height: 20),

              if (widget.explanationError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _InfoAlert(
                    icon: Icons.warning_amber_rounded,
                    title: lang.t(
                      'Could not load explanation',
                      'Impossible de charger l\'explication',
                    ),
                    message: lang.t(
                      'Showing cached data. Try "Generate Explanations".',
                      'Affichage des données en cache. Essayez "Générer les explications".',
                    ),
                    bgColor: _XC.warningBg,
                    borderColor: _XC.warningAccent,
                    iconColor: _XC.warningAccent,
                    textColor: _XC.warningText,
                  ),
                ),

              if (widget.isLoadingExplanations &&
                  widget.localExplanations.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: CircularProgressIndicator(color: _XC.primaryBlue),
                  ),
                )
              else ...[
                _SHAPWaterfallChart(explanations: sorted, lang: lang),
                const SizedBox(height: 24),
                ...sorted.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: _FeatureContributionItem(
                      featureName: item.feature,
                      featureValue: item.value,
                      impactLabel: item.positive
                          ? '+${(item.impact.abs() * 100).toStringAsFixed(0)}%'
                          : '-${(item.impact.abs() * 100).toStringAsFixed(0)}%',
                      impactFraction: item.impact.abs().clamp(0.0, 1.0),
                      shapValue: item.shap,
                      color: item.positive ? _XC.successGreen : _XC.dangerRed,
                      isPositive: item.positive,
                      interpretation: widget.localInterpretation(
                        item.feature,
                        item.positive,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        // ── SHAP Dependence plot (SHAP tab only) ───────────
        if (widget.method == XAIMethod.shap) ...[
          const SizedBox(height: 24),
          _DependencePlotCard(
            selectedFeature: widget.selectedFeature,
            dependenceData: widget.dependenceData,
            availableFeatures: widget.availableFeatures,
            onFeatureChanged: widget.onFeatureChanged,
            featureLabel: widget.featureLabel,
            interpretation: widget.interpretation,
            isLoading: widget.isLoadingDependence,
            error: widget.dependenceError,
            lang: lang,
          ),
        ],
      ],
    );
  }
}

// ── SHAP Waterfall Chart (unchanged) ────────────────────────────

class _SHAPWaterfallChart extends StatelessWidget {
  final List<_LocalExplanation> explanations;
  final LanguageProvider lang;

  const _SHAPWaterfallChart({required this.explanations, required this.lang});

  @override
  Widget build(BuildContext context) {
    if (explanations.isEmpty) return const SizedBox.shrink();
    final maxAbs = explanations
        .map((e) => e.shap.abs())
        .fold(0.0, (a, b) => a > b ? a : b);
    final barMax = maxAbs == 0 ? 1.0 : maxAbs;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.bar_chart_rounded,
              size: 16,
              color: _XC.primaryBlue,
            ),
            const SizedBox(width: 6),
            Text(
              lang.t('SHAP Waterfall', 'Cascade SHAP'),
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _XC.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...explanations.map((item) {
          final color = item.positive ? _XC.successGreen : _XC.dangerRed;
          final fraction = (item.shap.abs() / barMax).clamp(0.0, 1.0);
          final shapSign = item.shap >= 0 ? '+' : '';
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 90,
                  child: Text(
                    item.feature,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: _XC.textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(width: 1, height: 20, color: _XC.lightBlue),
                const SizedBox(width: 4),
                Expanded(
                  child: LayoutBuilder(
                    builder: (ctx, constraints) {
                      final barW = constraints.maxWidth * fraction;
                      return Stack(
                        alignment: item.positive
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        children: [
                          Container(
                            height: 20,
                            width: barW,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$shapSign${item.shap.toStringAsFixed(3)}',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _ColorLegendDot(
              color: _XC.successGreen,
              label: lang.t('Positive impact', 'Impact positif'),
            ),
            const SizedBox(width: 20),
            _ColorLegendDot(
              color: _XC.dangerRed,
              label: lang.t('Negative impact', 'Impact négatif'),
            ),
          ],
        ),
      ],
    );
  }
}

// ── Color legend dot (unchanged) ───────────────────────────────

class _ColorLegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _ColorLegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: GoogleFonts.poppins(fontSize: 10, color: _XC.textSecondary),
        ),
      ],
    );
  }
}

// ── Feature Contribution Item (unchanged) ──────────────────────

class _FeatureContributionItem extends StatelessWidget {
  final String featureName;
  final double featureValue;
  final String impactLabel;
  final double impactFraction;
  final double shapValue;
  final Color color;
  final bool isPositive;
  final String interpretation;

  const _FeatureContributionItem({
    required this.featureName,
    required this.featureValue,
    required this.impactLabel,
    required this.impactFraction,
    required this.shapValue,
    required this.color,
    required this.isPositive,
    required this.interpretation,
  });

  @override
  Widget build(BuildContext context) {
    final shapSign = shapValue >= 0 ? '+' : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(
                  featureName,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '= $featureValue',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: _XC.textSecondary,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: color.withValues(alpha: 0.30)),
                  ),
                  child: Text(
                    'SHAP $shapSign${shapValue.toStringAsFixed(2)}',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  impactLabel,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  isPositive ? Icons.trending_up : Icons.trending_down,
                  size: 16,
                  color: color,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          height: 10,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: impactFraction,
            child: Container(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          interpretation,
          style: GoogleFonts.poppins(fontSize: 11, color: _XC.textSecondary),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// EDITABLE FEATURE FIELD  – one text-input per feature attribute
// ═══════════════════════════════════════════════════════════════

class _EditableFeatureField extends StatelessWidget {
  final String feature;
  final TextEditingController controller;
  final void Function(double) onChanged;
  final LanguageProvider lang;

  const _EditableFeatureField({
    required this.feature,
    required this.controller,
    required this.onChanged,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Feature label badge
        Container(
          constraints: const BoxConstraints(minWidth: 0, maxWidth: 130),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: _XC.backgroundBlue,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(8),
              bottomLeft: Radius.circular(8),
            ),
            border: Border.all(color: _XC.lightBlue),
          ),
          child: Tooltip(
            message: feature,
            child: Text(
              feature,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _XC.textPrimary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        // Numeric text field
        Expanded(
          child: SizedBox(
            height: 38,
            child: TextFormField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(
                signed: true,
                decimal: true,
              ),
              style: GoogleFonts.poppins(fontSize: 13, color: _XC.textPrimary),
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 0,
                ),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(8),
                    bottomRight: Radius.circular(8),
                  ),
                  borderSide: const BorderSide(color: _XC.lightBlue),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(8),
                    bottomRight: Radius.circular(8),
                  ),
                  borderSide: const BorderSide(color: _XC.lightBlue),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(8),
                    bottomRight: Radius.circular(8),
                  ),
                  borderSide: const BorderSide(
                    color: _XC.primaryBlue,
                    width: 1.5,
                  ),
                ),
                filled: true,
                fillColor: Colors.white,
                hintText: '0.0',
                hintStyle: GoogleFonts.poppins(
                  fontSize: 12,
                  color: _XC.textSecondary.withValues(alpha: 0.5),
                ),
              ),
              onChanged: (text) {
                final parsed = double.tryParse(text.replaceAll(',', '.'));
                if (parsed != null) onChanged(parsed);
              },
            ),
          ),
        ),
      ],
    );
  }
}