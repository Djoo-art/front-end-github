import 'dart:math' as math;
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/domain_models.dart';
import '../providers/dataset_provider_uml.dart';
import '../providers/language_provider.dart';
import '../services/api_service.dart';
import '../services/preprocessing_engine.dart';

// ── Top-level function for compute() — runs in a background isolate ──
// Must be top-level (not a method) so Flutter can spawn it.
Map<String, dynamic> _analyzeDatasetIsolate(Map<String, dynamic> args) {
  final features = List<String>.from(args['features'] as List);
  final columnTypes = Map<String, String>.from(args['columnTypes'] as Map);
  final rows = List<Map<String, dynamic>>.from(
    (args['rows'] as List).map((r) => Map<String, dynamic>.from(r as Map)),
  );

  // Missing values
  final missing = <String, int>{};
  for (final f in features) {
    int cnt = 0;
    for (final row in rows) {
      final v = row[f]?.toString().trim() ?? '';
      if (v.isEmpty || v.toLowerCase() == 'null' || v.toLowerCase() == 'na') {
        cnt++;
      }
    }
    missing[f] = cnt;
  }

  // Numeric values & outliers
  final numericVals = <String, List<double>>{};
  final outliers = <String, int>{};
  final categorical = <String>[];

  for (final f in features) {
    final raw = columnTypes[f] ?? 'string';
    if (raw == 'int' || raw == 'double') {
      final vals = rows
          .map((r) => double.tryParse(r[f]?.toString() ?? ''))
          .whereType<double>()
          .toList();
      numericVals[f] = vals;
      outliers[f] = _countOutliersIQRIsolate(vals);
    } else {
      categorical.add(f);
    }
  }

  // ── Drop-feature recommendations ─────────────────────────
  final dropRecommendations = <Map<String, dynamic>>[];

  for (final f in features) {
    // 1. Zero variance (all values identical)
    if (numericVals.containsKey(f)) {
      final vals = numericVals[f]!;
      if (vals.isNotEmpty) {
        final minV = vals.reduce((a, b) => a < b ? a : b);
        final maxV = vals.reduce((a, b) => a > b ? a : b);
        if (maxV - minV < 1e-10) {
          dropRecommendations.add({
            'feature': f,
            'reason': 'zero_variance',
            'detail': 'constant value = ${minV.toStringAsFixed(4)}',
          });
          continue;
        }
        // 2. Near-zero variance (std / mean < 0.01 and >95% same value)
        final mean = vals.reduce((a, b) => a + b) / vals.length;
        double varSum = 0;
        for (final v in vals) {
          varSum += (v - mean) * (v - mean);
        }
        final std = math.sqrt(varSum / vals.length);
        final cv = mean.abs() > 1e-10 ? std / mean.abs() : double.infinity;
        if (cv < 0.01) {
          dropRecommendations.add({
            'feature': f,
            'reason': 'near_zero_variance',
            'detail': 'CV = ${cv.toStringAsFixed(4)}',
          });
          continue;
        }
      }
    } else {
      // Categorical: check if single unique value
      final unique = rows.map((r) => r[f]?.toString() ?? '').toSet();
      if (unique.length <= 1) {
        dropRecommendations.add({
          'feature': f,
          'reason': 'zero_variance',
          'detail': 'single category: "${unique.firstOrNull ?? ''}"',
        });
        continue;
      }
    }

    // 3. High missing rate (>40%)
    final nMissing = missing[f] ?? 0;
    if (rows.isNotEmpty && nMissing / rows.length > 0.4) {
      dropRecommendations.add({
        'feature': f,
        'reason': 'high_missing',
        'detail':
            '${(nMissing / rows.length * 100).toStringAsFixed(1)}% missing',
      });
    }
  }

  return {
    'missing': missing,
    'numericVals': numericVals,
    'outliers': outliers,
    'categorical': categorical,
    'dropRecommendations': dropRecommendations,
  };
}

int _countOutliersIQRIsolate(List<double> vals) {
  if (vals.length < 4) return 0;
  final sorted = [...vals]..sort();
  final q1 = sorted[(sorted.length * 0.25).floor()];
  final q3 = sorted[(sorted.length * 0.75).floor()];
  final iqr = q3 - q1;
  final lower = q1 - 1.5 * iqr;
  final upper = q3 + 1.5 * iqr;
  return vals.where((v) => v < lower || v > upper).length;
}

// ═══════════════════════════════════════════════════════════════
// COLOR PALETTE
// ═══════════════════════════════════════════════════════════════
class _XC {
  static const primaryBlue = Color(0xFF0369A1);
  static const lightBlue = Color(0xFFBAE6FD);
  static const backgroundBlue = Color(0xFFF0F9FF);
  static const paleBlue = Color(0xFFE0F2FE);
  static const textPrimary = Color(0xFF0C4A6E);
  static const textSecondary = Color(0xFF0E7490);
  static const successGreen = Color(0xFF14B8A6);
  static const successLight = Color(0xFFF0FDFA);
  static const dangerRed = Color(0xFFDC2626);
  static const dangerLight = Color(0xFFFEF2F2);
  static const dangerBorder = Color(0xFFFCA5A5);
  static const warningBg = Color(0xFFFEF3C7);
  static const warningAccent = Color(0xFFF59E0B);
  static const white = Colors.white;
}

// ═══════════════════════════════════════════════════════════════
// IMMUTABLE DATA MODEL
// ═══════════════════════════════════════════════════════════════
// ═══════════════════════════════════════════════════════════════
// FIX #NEW — PREPROCESSING PROGRESS DIALOG
// Shows live step-by-step logs with friendly icons and animations.
// ═══════════════════════════════════════════════════════════════

/// A single step entry shown in the progress dialog.
class ProgressStep {
  final String label;
  final StepStatus status;
  final String? detail;

  const ProgressStep({required this.label, required this.status, this.detail});

  ProgressStep copyWith({StepStatus? status, String? detail}) => ProgressStep(
    label: label,
    status: status ?? this.status,
    detail: detail ?? this.detail,
  );
}

enum StepStatus { pending, running, done, skipped, error }

/// Controller passed from page → dialog so the page can push updates.
class PreprocessingProgressController extends ChangeNotifier {
  final List<ProgressStep> _steps = [];
  String _currentLog = '';
  bool _isDone = false;
  bool _hasError = false;
  String _errorMessage = '';

  List<ProgressStep> get steps => List.unmodifiable(_steps);
  String get currentLog => _currentLog;
  bool get isDone => _isDone;
  bool get hasError => _hasError;
  String get errorMessage => _errorMessage;

  void addStep(String label) {
    _steps.add(ProgressStep(label: label, status: StepStatus.pending));
    notifyListeners();
  }

  void startStep(int index) {
    if (index >= _steps.length) return;
    _steps[index] = _steps[index].copyWith(status: StepStatus.running);
    notifyListeners();
  }

  void completeStep(int index, {String? detail}) {
    if (index >= _steps.length) return;
    _steps[index] = _steps[index].copyWith(
      status: StepStatus.done,
      detail: detail,
    );
    notifyListeners();
  }

  void skipStep(int index, {String? detail}) {
    if (index >= _steps.length) return;
    _steps[index] = _steps[index].copyWith(
      status: StepStatus.skipped,
      detail: detail,
    );
    notifyListeners();
  }

  void failStep(int index, String error) {
    if (index >= _steps.length) return;
    _steps[index] = _steps[index].copyWith(
      status: StepStatus.error,
      detail: error,
    );
    notifyListeners();
  }

  void setLog(String log) {
    _currentLog = log;
    notifyListeners();
  }

  void markDone() {
    _isDone = true;
    notifyListeners();
  }

  void markError(String message) {
    _hasError = true;
    _errorMessage = message;
    _isDone = true;
    notifyListeners();
  }

  void reset() {
    _steps.clear();
    _currentLog = '';
    _isDone = false;
    _hasError = false;
    _errorMessage = '';
    notifyListeners();
  }
}

/// The actual dialog widget — shown via showDialog.
class _PreprocessingProgressDialog extends StatefulWidget {
  final PreprocessingProgressController controller;
  final LanguageProvider lang;

  const _PreprocessingProgressDialog({
    required this.controller,
    required this.lang,
  });

  @override
  State<_PreprocessingProgressDialog> createState() =>
      _PreprocessingProgressDialogState();
}

class _PreprocessingProgressDialogState
    extends State<_PreprocessingProgressDialog>
    with TickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    widget.controller.addListener(_onUpdate);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    widget.controller.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    // No-op: we use ListenableBuilder in build() instead of setState here
    // to avoid rebuilding the entire dialog tree on every controller event.
  }

  @override
  Widget build(BuildContext context) {
    // AnimatedBuilder scopes rebuilds to just this widget tree,
    // instead of calling setState on the entire dialog.
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final lang = widget.lang;
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 48,
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500),
            decoration: BoxDecoration(
              color: _XC.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: _XC.primaryBlue.withOpacity(0.15),
                  blurRadius: 32,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Header ────────────────────────────────────────────
                Container(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [_XC.primaryBlue, Color(0xFF0284C7)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                  ),
                  child: Row(
                    children: [
                      if (!ctrl.isDone)
                        FadeTransition(
                          opacity: _pulseAnimation,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: _XC.white.withOpacity(0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.auto_fix_high_rounded,
                              color: _XC.white,
                              size: 22,
                            ),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: ctrl.hasError
                                ? _XC.dangerRed.withOpacity(0.3)
                                : _XC.successGreen.withOpacity(0.3),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            ctrl.hasError
                                ? Icons.error_outline_rounded
                                : Icons.check_circle_rounded,
                            color: _XC.white,
                            size: 22,
                          ),
                        ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ctrl.isDone
                                  ? (ctrl.hasError
                                        ? lang.t(
                                            'Preprocessing Failed',
                                            'Échec du prétraitement',
                                          )
                                        : lang.t(
                                            'Preprocessing Complete!',
                                            'Prétraitement terminé !',
                                          ))
                                  : lang.t(
                                      'Preprocessing in Progress…',
                                      'Prétraitement en cours…',
                                    ),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: _XC.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              lang.t(
                                'Transforming your dataset step by step',
                                'Transformation de votre jeu de données',
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: _XC.white.withOpacity(0.75),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Steps list ────────────────────────────────────────
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: Column(
                      children: [
                        ...ctrl.steps.asMap().entries.map((entry) {
                          return _StepRow(
                            step: entry.value,
                            index: entry.key,
                            pulseAnimation: _pulseAnimation,
                          );
                        }),

                        // ── Live log ticker ──────────────────────────
                        if (ctrl.currentLog.isNotEmpty && !ctrl.isDone) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _XC.backgroundBlue,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: _XC.lightBlue),
                            ),
                            child: Row(
                              children: [
                                const SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: _XC.primaryBlue,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    ctrl.currentLog,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: _XC.textSecondary,
                                      fontFamily: 'monospace',
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // ── Error message ────────────────────────────
                        if (ctrl.hasError) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _XC.dangerLight,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: _XC.dangerBorder),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  size: 16,
                                  color: _XC.dangerRed,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    ctrl.errorMessage,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: _XC.dangerRed,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),

                // ── Footer ────────────────────────────────────────────
                if (ctrl.isDone)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: ctrl.hasError
                              ? _XC.dangerRed
                              : _XC.successGreen,
                          foregroundColor: _XC.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          ctrl.hasError
                              ? lang.t('Close', 'Fermer')
                              : lang.t('Done ✓', 'Terminé ✓'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
                    child: LinearProgressIndicator(
                      backgroundColor: _XC.paleBlue,
                      color: _XC.primaryBlue,
                      borderRadius: BorderRadius.all(Radius.circular(4)),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A single step row in the dialog.
class _StepRow extends StatelessWidget {
  final ProgressStep step;
  final int index;
  final Animation<double> pulseAnimation;

  const _StepRow({
    required this.step,
    required this.index,
    required this.pulseAnimation,
  });

  @override
  Widget build(BuildContext context) {
    final (icon, iconColor, bgColor) = switch (step.status) {
      StepStatus.done => (
        Icons.check_circle_rounded,
        _XC.successGreen,
        _XC.successLight,
      ),
      StepStatus.running => (
        Icons.radio_button_checked,
        _XC.primaryBlue,
        _XC.backgroundBlue,
      ),
      StepStatus.skipped => (
        Icons.remove_circle_outline,
        _XC.textSecondary,
        _XC.paleBlue,
      ),
      StepStatus.error => (
        Icons.cancel_rounded,
        _XC.dangerRed,
        _XC.dangerLight,
      ),
      StepStatus.pending => (
        Icons.radio_button_unchecked,
        const Color(0xFFCBD5E1),
        const Color(0xFFF8FAFC),
      ),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: step.status == StepStatus.running
                ? _XC.primaryBlue.withOpacity(0.4)
                : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            step.status == StepStatus.running
                ? FadeTransition(
                    opacity: pulseAnimation,
                    child: Icon(icon, size: 20, color: iconColor),
                  )
                : Icon(icon, size: 20, color: iconColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: step.status == StepStatus.running
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: step.status == StepStatus.pending
                          ? _XC.textSecondary
                          : _XC.textPrimary,
                    ),
                  ),
                  if (step.detail != null && step.detail!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      step.detail!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: _XC.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (step.status == StepStatus.running)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: _XC.primaryBlue,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// PAGE
// ═══════════════════════════════════════════════════════════════
class DataPreprocessingPage extends StatefulWidget {
  final DatasetOriginal? initialDataset;
  final void Function(int index)? onNavigate;
  const DataPreprocessingPage({
    super.key,
    this.initialDataset,
    this.onNavigate,
  });

  @override
  State<DataPreprocessingPage> createState() => _DataPreprocessingPageState();
}

class _DataPreprocessingPageState extends State<DataPreprocessingPage> {
  DatasetOriginal? _dataset;
  late LanguageProvider _lang;

  // ── Preprocessing options ──────────────────────────────────
  String _missingMethod = 'Simple Imputation';
  // false = apply _missingMethod to all columns
  // true  = show individual dropdowns per column
  bool _usePerAttributeImputation = false;
  // Per-attribute override: column → method (falls back to _missingMethod if absent)
  final Map<String, String> _missingMethodPerAttribute = {};
  bool _outlierEnabled = true;
  String _outlierMethod = 'IQR';
  bool _normalizationEnabled = true;
  String _normMethod = 'Min-Max Scaling';
  bool _encodingEnabled = true;
  String _encodingMethod = 'One-Hot Encoding';
  bool _usePerAttributeEncoding = false;
  final Map<String, String> _encodingMethodPerAttribute = {};
  String _targetVariable = '';
  bool _isApplying = false;
  bool _isLoadingRows = false;

  // ── Feature selection ──────────────────────────────────────
  final Set<String> _selectedFeatures = {};

  // ── Normalization variable selection ───────────────────────
  // Subset of numeric columns that will be scaled.
  final Set<String> _scaledVariables = {};

  // ── Encoding variable selection ────────────────────────────
  // Subset of categorical columns that will be encoded.
  final Set<String> _encodedVariables = {};

  // ── Real data stats ────────────────────────────────────────
  Map<String, int> _missingCounts = {};
  Map<String, List<double>> _numericValues = {};
  Map<String, int> _outlierCounts = {};
  List<String> _categoricalFeatures = [];
  // ── Drop-feature recommendations ──────────────────────────
  // Each entry: {'feature': String, 'reason': String, 'detail': String}
  List<Map<String, dynamic>> _dropRecommendations = [];
  // Features the user has chosen to drop (starts populated from recommendations)
  final Set<String> _droppedFeatures = {};

  // ── Result state ──────────────────────────────────────────
  DatasetPreprocesed? _result;
  final _versionNameController = TextEditingController();

  // FIX #NEW — progress controller for the live dialog
  final _progressCtrl = PreprocessingProgressController();

  // ── Constants ─────────────────────────────────────────────
  // Methods suitable for numeric attributes
  static const _missingMethodsNumeric = [
    'Simple Imputation',
    'KNN Imputation',
    'Median',
    'Mean',
    'Drop Rows',
  ];
  // Methods suitable for categorical attributes
  static const _missingMethodsCategorical = [
    'Mode',
    'Most Frequent',
    'Constant Value',
    'KNN Imputation',
    'Drop Rows',
  ];
  // All methods combined (used for global default dropdown)
  static const _missingMethods = [
    'Simple Imputation',
    'KNN Imputation',
    'Median',
    'Mean',
    'Mode',
    'Most Frequent',
    'Constant Value',
    'Drop Rows',
  ];
  static const _outlierMethods = ['IQR', 'Z-Score', 'Isolation Forest'];
  static const _normMethods = [
    'Min-Max Scaling',
    'Standard Scaling (Z-score)',
    'Robust Scaling',
    'Max Abs Scaling',
    'L2 Normalization',
    'Quantile Transformation',
    'Power Transformation',
  ];
  static const _encodingMethods = [
    'One-Hot Encoding',
    'Label Encoding',
    'Frequency Encoding',
    'Ordinal Encoding',
    'Target Encoding',
    'Binary Encoding',
  ];

  // ── Subtitle maps ─────────────────────────────────────────
  // Cached subtitle maps — recomputed only when _lang changes via _rebuildSubtitles()
  late Map<String, String> _missingSubtitles;
  late Map<String, String> _outlierSubtitles;
  late Map<String, String> _normSubtitles;
  late Map<String, String> _encodingSubtitles;

  void _rebuildSubtitles() {
    _missingSubtitles = {
      'Simple Imputation': _lang.t(
        'Mean/mode replacement',
        'Remplacement par moyenne/mode',
      ),
      'KNN Imputation': _lang.t(
        'K-Nearest Neighbors',
        'K plus proches voisins',
      ),
      'Median': _lang.t('Median replacement', 'Remplacement par médiane'),
      'Mean': _lang.t('Mean replacement', 'Remplacement par moyenne'),
      'Mode': _lang.t('Most common value', 'Valeur la plus fréquente'),
      'Most Frequent': _lang.t(
        'Highest-frequency category',
        'Catégorie la plus fréquente',
      ),
      'Constant Value': _lang.t(
        'Fill with fixed constant',
        'Remplir par une constante',
      ),
      'Drop Rows': _lang.t(
        'Remove incomplete rows',
        'Supprimer les lignes incomplètes',
      ),
    };
    _outlierSubtitles = {
      'IQR': _lang.t('Interquartile range capping', 'Écrêtage par IQR'),
      'Z-Score': _lang.t(
        'Remove rows with |z| > 3',
        'Supprimer les lignes avec |z| > 3',
      ),
      'Isolation Forest': _lang.t(
        'Anomaly detection algorithm',
        'Algorithme de détection d\'anomalies',
      ),
    };
    _normSubtitles = {
      'Min-Max Scaling': _lang.t(
        'Scale to [0, 1] range',
        'Mise à l\'échelle [0, 1]',
      ),
      'Standard Scaling (Z-score)': _lang.t('Mean=0, SD=1', 'Moyenne=0, ET=1'),
      'Robust Scaling': _lang.t(
        'Uses median and IQR',
        'Utilise la médiane et l\'IQR',
      ),
      'Max Abs Scaling': _lang.t(
        'Scale to [-1, 1] range',
        'Mise à l\'échelle [-1, 1]',
      ),
      'L2 Normalization': _lang.t(
        'Unit norm per row',
        'Norme unitaire par ligne',
      ),
      'Quantile Transformation': _lang.t(
        'Maps to uniform/normal distribution',
        'Transformation par quantiles',
      ),
      'Power Transformation': _lang.t(
        'Yeo-Johnson for any-sign values',
        'Yeo-Johnson pour valeurs quelconques',
      ),
    };
    _encodingSubtitles = {
      'One-Hot Encoding': _lang.t(
        'Binary columns for each category',
        'Colonnes binaires par catégorie',
      ),
      'Label Encoding': _lang.t(
        'Integer mapping (0, 1, 2...)',
        'Correspondance entière (0, 1, 2...)',
      ),
      'Frequency Encoding': _lang.t(
        'Count/proportion of each category',
        'Fréquence par catégorie',
      ),
      'Ordinal Encoding': _lang.t(
        'Sorted integer mapping',
        'Correspondance entière triée',
      ),
      'Target Encoding': _lang.t(
        'Replace with target mean per category',
        'Remplacer par la moyenne cible',
      ),
      'Binary Encoding': _lang.t(
        'Label encode then convert to binary bits',
        'Encodage binaire par bits',
      ),
    };
  }

  // ── Computed getters ──────────────────────────────────────

  bool get _hasMissingValues => _missingCounts.values.any((c) => c > 0);

  int get _totalOutliers => _outlierCounts.values.fold(0, (a, b) => a + b);

  // FIX #1 — safer target getter
  String get _safeTarget {
    if (_dataset == null) return '';
    if (_targetVariable.isNotEmpty &&
        _dataset!.features.contains(_targetVariable)) {
      return _targetVariable;
    }
    return _dataset!.features.isNotEmpty ? _dataset!.features.first : '';
  }

  // ── Lifecycle ─────────────────────────────────────────────
  @override
  void dispose() {
    _versionNameController.dispose();
    _progressCtrl.dispose();
    super.dispose();
  }

  bool _subtitlesInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final newLang = Provider.of<LanguageProvider>(context);
    final langChanged = _subtitlesInitialized && newLang != _lang;
    _lang = newLang;
    if (!_subtitlesInitialized || langChanged) {
      _subtitlesInitialized = true;
      _rebuildSubtitles();
    }
    final provider = Provider.of<DatasetProviderUML>(context);
    final incoming =
        widget.initialDataset ??
        (provider.currentDataset is DatasetOriginal
            ? provider.currentDataset as DatasetOriginal
            : null);

    if (incoming != null && incoming.id != _dataset?.id) {
      _initDataset(incoming);
    }
  }

  void _initDataset(DatasetOriginal ds) {
    setState(() {
      _dataset = ds;
      _targetVariable = ds.targetVariable.isNotEmpty
          ? ds.targetVariable
          : (ds.features.isNotEmpty ? ds.features.first : '');
      _selectedFeatures
        ..clear()
        ..addAll(ds.features.where((f) => f != _targetVariable));
      _missingCounts = {};
      _numericValues = {};
      _outlierCounts = {};
      _categoricalFeatures = [];
      _dropRecommendations = [];
      _droppedFeatures.clear();
      _scaledVariables.clear();
      _encodedVariables.clear();
      _result = null;
    });
    _loadAndAnalyzeRows(ds);
  }

  // ── Load rows — CPU-heavy analysis moved to background isolate ──
  Future<void> _loadAndAnalyzeRows(DatasetOriginal ds) async {
    setState(() => _isLoadingRows = true);
    try {
      final snap = await DatasetService.getRows(ds.path, limit: ds.rowCount);
      if (!mounted) return;

      final rows = List<Map<String, dynamic>>.from(
        (snap['rows'] as List).map((r) => Map<String, dynamic>.from(r)),
      );

      // Offload all CPU-heavy work (missing counts, outlier detection)
      // to a background isolate so the UI thread stays free and jank-free.
      final result = await compute(_analyzeDatasetIsolate, {
        'features': ds.features,
        'columnTypes': ds.columnTypes,
        'rows': rows,
      });

      if (!mounted) return;

      final missing = Map<String, int>.from(result['missing'] as Map);
      final numericVals = (result['numericVals'] as Map).map(
        (k, v) => MapEntry(k as String, List<double>.from(v as List)),
      );
      final outliers = Map<String, int>.from(result['outliers'] as Map);
      final categorical = List<String>.from(result['categorical'] as List);
      final rawDrop = result['dropRecommendations'] as List;
      final dropRecs = rawDrop
          .map((d) => Map<String, dynamic>.from(d as Map))
          .toList();

      setState(() {
        _missingCounts = missing;
        _numericValues = numericVals;
        _outlierCounts = outliers;
        _categoricalFeatures = categorical;
        _dropRecommendations = dropRecs;
        // _droppedFeatures intentionally left empty — user decides what to drop
        _droppedFeatures.clear();
        // Restore all features as selected (user removes manually)
        _selectedFeatures
          ..clear()
          ..addAll(_dataset!.features.where((f) => f != _targetVariable));
        // Pre-select all numeric columns for scaling
        _scaledVariables
          ..clear()
          ..addAll(numericVals.keys);
        // Pre-select all categorical columns for encoding
        _encodedVariables
          ..clear()
          ..addAll(categorical);
        _isLoadingRows = false;
      });
    } catch (e) {
      debugPrint('Error loading rows: \$e');
      if (!mounted) return;
      setState(() => _isLoadingRows = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to load dataset rows: \$e'),
          backgroundColor: _XC.dangerRed,
        ),
      );
    }
  }

  // ── Actions ───────────────────────────────────────────────
  void _resetAll() {
    setState(() {
      _missingMethod = 'Simple Imputation';
      _usePerAttributeImputation = false;
      _missingMethodPerAttribute.clear();
      _outlierEnabled = true;
      _outlierMethod = 'IQR';
      _normalizationEnabled = true;
      _normMethod = 'Min-Max Scaling';
      _encodingEnabled = true;
      _encodingMethod = 'One-Hot Encoding';
      _usePerAttributeEncoding = false;
      _encodingMethodPerAttribute.clear();
      _targetVariable = _dataset?.targetVariable.isNotEmpty == true
          ? _dataset!.targetVariable
          : (_dataset?.features.isNotEmpty == true
                ? _dataset!.features.first
                : '');
      _selectedFeatures
        ..clear()
        ..addAll(_dataset?.features.where((f) => f != _targetVariable) ?? []);
      _droppedFeatures.clear();
      _scaledVariables
        ..clear()
        ..addAll(_numericValues.keys);
      _encodedVariables
        ..clear()
        ..addAll(_categoricalFeatures);
      _result = null;
    });
    _versionNameController.clear();
  }

  // FIX #NEW — _applyPreprocessing now drives the progress dialog step by step
  Future<void> _applyPreprocessing() async {
    // Validate selected features
    if (_selectedFeatures.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _lang.t(
              'Please select at least one feature.',
              'Veuillez sélectionner au moins une variable.',
            ),
          ),
          backgroundColor: _XC.dangerRed,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
      return;
    }

    // Validate target variable
    if (_safeTarget.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _lang.t(
              'Please select a target variable.',
              'Veuillez sélectionner une variable cible.',
            ),
          ),
          backgroundColor: _XC.dangerRed,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
      return;
    }

    // ── Step 1: Ask version name ───────────────────────────────
    final defaultName = '${_dataset!.name}_preprocessed';
    _versionNameController.text = defaultName;

    final chosenName = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.drive_file_rename_outline,
                color: _XC.primaryBlue,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _lang.t('Name this version', 'Nommer cette version'),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _XC.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _lang.t(
                  'Give a name to the preprocessed version of "${_dataset!.name}".',
                  'Donnez un nom à la version prétraitée de "${_dataset!.name}".',
                ),
                style: const TextStyle(fontSize: 13, color: _XC.textSecondary),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _versionNameController,
                autofocus: true,
                style: const TextStyle(fontSize: 14, color: _XC.textPrimary),
                decoration: InputDecoration(
                  labelText: _lang.t('Version name', 'Nom de la version'),
                  hintText: defaultName,
                  filled: true,
                  fillColor: _XC.backgroundBlue,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: _XC.lightBlue),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(
                      color: _XC.primaryBlue,
                      width: 2,
                    ),
                  ),
                  prefixIcon: const Icon(
                    Icons.label_outline,
                    size: 18,
                    color: _XC.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              style: TextButton.styleFrom(foregroundColor: _XC.textSecondary),
              child: Text(_lang.t('Cancel', 'Annuler')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _XC.primaryBlue,
                foregroundColor: _XC.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () {
                final name = _versionNameController.text.trim();
                Navigator.pop(ctx, name.isEmpty ? defaultName : name);
              },
              child: Text(
                _lang.t('Apply Preprocessing', 'Appliquer le prétraitement'),
              ),
            ),
          ],
        );
      },
    );

    if (chosenName == null || !mounted) return;

    // ── Step 2: Build steps list ──────────────────────────────
    final steps = <PreprocessingStep>[];
    int o = 1;
    steps.add(
      PreprocessingStep(
        id: o.toString(),
        method: _missingMethod,
        parameters: {
          'method': _missingMethod,
          'per_attribute': {
            for (final col in _missingCounts.keys)
              col: _missingMethodPerAttribute[col] ?? _missingMethod,
          },
        },
        order: o++,
      ),
    );
    if (_outlierEnabled) {
      steps.add(
        PreprocessingStep(
          id: o.toString(),
          method: 'Outlier Detection',
          parameters: {'method': _outlierMethod},
          order: o++,
        ),
      );
    }
    if (_normalizationEnabled) {
      steps.add(
        PreprocessingStep(
          id: o.toString(),
          method: _normMethod,
          parameters: {
            'method': _normMethod,
            'columns': _scaledVariables.toList(),
          },
          order: o++,
        ),
      );
    }
    if (_encodingEnabled) {
      steps.add(
        PreprocessingStep(
          id: o.toString(),
          method: _encodingMethod,
          parameters: {
            'method': _encodingMethod,
            'columns': _encodedVariables.toList(),
            'per_attribute': {
              for (final col in _encodedVariables)
                col: _encodingMethodPerAttribute[col] ?? _encodingMethod,
            },
          },
          order: o++,
        ),
      );
    }
    // Drop Features step — preprocessing runs on all features first,
    // then these are excluded from the training dataset.
    if (_droppedFeatures.isNotEmpty) {
      steps.add(
        PreprocessingStep(
          id: o.toString(),
          method: 'Drop Features',
          parameters: {
            'columns': _droppedFeatures.toList(),
            'stage': 'post_preprocessing', // applied after all transforms
          },
          order: o++,
        ),
      );
    }

    // ── Step 3: Reset & populate the progress controller ──────
    _progressCtrl.reset();
    if (_droppedFeatures.isNotEmpty) {
      _progressCtrl.addStep(
        _lang.t(
          'Drop Features (${_droppedFeatures.length} removed)',
          'Suppression de variables (${_droppedFeatures.length} supprimées)',
        ),
      );
    }
    _progressCtrl.addStep(
      _lang.t(
        'Missing Values — $_missingMethod',
        'Valeurs manquantes — $_missingMethod',
      ),
    );
    _progressCtrl.addStep(
      _lang.t(
        'Zero-Variance Filter (pre-normalization)',
        'Filtre variance nulle (pré-normalisation)',
      ),
    );
    if (_outlierEnabled) {
      _progressCtrl.addStep(
        _lang.t(
          'Outlier Detection — $_outlierMethod',
          'Valeurs aberrantes — $_outlierMethod',
        ),
      );
    } else {
      _progressCtrl.addStep(
        _lang.t('Outlier Detection — Skipped', 'Valeurs aberrantes — Ignoré'),
      );
    }
    if (_normalizationEnabled) {
      _progressCtrl.addStep(
        _lang.t('Normalization — $_normMethod', 'Normalisation — $_normMethod'),
      );
    } else {
      _progressCtrl.addStep(
        _lang.t('Normalization — Skipped', 'Normalisation — Ignoré'),
      );
    }
    if (_encodingEnabled) {
      _progressCtrl.addStep(
        _lang.t(
          'Categorical Encoding — $_encodingMethod',
          'Encodage catégoriel — $_encodingMethod',
        ),
      );
    } else {
      _progressCtrl.addStep(
        _lang.t(
          'Categorical Encoding — Skipped',
          'Encodage catégoriel — Ignoré',
        ),
      );
    }
    _progressCtrl.addStep(
      _lang.t(
        'Zero-Variance Filter (post-encoding)',
        'Filtre variance nulle (post-encodage)',
      ),
    );
    _progressCtrl.addStep(
      _lang.t(
        'Saving preprocessed dataset',
        'Enregistrement du jeu de données',
      ),
    );

    setState(() => _isApplying = true);

    // ── Step 4: Show the dialog (non-blocking) ────────────────
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) =>
          _PreprocessingProgressDialog(controller: _progressCtrl, lang: _lang),
    );

    // ── Step 5: Simulate step-by-step progress then call API ──
    try {
      // Animate steps with small delays so user sees each stage
      for (
        int stepIdx = 0;
        stepIdx < _progressCtrl.steps.length - 1;
        stepIdx++
      ) {
        _progressCtrl.startStep(stepIdx);
        await Future.delayed(const Duration(milliseconds: 420));

        if (!mounted) return;

        // Mark skipped steps
        final stepLabel = _progressCtrl.steps[stepIdx].label;
        final isSkipped =
            stepLabel.contains('Skipped') || stepLabel.contains('Ignoré');

        if (isSkipped) {
          _progressCtrl.skipStep(
            stepIdx,
            detail: _lang.t('Disabled by user', 'Désactivé par l\'utilisateur'),
          );
        } else {
          String detail = '';
          // Drop features step (label-based, since index shifts when present)
          if (stepLabel.contains('Drop Features') ||
              stepLabel.contains('Suppression de variables')) {
            final names = _droppedFeatures.take(5).join(', ');
            final extra = _droppedFeatures.length > 5
                ? ' +${_droppedFeatures.length - 5} more'
                : '';
            detail = _lang.t(
              '${_droppedFeatures.length} removed: $names$extra',
              '${_droppedFeatures.length} supprimées : $names$extra',
            );
          } else if (stepIdx == (_droppedFeatures.isNotEmpty ? 1 : 0)) {
            final totalMissing = _missingCounts.values.fold(0, (a, b) => a + b);
            final perAttrCount = _missingMethodPerAttribute.values
                .where((m) => m != _missingMethod)
                .length;
            detail = totalMissing > 0
                ? _lang.t(
                    '$totalMissing missing values imputed'
                        '${perAttrCount > 0 ? ' ($perAttrCount custom methods)' : ''}',
                    '$totalMissing valeurs manquantes imputées'
                        '${perAttrCount > 0 ? ' ($perAttrCount méthodes personnalisées)' : ''}',
                  )
                : _lang.t('No missing values found', 'Aucune valeur manquante');
          } else if (stepLabel.contains(_outlierMethod) && _outlierEnabled) {
            detail = _totalOutliers > 0
                ? _lang.t(
                    '$_totalOutliers outliers handled',
                    '$_totalOutliers valeurs aberrantes traitées',
                  )
                : _lang.t('No outliers detected', 'Aucune valeur aberrante');
          } else if (stepLabel.contains(_normMethod) && _normalizationEnabled) {
            detail = _lang.t(
              '${_scaledVariables.length} numeric columns scaled',
              '${_scaledVariables.length} colonnes numériques normalisées',
            );
          } else if (stepLabel.contains('Zero-Variance') ||
              stepLabel.contains('variance nulle')) {
            // Detail will be updated after the API responds; show placeholder
            detail = _lang.t('Checking columns…', 'Vérification des colonnes…');
          } else if (stepLabel.contains(_encodingMethod) ||
              (stepLabel.contains('Encoding') && _encodingEnabled)) {
            final perEncCount = _encodingMethodPerAttribute.values
                .where((m) => m != _encodingMethod)
                .length;
            detail = _lang.t(
              '${_encodedVariables.length} categorical columns encoded'
                  '${perEncCount > 0 ? ' ($perEncCount custom methods)' : ''}',
              '${_encodedVariables.length} colonnes catégorielles encodées'
                  '${perEncCount > 0 ? ' ($perEncCount méthodes personnalisées)' : ''}',
            );
          }
          _progressCtrl.completeStep(stepIdx, detail: detail);
        }

        await Future.delayed(const Duration(milliseconds: 180));
        if (!mounted) return;
      }

      // ── Final step: Call the actual API ──────────────────────
      final lastIdx = _progressCtrl.steps.length - 1;
      _progressCtrl.startStep(lastIdx);
      _progressCtrl.setLog(
        _lang.t(
          'Communicating with backend…',
          'Communication avec le serveur…',
        ),
      );

      final provider = Provider.of<DatasetProviderUML>(context, listen: false);
      final preprocessed = await provider.preprocessDataset(
        dataset: _dataset!,
        steps: steps,
        targetVariable: _safeTarget,
        selectedFeatures: _selectedFeatures
            .toList(), // includes dropped features — preprocessing runs on all
        droppedFeatures: _droppedFeatures
            .toList(), // backend excludes these from training only
        newName: chosenName,
      );

      if (!mounted) return;

      // ── Compute which columns the Zero-Variance Filter removed ──
      // The backend drops zero-variance columns from the feature list.
      // We detect them by diffing original features vs result features
      // (excluding columns the user explicitly dropped via Drop Features).
      if (preprocessed != null) {
        final originalFeatures = _selectedFeatures.toSet();
        final resultFeatures = preprocessed.features.toSet();
        final explicitDropped = _droppedFeatures.toSet();
        // Columns missing from result that the user didn't explicitly drop
        final zvDropped =
            originalFeatures
                .difference(resultFeatures)
                .difference(explicitDropped)
                .toList()
              ..sort();

        // Update Zero-Variance step details in the progress dialog
        final zvDetail = zvDropped.isEmpty
            ? _lang.t(
                'No zero-variance columns found',
                'Aucune colonne à variance nulle',
              )
            : _lang.t(
                '${zvDropped.length} column${zvDropped.length == 1 ? '' : 's'} removed: ${zvDropped.take(4).join(', ')}${zvDropped.length > 4 ? ' +${zvDropped.length - 4} more' : ''}',
                '${zvDropped.length} colonne${zvDropped.length == 1 ? '' : 's'} supprimée${zvDropped.length == 1 ? '' : 's'} : ${zvDropped.take(4).join(', ')}${zvDropped.length > 4 ? ' +${zvDropped.length - 4} autres' : ''}',
              );
        for (int i = 0; i < _progressCtrl.steps.length; i++) {
          final lbl = _progressCtrl.steps[i].label;
          if (lbl.contains('Zero-Variance') || lbl.contains('variance nulle')) {
            _progressCtrl.completeStep(i, detail: zvDetail);
          }
        }
      }

      _progressCtrl.completeStep(
        lastIdx,
        detail: preprocessed != null
            ? _lang.t(
                'Saved as "$chosenName" (${preprocessed.rowCount} rows, ${preprocessed.features.length} features)',
                'Enregistré sous "$chosenName" (${preprocessed.rowCount} lignes, ${preprocessed.features.length} variables)',
              )
            : _lang.t('Saved successfully', 'Enregistrement réussi'),
      );
      _progressCtrl.setLog('');
      _progressCtrl.markDone();

      setState(() {
        _result = preprocessed;
        _isApplying = false;
      });

      if (preprocessed != null) {
        _showPreprocessingReport(preprocessed);
      }
    } catch (e) {
      if (!mounted) return;
      debugPrint('❌ Preprocessing error: $e');
      _progressCtrl.markError(e.toString());
      setState(() => _isApplying = false);
    }
  }

  void _showPreprocessingReport(DatasetPreprocesed preprocessed) {
    debugPrint('\n╔════════════════════════════════════════════════════╗');
    debugPrint('║       PREPROCESSING VERIFICATION REPORT           ║');
    debugPrint('╚════════════════════════════════════════════════════╝');
    debugPrint('\n📊 DATA SIZE:');
    debugPrint('   Original rows:  ${_dataset!.rowCount}');
    debugPrint('   Processed rows: ${preprocessed.rowCount}');
    if (_dataset!.rowCount > 0) {
      debugPrint(
        '   Change: ${((preprocessed.rowCount / _dataset!.rowCount) * 100).toStringAsFixed(1)}%',
      );
    }
    debugPrint('\n📋 COLUMNS:');
    debugPrint('   Original:  ${_dataset!.features}');
    debugPrint('   Processed: ${preprocessed.features}');
    debugPrint('\n🔢 DATA TYPES:');
    debugPrint('   Processed types: ${preprocessed.columnTypes}');
    debugPrint('\n📊 NORMALIZATION STATS:');
    final normStats = PreprocessingEngine.getNormalizationStats();
    if ((normStats['normalization_stats'] as Map).isEmpty) {
      debugPrint('   ⚠️ No normalization stats found');
    } else {
      for (final entry in (normStats['normalization_stats'] as Map).entries) {
        debugPrint('   Method: ${entry.key}');
        for (final stat in (entry.value as Map).entries) {
          debugPrint('     ${stat.key}: ${stat.value}');
        }
      }
    }
    debugPrint('\n╚════════════════════════════════════════════════════╝\n');
  }

  // ═══════════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    if (_dataset == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: _InfoAlert(
            icon: Icons.storage_rounded,
            iconColor: _XC.warningAccent,
            bgColor: _XC.warningBg,
            borderColor: _XC.warningAccent,
            title: _lang.t('No dataset loaded', 'Aucun jeu de données chargé'),
            message: _lang.t(
              'Please upload or select a dataset from the Dataset Management page.',
              'Veuillez importer ou sélectionner un jeu de données.',
            ),
          ),
        ),
      );
    }

    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 600;
    final pad = isDesktop ? 24.0 : 16.0;

    return SingleChildScrollView(
      padding: EdgeInsets.all(pad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _lang.t('Data Preprocessing', 'Prétraitement des données'),
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: _XC.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _lang.t(
              'Preprocessing: ${_dataset!.name}',
              'Prétraitement : ${_dataset!.name}',
            ),
            style: const TextStyle(fontSize: 16, color: _XC.textSecondary),
          ),
          const SizedBox(height: 24),

          if (_isLoadingRows)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _XC.backgroundBlue,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _XC.lightBlue),
              ),
              child: Row(
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    _lang.t(
                      'Analyzing dataset rows...',
                      'Analyse des données en cours...',
                    ),
                    style: const TextStyle(color: _XC.textSecondary),
                  ),
                ],
              ),
            )
          else ...[
            _DatasetInfoBanner(dataset: _dataset!, lang: _lang),
            const SizedBox(height: 24),

            if (_result != null) ...[
              _buildResultBanner(),
              const SizedBox(height: 24),
            ],

            if (isDesktop) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildMissingValuesCard()),
                  const SizedBox(width: 24),
                  Expanded(child: _buildOutlierCard()),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildNormalizationCard()),
                  const SizedBox(width: 24),
                  Expanded(child: _buildCategoricalCard()),
                ],
              ),
            ] else ...[
              _buildMissingValuesCard(),
              const SizedBox(height: 16),
              _buildOutlierCard(),
              const SizedBox(height: 16),
              _buildNormalizationCard(),
              const SizedBox(height: 16),
              _buildCategoricalCard(),
            ],
            const SizedBox(height: 24),

            _buildDropFeaturesCard(),
            const SizedBox(height: 24),
            _buildActionButtons(),
            const SizedBox(height: 32),
          ],
        ],
      ),
    );
  }

  Widget _buildResultBanner() {
    final r = _result!;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _XC.successLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _XC.successGreen),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: _XC.successGreen,
                size: 32,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _lang.t(
                        'Preprocessing complete!',
                        'Prétraitement terminé !',
                      ),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _XC.successGreen,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _lang.t(
                        'Saved as "${r.name}" — ${r.features.length} features, ${r.rowCount} rows.',
                        'Enregistré sous "${r.name}" — ${r.features.length} variables, ${r.rowCount} lignes.',
                      ),
                      style: const TextStyle(
                        fontSize: 13,
                        color: _XC.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // ── Pipeline action buttons ──────────────────────────
          if (widget.onNavigate != null) ...[
            const SizedBox(height: 16),
            const Divider(height: 1, color: _XC.successGreen),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      // Already auto-selected in provider; navigate to training.
                      widget.onNavigate!(4);
                    },
                    icon: const Icon(Icons.model_training, size: 16),
                    label: Text(
                      _lang.t(
                        'Use for Training',
                        "Utiliser pour l'entraînement",
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _XC.primaryBlue,
                      side: const BorderSide(color: _XC.primaryBlue),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      widget.onNavigate!(6);
                    },
                    icon: const Icon(Icons.psychology_outlined, size: 16),
                    label: Text(
                      _lang.t(
                        'Use for Explainability',
                        'Utiliser pour l\'explicabilité',
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _XC.successGreen,
                      side: const BorderSide(color: _XC.successGreen),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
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

  // ── Card builders ─────────────────────────────────────────

  Widget _buildMissingValuesCard() {
    final totalRows = _dataset?.rowCount ?? 0;
    final cols = _missingCounts.entries.where((e) => e.value > 0).toList();

    return _PreprocessingCard(
      title: _lang.t('Missing Values', 'Valeurs manquantes'),
      subtitle: _hasMissingValues
          ? _lang.t('Missing values detected', 'Valeurs manquantes détectées')
          : _lang.t('No missing values detected', 'Aucune valeur manquante'),
      subtitleColor: _hasMissingValues ? _XC.warningAccent : _XC.successGreen,
      subtitleIcon: _hasMissingValues
          ? Icons.warning_amber
          : Icons.check_circle,
      tooltip: _lang.t('Handle missing data.', 'Gérer les données manquantes.'),
      children: [
        // ── Mode toggle ────────────────────────────────────────
        Container(
          decoration: BoxDecoration(
            color: _XC.paleBlue,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _XC.lightBlue),
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() {
                    _usePerAttributeImputation = false;
                    _missingMethodPerAttribute.clear();
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: !_usePerAttributeImputation
                          ? _XC.primaryBlue
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.all_inclusive_rounded,
                          size: 14,
                          color: !_usePerAttributeImputation
                              ? _XC.white
                              : _XC.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _lang.t('Global Method', 'Méthode globale'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: !_usePerAttributeImputation
                                ? _XC.white
                                : _XC.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () =>
                      setState(() => _usePerAttributeImputation = true),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: _usePerAttributeImputation
                          ? _XC.primaryBlue
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.tune_rounded,
                          size: 14,
                          color: _usePerAttributeImputation
                              ? _XC.white
                              : _XC.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _lang.t('Per Attribute', 'Par attribut'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _usePerAttributeImputation
                                ? _XC.white
                                : _XC.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ══════════════════════════════════════════════════════
        // GLOBAL MODE — single dropdown, applies to all columns
        // ══════════════════════════════════════════════════════
        if (!_usePerAttributeImputation) ...[
          _MethodLabel(
            _lang.t('Method (all columns)', 'Méthode (toutes les colonnes)'),
          ),
          const SizedBox(height: 8),
          _StyledDropdown(
            value: _missingMethod,
            items: _missingMethods,
            subtitles: _missingSubtitles,
            onChanged: (v) => setState(() => _missingMethod = v),
          ),
          const SizedBox(height: 16),
          // Summary of affected columns
          if (_hasMissingValues)
            _InfoBox(
              bgColor: _XC.warningBg,
              borderColor: _XC.warningAccent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _lang.t(
                      'Columns affected — all using "$_missingMethod":',
                      'Colonnes concernées — toutes avec "$_missingMethod" :',
                    ),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _XC.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...cols.map((e) {
                    final pct = totalRows > 0
                        ? (e.value / totalRows * 100).toStringAsFixed(1)
                        : '–';
                    final ratio = totalRows > 0 ? e.value / totalRows : 0.0;
                    final barColor = ratio > 0.3
                        ? _XC.dangerRed
                        : _XC.warningAccent;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  e.key,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _XC.textPrimary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: _XC.warningAccent.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${e.value} missing',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: _XC.warningAccent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: barColor.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '$pct%',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: barColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: ratio.clamp(0.0, 1.0),
                              minHeight: 4,
                              backgroundColor: _XC.lightBlue,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                barColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            )
          else
            _InfoBox(
              bgColor: _XC.successLight,
              borderColor: _XC.successGreen,
              child: Center(
                child: Text(
                  _lang.t(
                    'All data complete — no imputation needed',
                    'Données complètes — aucune imputation nécessaire',
                  ),
                  style: const TextStyle(fontSize: 12, color: _XC.successGreen),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],

        // ══════════════════════════════════════════════════════
        // PER-ATTRIBUTE MODE — one dropdown per column
        // ══════════════════════════════════════════════════════
        if (_usePerAttributeImputation) ...[
          if (!_hasMissingValues)
            _InfoBox(
              bgColor: _XC.successLight,
              borderColor: _XC.successGreen,
              child: Center(
                child: Text(
                  _lang.t(
                    'All data complete — no imputation needed',
                    'Données complètes — aucune imputation nécessaire',
                  ),
                  style: const TextStyle(fontSize: 12, color: _XC.successGreen),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            _InfoBox(
              bgColor: _XC.warningBg,
              borderColor: _XC.warningAccent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _lang.t(
                      'Choose a method for each column:',
                      'Choisir une méthode par colonne :',
                    ),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _XC.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...cols.map((e) {
                    final isCategorical = _categoricalFeatures.contains(e.key);
                    final availableMethods = isCategorical
                        ? _missingMethodsCategorical
                        : _missingMethodsNumeric;

                    // Resolve selected method, correcting if type mismatch
                    String selectedMethod =
                        _missingMethodPerAttribute[e.key] ??
                        (availableMethods.contains(_missingMethod)
                            ? _missingMethod
                            : availableMethods.first);
                    if (!availableMethods.contains(selectedMethod)) {
                      selectedMethod = availableMethods.first;
                    }

                    final pct = totalRows > 0
                        ? (e.value / totalRows * 100).toStringAsFixed(1)
                        : '–';
                    final ratio = totalRows > 0 ? e.value / totalRows : 0.0;
                    final barColor = ratio > 0.3
                        ? _XC.dangerRed
                        : _XC.warningAccent;
                    final typeColor = isCategorical
                        ? _XC.successGreen
                        : _XC.primaryBlue;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Name + badges
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  e.key,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _XC.textPrimary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: _XC.warningAccent.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${e.value} missing',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: _XC.warningAccent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: barColor.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '$pct%',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: barColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          // Progress bar
                          ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: ratio.clamp(0.0, 1.0),
                              minHeight: 4,
                              backgroundColor: _XC.lightBlue,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                barColor,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          // Per-attribute dropdown — items use plain Text (no Column) to avoid overflow
                          DropdownButtonFormField<String>(
                            initialValue: selectedMethod,
                            isExpanded: true,
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: typeColor.withOpacity(0.5),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: typeColor.withOpacity(0.35),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: typeColor,
                                  width: 1.5,
                                ),
                              ),
                              filled: true,
                              fillColor: typeColor.withOpacity(0.04),
                              prefixIcon: Icon(
                                isCategorical
                                    ? Icons.category_outlined
                                    : Icons.bar_chart_rounded,
                                size: 16,
                                color: typeColor,
                              ),
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              color: _XC.textPrimary,
                            ),
                            // Single-line Text items — no Column, no overflow
                            items: availableMethods
                                .map(
                                  (m) => DropdownMenuItem(
                                    value: m,
                                    child: Text(
                                      m,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v == null) return;
                              setState(
                                () => _missingMethodPerAttribute[e.key] = v,
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildOutlierCard() => _PreprocessingCard(
    title: _lang.t('Outlier Detection', 'Détection des valeurs aberrantes'),
    subtitle: _lang.t(
      'Statistical outlier detection (IQR)',
      'Détection statistique des anomalies (IQR)',
    ),
    tooltip: _lang.t(
      'Detect statistical outliers using IQR method.',
      'Détecter les valeurs aberrantes par méthode IQR.',
    ),
    children: [
      _SwitchRow(
        label: _lang.t('Enable outlier detection', 'Activer la détection'),
        value: _outlierEnabled,
        onChanged: (v) => setState(() => _outlierEnabled = v),
      ),
      if (_outlierEnabled) ...[
        const SizedBox(height: 12),
        _MethodLabel(_lang.t('Outlier Method', 'Méthode de détection')),
        const SizedBox(height: 8),
        _StyledDropdown(
          value: _outlierMethod,
          items: _outlierMethods,
          subtitles: _outlierSubtitles,
          onChanged: (v) => setState(() => _outlierMethod = v),
        ),
        const SizedBox(height: 16),
        if (_totalOutliers > 0)
          _InfoBox(
            bgColor: _XC.dangerLight,
            borderColor: _XC.dangerBorder,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.warning_amber,
                      size: 20,
                      color: _XC.dangerRed,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$_totalOutliers ${_lang.t('outliers detected', 'valeurs aberrantes détectées')}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _XC.dangerRed,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ..._outlierCounts.entries
                    .where((e) => e.value > 0)
                    .map(
                      (e) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              e.key,
                              style: const TextStyle(
                                fontSize: 12,
                                color: _XC.dangerRed,
                              ),
                            ),
                            Text(
                              '${e.value}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _XC.dangerRed,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          )
        else
          _InfoBox(
            bgColor: _XC.successLight,
            borderColor: _XC.successGreen,
            child: Center(
              child: Text(
                _lang.t(
                  'No outliers detected',
                  'Aucune valeur aberrante détectée',
                ),
                style: const TextStyle(fontSize: 12, color: _XC.successGreen),
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    ],
  );

  Widget _buildNormalizationCard() {
    final numericCols = _numericValues.keys.toList()..sort();

    return _PreprocessingCard(
      title: _lang.t('Normalization', 'Normalisation'),
      subtitle: _lang.t(
        'Scale numerical features',
        'Mettre à l\'échelle les variables numériques',
      ),
      tooltip: _lang.t(
        'Scale features to improve model convergence.',
        'Mettre à l\'échelle pour améliorer la convergence.',
      ),
      children: [
        // ── Enable / Disable switch ──────────────────────────────
        _SwitchRow(
          label: _lang.t('Apply normalization', 'Appliquer la normalisation'),
          value: _normalizationEnabled,
          onChanged: (v) => setState(() => _normalizationEnabled = v),
        ),

        // ── Content — greyed out when disabled ───────────────────
        AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: _normalizationEnabled ? 1.0 : 0.38,
          child: IgnorePointer(
            ignoring: !_normalizationEnabled,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),

                // Info banner
                _InfoBox(
                  bgColor: _XC.backgroundBlue,
                  borderColor: _XC.lightBlue,
                  child: Text(
                    _lang.t(
                      '${_numericValues.length} numerical columns available — '
                          '${_scaledVariables.length} selected for scaling',
                      '${_numericValues.length} colonnes numériques disponibles — '
                          '${_scaledVariables.length} sélectionnées pour la normalisation',
                    ),
                    style: const TextStyle(
                      fontSize: 12,
                      color: _XC.textPrimary,
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // Method dropdown
                _MethodLabel(
                  _lang.t('Normalization Method', 'Méthode de normalisation'),
                ),
                const SizedBox(height: 8),
                _StyledDropdown(
                  value: _normMethod,
                  items: _normMethods,
                  subtitles: _normSubtitles,
                  onChanged: (v) => setState(() => _normMethod = v),
                ),

                const SizedBox(height: 16),

                // ── Variable selector ──────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _lang.t('Variables to scale', 'Variables à normaliser'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _XC.textPrimary,
                      ),
                    ),
                    // Select-all / Deselect-all toggle
                    GestureDetector(
                      onTap: () => setState(() {
                        if (_scaledVariables.length == numericCols.length) {
                          _scaledVariables.clear();
                        } else {
                          _scaledVariables
                            ..clear()
                            ..addAll(numericCols);
                        }
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _XC.paleBlue,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _XC.lightBlue),
                        ),
                        child: Text(
                          _scaledVariables.length == numericCols.length
                              ? _lang.t('Deselect all', 'Tout désélectionner')
                              : _lang.t('Select all', 'Tout sélectionner'),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _XC.primaryBlue,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                numericCols.isEmpty
                    ? _InfoBox(
                        bgColor: _XC.backgroundBlue,
                        borderColor: _XC.lightBlue,
                        child: Text(
                          _lang.t(
                            'No numeric columns detected yet',
                            'Aucune colonne numérique détectée',
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            color: _XC.textSecondary,
                          ),
                        ),
                      )
                    : Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: _XC.lightBlue),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: numericCols.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final col = entry.value;
                            final isSelected = _scaledVariables.contains(col);
                            final isLast = idx == numericCols.length - 1;
                            return InkWell(
                              borderRadius: BorderRadius.vertical(
                                top: idx == 0
                                    ? const Radius.circular(10)
                                    : Radius.zero,
                                bottom: isLast
                                    ? const Radius.circular(10)
                                    : Radius.zero,
                              ),
                              onTap: () => setState(() {
                                isSelected
                                    ? _scaledVariables.remove(col)
                                    : _scaledVariables.add(col);
                              }),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: isSelected ? _XC.paleBlue : _XC.white,
                                  border: isLast
                                      ? null
                                      : const Border(
                                          bottom: BorderSide(
                                            color: _XC.lightBlue,
                                          ),
                                        ),
                                  borderRadius: BorderRadius.vertical(
                                    top: idx == 0
                                        ? const Radius.circular(10)
                                        : Radius.zero,
                                    bottom: isLast
                                        ? const Radius.circular(10)
                                        : Radius.zero,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                child: Row(
                                  children: [
                                    AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 150,
                                      ),
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? _XC.primaryBlue
                                            : _XC.white,
                                        border: Border.all(
                                          color: isSelected
                                              ? _XC.primaryBlue
                                              : _XC.lightBlue,
                                          width: 1.5,
                                        ),
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: isSelected
                                          ? const Icon(
                                              Icons.check,
                                              size: 13,
                                              color: _XC.white,
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        col,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: isSelected
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                          color: isSelected
                                              ? _XC.textPrimary
                                              : _XC.textSecondary,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? _XC.primaryBlue.withOpacity(0.1)
                                            : _XC.backgroundBlue,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        _lang.t('numeric', 'numérique'),
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w500,
                                          color: isSelected
                                              ? _XC.primaryBlue
                                              : _XC.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),

                // Warning if no variable selected
                if (numericCols.isNotEmpty && _scaledVariables.isEmpty) ...[
                  const SizedBox(height: 10),
                  _InfoBox(
                    bgColor: _XC.warningBg,
                    borderColor: _XC.warningAccent,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 16,
                          color: _XC.warningAccent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _lang.t(
                              'No columns selected — normalization will be skipped.',
                              'Aucune colonne sélectionnée — la normalisation sera ignorée.',
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              color: _XC.warningAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCategoricalCard() => _PreprocessingCard(
    title: _lang.t('Categorical Encoding', 'Encodage catégoriel'),
    subtitle: _lang.t(
      'Convert categorical variables',
      'Convertir les variables catégorielles',
    ),
    tooltip: _lang.t(
      'Encode categorical columns for ML models.',
      'Encoder les colonnes catégorielles pour les modèles ML.',
    ),
    children: [
      // ── Enable / Disable switch ────────────────────────────────
      _SwitchRow(
        label: _lang.t('Apply encoding', 'Appliquer l\'encodage'),
        value: _encodingEnabled,
        onChanged: (v) => setState(() => _encodingEnabled = v),
      ),

      // ── Content — greyed out when disabled ─────────────────────
      AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: _encodingEnabled ? 1.0 : 0.38,
        child: IgnorePointer(
          ignoring: !_encodingEnabled,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 14),

              // ── Global / Per-Attribute toggle ──────────────────
              Container(
                decoration: BoxDecoration(
                  color: _XC.paleBlue,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _XC.lightBlue),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() {
                          _usePerAttributeEncoding = false;
                          _encodingMethodPerAttribute.clear();
                        }),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: !_usePerAttributeEncoding
                                ? _XC.primaryBlue
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.all_inclusive_rounded,
                                size: 14,
                                color: !_usePerAttributeEncoding
                                    ? _XC.white
                                    : _XC.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _lang.t('Global Method', 'Méthode globale'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: !_usePerAttributeEncoding
                                      ? _XC.white
                                      : _XC.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () =>
                            setState(() => _usePerAttributeEncoding = true),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _usePerAttributeEncoding
                                ? _XC.primaryBlue
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.tune_rounded,
                                size: 14,
                                color: _usePerAttributeEncoding
                                    ? _XC.white
                                    : _XC.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _lang.t('Per Attribute', 'Par attribut'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _usePerAttributeEncoding
                                      ? _XC.white
                                      : _XC.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // ══════════════════════════════════════════════════
              // GLOBAL MODE
              // ══════════════════════════════════════════════════
              if (!_usePerAttributeEncoding) ...[
                _MethodLabel(_lang.t('Encoding Method', 'Méthode d\'encodage')),
                const SizedBox(height: 8),
                _StyledDropdown(
                  value: _encodingMethod,
                  items: _encodingMethods,
                  subtitles: _encodingSubtitles,
                  onChanged: (v) => setState(() => _encodingMethod = v),
                ),
                const SizedBox(height: 16),

                // ── Variable selector ────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _lang.t('Variables to encode', 'Variables à encoder'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _XC.textPrimary,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() {
                        if (_encodedVariables.length ==
                            _categoricalFeatures.length) {
                          _encodedVariables.clear();
                        } else {
                          _encodedVariables
                            ..clear()
                            ..addAll(_categoricalFeatures);
                        }
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _XC.paleBlue,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _XC.lightBlue),
                        ),
                        child: Text(
                          _encodedVariables.length ==
                                  _categoricalFeatures.length
                              ? _lang.t('Deselect all', 'Tout désélectionner')
                              : _lang.t('Select all', 'Tout sélectionner'),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _XC.primaryBlue,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                _categoricalFeatures.isEmpty
                    ? _InfoBox(
                        bgColor: _XC.backgroundBlue,
                        borderColor: _XC.lightBlue,
                        child: Text(
                          _lang.t(
                            'No categorical variables detected yet',
                            'Aucune variable catégorielle détectée',
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            color: _XC.textSecondary,
                          ),
                        ),
                      )
                    : Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: _XC.lightBlue),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: _categoricalFeatures.asMap().entries.map((
                            entry,
                          ) {
                            final idx = entry.key;
                            final col = entry.value;
                            final isSelected = _encodedVariables.contains(col);
                            final isLast =
                                idx == _categoricalFeatures.length - 1;
                            return InkWell(
                              borderRadius: BorderRadius.vertical(
                                top: idx == 0
                                    ? const Radius.circular(10)
                                    : Radius.zero,
                                bottom: isLast
                                    ? const Radius.circular(10)
                                    : Radius.zero,
                              ),
                              onTap: () => setState(() {
                                isSelected
                                    ? _encodedVariables.remove(col)
                                    : _encodedVariables.add(col);
                              }),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? _XC.successLight
                                      : _XC.white,
                                  border: isLast
                                      ? null
                                      : const Border(
                                          bottom: BorderSide(
                                            color: _XC.lightBlue,
                                          ),
                                        ),
                                  borderRadius: BorderRadius.vertical(
                                    top: idx == 0
                                        ? const Radius.circular(10)
                                        : Radius.zero,
                                    bottom: isLast
                                        ? const Radius.circular(10)
                                        : Radius.zero,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                child: Row(
                                  children: [
                                    AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 150,
                                      ),
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? _XC.successGreen
                                            : _XC.white,
                                        border: Border.all(
                                          color: isSelected
                                              ? _XC.successGreen
                                              : _XC.lightBlue,
                                          width: isSelected ? 0 : 1.5,
                                        ),
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: isSelected
                                          ? const Icon(
                                              Icons.check_rounded,
                                              size: 14,
                                              color: _XC.white,
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        col,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: isSelected
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                          color: isSelected
                                              ? _XC.textPrimary
                                              : _XC.textSecondary,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? _XC.successGreen.withOpacity(0.12)
                                            : _XC.backgroundBlue,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        _lang.t('categorical', 'catégorielle'),
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w500,
                                          color: isSelected
                                              ? _XC.successGreen
                                              : _XC.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),

                // Warning if no variable selected
                if (_categoricalFeatures.isNotEmpty &&
                    _encodedVariables.isEmpty) ...[
                  const SizedBox(height: 10),
                  _InfoBox(
                    bgColor: _XC.warningBg,
                    borderColor: _XC.warningAccent,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 16,
                          color: _XC.warningAccent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _lang.t(
                              'No columns selected — encoding will be skipped.',
                              'Aucune colonne sélectionnée — l\'encodage sera ignoré.',
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              color: _XC.warningAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],

              // ══════════════════════════════════════════════════
              // PER-ATTRIBUTE MODE — one dropdown per categorical column
              // ══════════════════════════════════════════════════
              if (_usePerAttributeEncoding) ...[
                if (_categoricalFeatures.isEmpty)
                  _InfoBox(
                    bgColor: _XC.successLight,
                    borderColor: _XC.successGreen,
                    child: Center(
                      child: Text(
                        _lang.t(
                          'No categorical variables — encoding will be skipped',
                          'Aucune variable catégorielle — encodage ignoré',
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          color: _XC.successGreen,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                else
                  _InfoBox(
                    bgColor: _XC.backgroundBlue,
                    borderColor: _XC.lightBlue,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _lang.t(
                            'Choose an encoding method for each column:',
                            'Choisir une méthode d\'encodage par colonne :',
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _XC.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ..._categoricalFeatures.map((col) {
                          final isSelected = _encodedVariables.contains(col);
                          final selectedMethod =
                              _encodingMethodPerAttribute[col] ??
                              _encodingMethod;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 150),
                              opacity: isSelected ? 1.0 : 0.45,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Column name + checkbox + badge
                                  GestureDetector(
                                    onTap: () => setState(() {
                                      isSelected
                                          ? _encodedVariables.remove(col)
                                          : _encodedVariables.add(col);
                                    }),
                                    child: Row(
                                      children: [
                                        AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 150,
                                          ),
                                          width: 18,
                                          height: 18,
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? _XC.successGreen
                                                : _XC.white,
                                            border: Border.all(
                                              color: isSelected
                                                  ? _XC.successGreen
                                                  : _XC.lightBlue,
                                              width: isSelected ? 0 : 1.5,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: isSelected
                                              ? const Icon(
                                                  Icons.check_rounded,
                                                  size: 12,
                                                  color: _XC.white,
                                                )
                                              : null,
                                        ),
                                        const SizedBox(width: 8),
                                        const Icon(
                                          Icons.category_outlined,
                                          size: 13,
                                          color: _XC.successGreen,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            col,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: isSelected
                                                  ? FontWeight.w600
                                                  : FontWeight.w400,
                                              color: _XC.textPrimary,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _XC.successGreen.withOpacity(
                                              0.12,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Text(
                                            _lang.t(
                                              'categorical',
                                              'catégorielle',
                                            ),
                                            style: const TextStyle(
                                              fontSize: 10,
                                              color: _XC.successGreen,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  // Per-attribute encoding dropdown — disabled if not selected
                                  IgnorePointer(
                                    ignoring: !isSelected,
                                    child: DropdownButtonFormField<String>(
                                      initialValue: selectedMethod,
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                        isDense: true,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 8,
                                            ),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          borderSide: BorderSide(
                                            color: _XC.successGreen.withOpacity(
                                              0.5,
                                            ),
                                          ),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          borderSide: BorderSide(
                                            color: _XC.successGreen.withOpacity(
                                              0.35,
                                            ),
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          borderSide: const BorderSide(
                                            color: _XC.successGreen,
                                            width: 1.5,
                                          ),
                                        ),
                                        filled: true,
                                        fillColor: _XC.successGreen.withOpacity(
                                          0.04,
                                        ),
                                        prefixIcon: const Icon(
                                          Icons.category_outlined,
                                          size: 16,
                                          color: _XC.successGreen,
                                        ),
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: _XC.textPrimary,
                                      ),
                                      items: _encodingMethods
                                          .map(
                                            (m) => DropdownMenuItem(
                                              value: m,
                                              child: Text(
                                                m,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (v) {
                                        if (v == null) return;
                                        setState(
                                          () =>
                                              _encodingMethodPerAttribute[col] =
                                                  v,
                                        );
                                      },
                                    ),
                                  ), // IgnorePointer
                                ],
                              ),
                            ), // AnimatedOpacity
                          );
                        }),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    ],
  );

  // ── Drop Features Card ────────────────────────────────────

  String _dropReasonLabel(String reason) {
    switch (reason) {
      case 'zero_variance':
        return _lang.t('Zero Variance', 'Variance nulle');
      case 'near_zero_variance':
        return _lang.t('Near-Zero Variance', 'Quasi-variance nulle');
      case 'high_missing':
        return _lang.t('High Missing Rate', 'Taux de manquants élevé');
      default:
        return reason;
    }
  }

  Color _dropReasonColor(String reason) {
    switch (reason) {
      case 'zero_variance':
      case 'near_zero_variance':
        return _XC.dangerRed;
      case 'high_missing':
        return _XC.warningAccent;
      default:
        return _XC.textSecondary;
    }
  }

  IconData _dropReasonIcon(String reason) {
    switch (reason) {
      case 'zero_variance':
      case 'near_zero_variance':
        return Icons.compress_rounded;
      case 'high_missing':
        return Icons.data_array_rounded;
      default:
        return Icons.warning_amber_rounded;
    }
  }

  Widget _buildDropFeaturesCard() {
    final allFeats = _dataset!.features;
    final recs = _dropRecommendations;

    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ─────────────────────────────────────────
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _XC.dangerRed.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.remove_circle_outline_rounded,
                  size: 20,
                  color: _XC.dangerRed,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _lang.t('Drop Features', 'Suppression de variables'),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: _XC.textPrimary,
                      ),
                    ),
                    Text(
                      _lang.t(
                        'Click any feature to drop it from training',
                        'Cliquez sur une variable pour la supprimer de l\'entraînement',
                      ),
                      style: const TextStyle(
                        fontSize: 13,
                        color: _XC.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              // Badge: dropped count
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _droppedFeatures.isEmpty
                      ? _XC.successGreen
                      : _XC.dangerRed,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _droppedFeatures.isEmpty
                      ? _lang.t('None dropped', 'Aucune supprimée')
                      : '${_droppedFeatures.length} ${_lang.t('dropped', 'supprimées')}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: _XC.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── Analysis info banner (informational only) ───────
          if (recs.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: _XC.backgroundBlue,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _XC.primaryBlue.withOpacity(0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lightbulb_outline_rounded,
                    color: _XC.primaryBlue,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _lang.t(
                        '${recs.length} feature(s) flagged by analysis (⚠ badge). '
                            'This is informational only — you decide what to drop.',
                        '${recs.length} variable(s) signalée(s) par l\'analyse (badge ⚠). '
                            'C\'est informatif seulement — c\'est vous qui décidez.',
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        color: _XC.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // ── Feature list ────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: _XC.lightBlue),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: allFeats.asMap().entries.map((entry) {
                final idx = entry.key;
                final feat = entry.value;
                final isLast = idx == allFeats.length - 1;
                final isTarget = feat == _safeTarget;
                final isDropped = _droppedFeatures.contains(feat);
                final rec = recs.firstWhere(
                  (r) => r['feature'] == feat,
                  orElse: () => {},
                );
                final hasWarning = rec.isNotEmpty;
                final reason = hasWarning ? rec['reason'] as String : '';
                final detail = hasWarning ? rec['detail'] as String : '';
                final reasonColor = hasWarning
                    ? _dropReasonColor(reason)
                    : _XC.textSecondary;

                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: isTarget
                        ? _XC.paleBlue.withOpacity(0.5)
                        : isDropped
                        ? _XC.dangerLight
                        : _XC.white,
                    border: isLast
                        ? null
                        : const Border(
                            bottom: BorderSide(color: _XC.lightBlue),
                          ),
                    borderRadius: BorderRadius.vertical(
                      top: idx == 0 ? const Radius.circular(12) : Radius.zero,
                      bottom: isLast ? const Radius.circular(12) : Radius.zero,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.vertical(
                      top: idx == 0 ? const Radius.circular(12) : Radius.zero,
                      bottom: isLast ? const Radius.circular(12) : Radius.zero,
                    ),
                    onTap: isTarget
                        ? null
                        : () => setState(() {
                            if (isDropped) {
                              _droppedFeatures.remove(feat);
                              _selectedFeatures.add(feat);
                            } else {
                              _droppedFeatures.add(feat);
                              _selectedFeatures.remove(feat);
                            }
                          }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          // Drop / keep indicator
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: isTarget
                                  ? _XC.primaryBlue.withOpacity(0.15)
                                  : isDropped
                                  ? _XC.dangerRed
                                  : _XC.white,
                              border: Border.all(
                                color: isTarget
                                    ? _XC.primaryBlue
                                    : isDropped
                                    ? _XC.dangerRed
                                    : _XC.lightBlue,
                                width: isDropped ? 0 : 1.5,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: isTarget
                                ? const Icon(
                                    Icons.adjust_rounded,
                                    size: 13,
                                    color: _XC.primaryBlue,
                                  )
                                : isDropped
                                ? const Icon(
                                    Icons.close_rounded,
                                    size: 14,
                                    color: _XC.white,
                                  )
                                : null,
                          ),
                          const SizedBox(width: 12),

                          // Feature name + details
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        feat,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: isDropped
                                              ? _XC.dangerRed
                                              : isTarget
                                              ? _XC.primaryBlue
                                              : _XC.textPrimary,
                                          decoration: isDropped
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (isTarget) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _XC.primaryBlue.withOpacity(
                                            0.1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                        child: Text(
                                          _lang.t('target', 'cible'),
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: _XC.primaryBlue,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                    // Warning badge — informational only
                                    if (hasWarning && !isDropped) ...[
                                      const SizedBox(width: 6),
                                      Tooltip(
                                        message: detail,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: reasonColor.withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            border: Border.all(
                                              color: reasonColor.withOpacity(
                                                0.3,
                                              ),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                _dropReasonIcon(reason),
                                                size: 10,
                                                color: reasonColor,
                                              ),
                                              const SizedBox(width: 3),
                                              Text(
                                                _dropReasonLabel(reason),
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: reasonColor,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                if (hasWarning &&
                                    !isDropped &&
                                    detail.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    detail,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: reasonColor.withOpacity(0.8),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          // Action label
                          if (!isTarget)
                            Text(
                              isDropped
                                  ? _lang.t('Dropped ✕', 'Supprimée ✕')
                                  : _lang.t(
                                      'Tap to drop',
                                      'Cliquer pour supprimer',
                                    ),
                              style: TextStyle(
                                fontSize: 11,
                                color: isDropped
                                    ? _XC.dangerRed
                                    : _XC.textSecondary.withOpacity(0.6),
                                fontWeight: isDropped
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          // ── Summary footer ──────────────────────────────────
          if (_droppedFeatures.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _XC.dangerLight,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _XC.dangerBorder),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.delete_sweep_rounded,
                    size: 16,
                    color: _XC.dangerRed,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _lang.t(
                        'Will be excluded: ${_droppedFeatures.join(', ')}',
                        'Seront exclues : ${_droppedFeatures.join(', ')}',
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        color: _XC.dangerRed,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() {
                      for (final f in _droppedFeatures) {
                        _selectedFeatures.add(f);
                      }
                      _droppedFeatures.clear();
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _XC.dangerRed,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _lang.t('Clear all', 'Tout rétablir'),
                        style: const TextStyle(
                          fontSize: 11,
                          color: _XC.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionButtons() => Row(
    mainAxisAlignment: MainAxisAlignment.end,
    children: [
      OutlinedButton(
        onPressed: _isApplying ? null : _resetAll,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          side: const BorderSide(color: _XC.lightBlue),
          foregroundColor: _XC.primaryBlue,
          minimumSize: const Size(80, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Text(_lang.t('Reset', 'Réinitialiser')),
      ),
      const SizedBox(width: 12),
      Tooltip(
        message: _result != null
            ? _lang.t(
                'Click Reset to change settings and re-apply',
                'Cliquez sur Réinitialiser pour modifier et réappliquer',
              )
            : '',
        child: ElevatedButton(
          onPressed: _isApplying || _result != null
              ? null
              : _applyPreprocessing,
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            backgroundColor: _result != null
                ? _XC.successGreen
                : _XC.primaryBlue,
            foregroundColor: _XC.white,
            elevation: 0,
            minimumSize: const Size(80, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: _isApplying
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: _XC.white,
                    strokeWidth: 2,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _result != null
                          ? Icons.check_circle
                          : Icons.play_arrow_rounded,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _result != null
                          ? _lang.t('Applied ✓', 'Appliqué ✓')
                          : _lang.t('Apply Preprocessing', 'Appliquer'),
                    ),
                  ],
                ),
        ),
      ),
    ],
  );
}

// ═══════════════════════════════════════════════════════════════
// REUSABLE WIDGETS  (unchanged — kept identical)
// ═══════════════════════════════════════════════════════════════

class _SectionCard extends StatelessWidget {
  final Widget child;
  const _SectionCard({required this.child});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: _XC.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _XC.lightBlue),
    ),
    child: child,
  );
}

class _PreprocessingCard extends StatelessWidget {
  final String title, subtitle, tooltip;
  final Color? subtitleColor;
  final IconData? subtitleIcon;
  final List<Widget> children;

  const _PreprocessingCard({
    required this.title,
    required this.subtitle,
    required this.tooltip,
    this.subtitleColor,
    this.subtitleIcon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final sc = subtitleColor ?? _XC.textSecondary;
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(title: title, tooltip: tooltip),
          const SizedBox(height: 4),
          Row(
            children: [
              if (subtitleIcon != null) ...[
                Icon(subtitleIcon, size: 14, color: sc),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Text(
                  subtitle,
                  style: TextStyle(fontSize: 14, color: sc),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class _CardHeader extends StatelessWidget {
  final String title, tooltip;
  const _CardHeader({required this.title, required this.tooltip});
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: _XC.textPrimary,
          ),
        ),
      ),
      const SizedBox(width: 8),
      Tooltip(
        message: tooltip,
        child: const Icon(
          Icons.info_outline,
          size: 16,
          color: _XC.textSecondary,
        ),
      ),
    ],
  );
}

class _InfoBox extends StatelessWidget {
  final Color bgColor, borderColor;
  final Widget child;
  const _InfoBox({
    required this.bgColor,
    required this.borderColor,
    required this.child,
  });
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: bgColor,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: borderColor),
    ),
    child: child,
  );
}

class _SwitchRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Expanded(
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: _XC.textPrimary,
          ),
        ),
      ),
      Switch(
        value: value,
        onChanged: onChanged,
        activeThumbColor: _XC.primaryBlue,
        activeTrackColor: _XC.paleBlue,
        inactiveThumbColor: const Color(0xFF9CA3AF),
        inactiveTrackColor: const Color(0xFFE5E7EB),
      ),
    ],
  );
}

class _MethodLabel extends StatelessWidget {
  final String text;
  const _MethodLabel(this.text);
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w500,
      color: _XC.textPrimary,
    ),
  );
}

class _StyledDropdown extends StatelessWidget {
  final String value;
  final List<String> items;
  final Map<String, String> subtitles;
  final ValueChanged<String> onChanged;
  const _StyledDropdown({
    required this.value,
    required this.items,
    required this.subtitles,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: _XC.white,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: _XC.lightBlue),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        isExpanded: true,
        icon: const Icon(
          Icons.keyboard_arrow_down,
          color: _XC.textSecondary,
          size: 18,
        ),
        style: const TextStyle(
          fontSize: 14,
          color: _XC.textPrimary,
          fontWeight: FontWeight.w500,
        ),
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
        items: items
            .map(
              (item) => DropdownMenuItem(
                value: item,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: _XC.textPrimary,
                      ),
                    ),
                    if (subtitles[item] != null)
                      Text(
                        subtitles[item]!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: _XC.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    ),
  );
}

class _InfoAlert extends StatelessWidget {
  final IconData icon;
  final Color iconColor, bgColor, borderColor;
  final String title, message;
  const _InfoAlert({
    required this.icon,
    required this.iconColor,
    required this.bgColor,
    required this.borderColor,
    required this.title,
    required this.message,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: bgColor,
      border: Border.all(color: borderColor),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 24, color: iconColor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: iconColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                message,
                style: TextStyle(
                  fontSize: 14,
                  color: iconColor.withOpacity(0.85),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _DatasetInfoBanner extends StatelessWidget {
  final DatasetOriginal dataset;
  final LanguageProvider lang;
  const _DatasetInfoBanner({required this.dataset, required this.lang});
  @override
  Widget build(BuildContext context) {
    final cols = dataset.features.length;
    final rows = dataset.rowCount > 0 ? '${dataset.rowCount}' : '–';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _XC.paleBlue,
        border: Border.all(color: _XC.primaryBlue),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 20, color: _XC.primaryBlue),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    style: const TextStyle(
                      fontSize: 14,
                      color: _XC.textPrimary,
                    ),
                    children: [
                      const TextSpan(text: 'Dataset: '),
                      TextSpan(
                        text: dataset.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      TextSpan(text: ' ($rows rows, $cols columns)'),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  lang.t(
                    'Configure preprocessing steps below. Click "Apply Preprocessing" to save.',
                    'Configurez les étapes ci-dessous. Cliquez sur "Appliquer" pour sauvegarder.',
                  ),
                  style: const TextStyle(fontSize: 13, color: _XC.textPrimary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
