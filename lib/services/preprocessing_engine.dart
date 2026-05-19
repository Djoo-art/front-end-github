// lib/services/preprocessing_engine.dart

import 'dart:math';
import 'package:flutter/foundation.dart';

class PreprocessingEngine {
  // Normalization stats survive across calls on the main isolate.
  // Declared here (top of class) so every method can reference it safely.
  static final Map<String, Map<String, Map<String, double>>>
  _normalizationStats = {};

  /// Apply preprocessing synchronously (for use in providers)
  static List<Map<String, dynamic>> applyPreprocessing({
    required List<Map<String, dynamic>> rows,
    required List<String> features,
    required Map<String, String> columnTypes,
    required String missingMethod,
    required bool outlierEnabled,
    required String outlierMethod,
    required bool normalizationEnabled,
    required String normMethod,
    required bool encodingEnabled,
    required String encodingMethod,
    required String targetVariable,
    List<String>? columnsToNormalize,
    List<String>? columnsToEncode,
    Map<String, String>? perAttributeMissing,
    Map<String, String>? perAttributeEncoding,
  }) {
    final result = _runPreprocessing({
      'rows': rows,
      'features': features,
      'columnTypes': columnTypes,
      'missingMethod': missingMethod,
      'outlierEnabled': outlierEnabled,
      'outlierMethod': outlierMethod,
      'normalizationEnabled': normalizationEnabled,
      'normMethod': normMethod,
      'encodingEnabled': encodingEnabled,
      'encodingMethod': encodingMethod,
      'targetVariable': targetVariable,
      'columnsToNormalize': columnsToNormalize,
      'columnsToEncode': columnsToEncode,
      'perAttributeMissing': perAttributeMissing,
      'perAttributeEncoding': perAttributeEncoding,
    });
    // Sync call: update the main-isolate stats from the returned map
    final stats = result['normalizationStats'];
    if (stats is Map) {
      _normalizationStats
        ..clear()
        ..addAll(
          Map<String, Map<String, Map<String, double>>>.from(
            stats.map(
              (k, v) => MapEntry(
                k.toString(),
                Map<String, Map<String, double>>.from(
                  (v as Map).map(
                    (k2, v2) => MapEntry(
                      k2.toString(),
                      Map<String, double>.from(
                        (v2 as Map).map(
                          (k3, v3) =>
                              MapEntry(k3.toString(), (v3 as num).toDouble()),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
    }
    return List<Map<String, dynamic>>.from(result['rows'] as List);
  }

  /// Apply all preprocessing steps in a background isolate to avoid UI freeze
  static Future<List<Map<String, dynamic>>> applyPreprocessingAsync({
    required List<Map<String, dynamic>> rows,
    required List<String> features,
    required Map<String, String> columnTypes,
    required String missingMethod,
    required bool outlierEnabled,
    required String outlierMethod,
    required bool normalizationEnabled,
    required String normMethod,
    required bool encodingEnabled,
    required String encodingMethod,
    required String targetVariable,
    List<String>? columnsToNormalize,
    List<String>? columnsToEncode,
    Map<String, String>? perAttributeMissing,
    Map<String, String>? perAttributeEncoding,
  }) async {
    final params = {
      'rows': rows,
      'features': features,
      'columnTypes': columnTypes,
      'missingMethod': missingMethod,
      'outlierEnabled': outlierEnabled,
      'outlierMethod': outlierMethod,
      'normalizationEnabled': normalizationEnabled,
      'normMethod': normMethod,
      'encodingEnabled': encodingEnabled,
      'encodingMethod': encodingMethod,
      'targetVariable': targetVariable,
      'columnsToNormalize': columnsToNormalize,
      'columnsToEncode': columnsToEncode,
      'perAttributeMissing': perAttributeMissing,
      'perAttributeEncoding': perAttributeEncoding,
    };

    final result = await compute(_runPreprocessing, params);
    // The isolate returns both rows and normalization stats. Merge the stats
    // back into the main isolate's static field so getNormalizationStats() works.
    final stats = result['normalizationStats'];
    if (stats is Map) {
      _normalizationStats
        ..clear()
        ..addAll(
          Map<String, Map<String, Map<String, double>>>.from(
            stats.map(
              (k, v) => MapEntry(
                k.toString(),
                Map<String, Map<String, double>>.from(
                  (v as Map).map(
                    (k2, v2) => MapEntry(
                      k2.toString(),
                      Map<String, double>.from(
                        (v2 as Map).map(
                          (k3, v3) =>
                              MapEntry(k3.toString(), (v3 as num).toDouble()),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
    }
    return List<Map<String, dynamic>>.from(result['rows'] as List);
  }

  static Map<String, dynamic> _runPreprocessing(Map<String, dynamic> params) {
    final rows = List<Map<String, dynamic>>.from(params['rows']);
    final features = List<String>.from(params['features']);
    final columnTypes = Map<String, String>.from(params['columnTypes']);
    final missingMethod = params['missingMethod'] as String;
    final outlierEnabled = params['outlierEnabled'] as bool;
    final outlierMethod = params['outlierMethod'] as String;
    final normalizationEnabled = params['normalizationEnabled'] as bool;
    final normMethod = params['normMethod'] as String;
    final encodingEnabled = params['encodingEnabled'] as bool? ?? true;
    final encodingMethod = params['encodingMethod'] as String;
    final targetVariable = params['targetVariable'] as String;
    final columnsToNormalize = params['columnsToNormalize'] != null
        ? List<String>.from(params['columnsToNormalize'] as List)
        : null;
    final columnsToEncode = params['columnsToEncode'] != null
        ? List<String>.from(params['columnsToEncode'] as List)
        : null;
    final perAttributeMissing = params['perAttributeMissing'] != null
        ? Map<String, String>.from(params['perAttributeMissing'] as Map)
        : null;
    final perAttributeEncoding = params['perAttributeEncoding'] != null
        ? Map<String, String>.from(params['perAttributeEncoding'] as Map)
        : null;

    debugPrint('\n╔════════════════════════════════════════════════════╗');
    debugPrint('║          PREPROCESSING PIPELINE STARTED            ║');
    debugPrint('╚════════════════════════════════════════════════════╝');
    debugPrint('Input rows: ${rows.length}, Features: ${features.length}');

    // Mirrors Python's _all_features(): always include the target in the
    // feature list so every pipeline step processes it without exception.
    var processedFeatures = _allFeatures(features, targetVariable);

    // Infer/complete column types from actual data before any transform
    // (mirrors Python's _complete_column_types with 95 % coercion threshold).
    var resolvedColumnTypes = _completeColumnTypes(
      rows,
      processedFeatures,
      columnTypes,
    );

    var processedRows = rows;

    // Step 1: Handle missing values
    debugPrint('\n📍 STEP 1: Missing Values ($missingMethod)');
    if (perAttributeMissing != null && perAttributeMissing.isNotEmpty) {
      debugPrint('   Per-attribute overrides: $perAttributeMissing');
    }
    processedRows = _handleMissingValues(
      processedRows,
      processedFeatures,
      resolvedColumnTypes,
      missingMethod,
      perAttributeOverrides: perAttributeMissing,
    );

    // Refresh column types after imputation (numeric cols may now be clean).
    // Mirrors: column_types = _complete_column_types(processed, all_features, column_types)
    resolvedColumnTypes = _completeColumnTypes(
      processedRows,
      processedFeatures,
      resolvedColumnTypes,
    );

    // Step 2: Handle outliers
    if (outlierEnabled) {
      debugPrint('\n📍 STEP 2: Outlier Detection ($outlierMethod)');
      processedRows = _handleOutliers(
        processedRows,
        processedFeatures,
        resolvedColumnTypes,
        outlierMethod,
      );
    }

    // Step 3: Normalization
    if (normalizationEnabled) {
      debugPrint('\n📍 STEP 3: Normalization ($normMethod)');
      processedRows = _normalize(
        processedRows,
        processedFeatures,
        resolvedColumnTypes,
        normMethod,
        columnsToNormalize: columnsToNormalize,
      );
    }

    // Step 4: Remove zero-variance features (CRITICAL!)
    debugPrint('\n📍 STEP 4: Remove Zero-Variance Features');
    final zvResult = _removeZeroVarianceFeatures(
      processedRows,
      processedFeatures,
      resolvedColumnTypes,
    );
    processedRows = zvResult['rows'] as List<Map<String, dynamic>>;
    processedFeatures = zvResult['features'] as List<String>;

    // Step 5: Categorical encoding
    // Save original target values BEFORE encoding so they can be restored
    // if OHE removes the target column (Python does the same dance).
    final originalTargetValues = targetVariable.isNotEmpty
        ? processedRows.map((r) => r[targetVariable]).toList()
        : <dynamic>[];

    if (encodingEnabled) {
      debugPrint('\n📍 STEP 5: Categorical Encoding ($encodingMethod)');
      if (perAttributeEncoding != null && perAttributeEncoding.isNotEmpty) {
        debugPrint('   Per-attribute overrides: $perAttributeEncoding');
      }
      processedRows = _encodeCategorical(
        processedRows,
        processedFeatures,
        resolvedColumnTypes,
        encodingMethod,
        targetVariable,
        columnsToEncode: columnsToEncode,
        perAttributeOverrides: perAttributeEncoding,
      );

      // After One-Hot encoding the target column is gone (replaced by
      // <target>_<category> binary columns). Put the original target values
      // back so the column is always present in every row.
      if (targetVariable.isNotEmpty &&
          processedRows.isNotEmpty &&
          !processedRows.first.containsKey(targetVariable)) {
        for (var i = 0; i < processedRows.length; i++) {
          processedRows[i] = Map<String, dynamic>.from(processedRows[i])
            ..[targetVariable] = originalTargetValues[i];
        }
      }
      if (processedRows.isNotEmpty) {
        processedFeatures = processedRows.first.keys.toList();
      }
    } else {
      debugPrint('\n📍 STEP 5: Categorical Encoding — Skipped by user');
    }

    debugPrint('\n╔════════════════════════════════════════════════════╗');
    debugPrint('║       PREPROCESSING PIPELINE COMPLETED             ║');
    debugPrint('║  Output rows: ${processedRows.length}');
    debugPrint('║  Output features: ${processedFeatures.length}');
    debugPrint('╚════════════════════════════════════════════════════╝\n');

    // Return both rows and the normalization stats so the isolate result
    // carries everything back to the main isolate (static fields don't
    // survive isolate boundaries).
    return {'rows': processedRows, 'normalizationStats': _normalizationStats};
  }

  // ═══════════════════════════════════════════════════════════════
  // PIPELINE HELPERS — mirrors Python top-level helpers
  // ═══════════════════════════════════════════════════════════════

  /// Mirrors Python's _all_features(): always append the target variable to
  /// the feature list so every pipeline step processes every column without
  /// exception.
  static List<String> _allFeatures(
    List<String> features,
    String targetVariable,
  ) {
    final result = List<String>.from(features);
    if (targetVariable.isNotEmpty && !result.contains(targetVariable)) {
      result.add(targetVariable);
    }
    return result;
  }

  /// Mirrors Python's _complete_column_types():
  ///   1. Never overrides an explicit 'string' declaration (safeguard 1).
  ///   2. Uses a 95 % numeric-parse rate to classify undeclared columns
  ///      (safeguard 2 — was 80 % in old code, raised to 95 %).
  ///
  /// Numbers that arrive as strings (e.g. latitude="30.15") are correctly
  /// classified as 'double' so normalization runs on them.
  static Map<String, String> _completeColumnTypes(
    List<Map<String, dynamic>> rows,
    List<String> allFeatures,
    Map<String, String> columnTypes,
  ) {
    final types = Map<String, String>.from(columnTypes);
    for (final col in allFeatures) {
      // Safeguard 1 — respect an explicit 'string' declaration; never coerce.
      if (types[col] == 'string') continue;

      final colValues = rows
          .map((r) => r[col])
          .where((v) => v != null)
          .toList();
      if (colValues.isEmpty) continue;

      // Already natively numeric — classify immediately.
      if (colValues.every((v) => v is num)) {
        types[col] = 'double';
        continue;
      }

      // Safeguard 2 — require ≥ 95 % parse rate (mirrors Python).
      final nonNull = colValues.length;
      final parsed = colValues
          .where((v) => double.tryParse(v.toString()) != null)
          .length;
      types[col] = (nonNull > 0 && parsed / nonNull >= 0.95)
          ? 'double'
          : 'string';
    }
    return types;
  }

  /// Mirrors Python's _normalise_col(): strip whitespace and lowercase every
  /// value so that "Faible", "FAIBLE", "Faible ", " faible" are all treated
  /// as the same category throughout every encoder.
  ///
  /// Returns 'nan' for null/empty — matches Python's fillna("nan").astype(str).str.strip().str.lower()
  static String _normaliseVal(dynamic v) {
    if (v == null || v.toString().trim().isEmpty) return 'nan';
    return v.toString().trim().toLowerCase();
  }

  // ═══════════════════════════════════════════════════════════════
  // REMOVE ZERO-VARIANCE FEATURES (NEW)
  // ═══════════════════════════════════════════════════════════════

  static Map<String, dynamic> _removeZeroVarianceFeatures(
    List<Map<String, dynamic>> rows,
    List<String> features,
    Map<String, String> columnTypes,
  ) {
    final zeroVarianceFeatures = <String>[];

    // Check every column — target included
    for (final f in features) {
      if (!_isNumericCol(f, columnTypes, rows)) continue;
      // Get all values for this feature
      final values = <dynamic>[];
      for (final row in rows) {
        final val = row[f];
        if (val != null) {
          values.add(val);
        }
      }

      if (values.isEmpty) {
        zeroVarianceFeatures.add(f);
        debugPrint('   ⚠️ Remove "$f": Empty column');
        continue;
      }

      // Parse to doubles for std calculation (mirrors pandas to_numeric coerce)
      final numVals = <double>[];
      for (final v in values) {
        final parsed = v is num ? v.toDouble() : double.tryParse(v.toString());
        if (parsed != null) numVals.add(parsed);
      }

      // Non-numeric or fully unparseable column → skip (Python skips them too:
      //   "if not pd.api.types.is_numeric_dtype(df[f]): continue")
      if (numVals.isEmpty) continue;

      // Sample std with N-1 denominator — matches pandas Series.std()
      double sampleStd = 0.0;
      if (numVals.length > 1) {
        final mean = numVals.reduce((a, b) => a + b) / numVals.length;
        final sumSq = numVals
            .map((v) => pow(v - mean, 2))
            .reduce((a, b) => a + b);
        sampleStd = sqrt(sumSq / (numVals.length - 1));
      }
      // length == 1 → sampleStd stays 0.0 → column is dropped (correct)

      if (sampleStd <= 1e-10) {
        zeroVarianceFeatures.add(f);
        debugPrint(
          '   ⚠️ Remove "$f": std=$sampleStd ≤ 1e-10 (constant or near-constant)',
        );
      }
    }

    if (zeroVarianceFeatures.isEmpty) {
      debugPrint('   ✅ All features have variance');
      return {'rows': rows, 'features': features};
    }

    // Remove zero-variance features from rows
    final filteredRows = rows.map((row) {
      final newRow = Map<String, dynamic>.from(row);
      for (final f in zeroVarianceFeatures) {
        newRow.remove(f);
      }
      return newRow;
    }).toList();

    // Remove from feature list
    final filteredFeatures = features
        .where((f) => !zeroVarianceFeatures.contains(f))
        .toList();

    debugPrint(
      '   Removed ${zeroVarianceFeatures.length} zero-variance features: $zeroVarianceFeatures',
    );
    debugPrint('   Kept ${filteredFeatures.length} features with variance');

    return {'rows': filteredRows, 'features': filteredFeatures};
  }

  // ═══════════════════════════════════════════════════════════════
  // MISSING VALUES - FIXED
  // ═══════════════════════════════════════════════════════════════

  static List<Map<String, dynamic>> _handleMissingValues(
    List<Map<String, dynamic>> rows,
    List<String> features,
    Map<String, String> columnTypes,
    String method, {
    Map<String, String>? perAttributeOverrides,
  }) {
    debugPrint('   Method: $method');
    if (perAttributeOverrides != null && perAttributeOverrides.isNotEmpty) {
      // Log per-attribute methods in terminal
      debugPrint('   ┌─ Per-attribute imputation methods:');
      for (final entry in perAttributeOverrides.entries) {
        final effectiveMethod = entry.value;
        debugPrint('   │  ${entry.key}: $effectiveMethod');
      }
      debugPrint('   └─');
    }
    debugPrint('   Input rows: ${rows.length}');

    // Helper function to check if value is missing
    bool isMissing(dynamic value) {
      if (value == null) return true;
      final str = value.toString().trim();
      return str.isEmpty ||
          str.toLowerCase() == 'null' ||
          str.toLowerCase() == 'nan';
    }

    // For "Drop Rows" method, only drop rows with missing values
    if (method == 'Drop Rows') {
      final cleaned = rows.where((row) {
        for (final f in features) {
          if (isMissing(row[f])) return false;
        }
        return true;
      }).toList();

      debugPrint(
        '   Dropped ${rows.length - cleaned.length} rows with missing values',
      );
      debugPrint('   Kept ${cleaned.length} complete rows');
      return cleaned;
    }

    // For other methods: impute missing values
    debugPrint('   Calculating imputation statistics...');
    final stats = <String, dynamic>{};

    for (final f in features) {
      if (_isNumericCol(f, columnTypes, rows)) {
        // Numerical column
        final values = <double>[];
        for (final row in rows) {
          if (!isMissing(row[f])) {
            final parsed = double.tryParse(row[f].toString());
            if (parsed != null) {
              values.add(parsed);
            }
          }
        }

        if (values.isEmpty) {
          debugPrint('   ⚠️ Column "$f": No valid numerical values found');
          continue;
        }

        values.sort();
        final mean = values.reduce((a, b) => a + b) / values.length;
        final median = values[values.length ~/ 2];

        stats[f] = {
          'mean': mean,
          'median': median,
          'type': 'numerical',
          'method': method,
        };

        debugPrint(
          '   Column "$f": mean=${mean.toStringAsFixed(2)}, median=${median.toStringAsFixed(2)}',
        );
      } else {
        // Categorical column - find mode
        final valueCounts = <String, int>{};
        for (final row in rows) {
          if (!isMissing(row[f])) {
            final val = row[f].toString();
            valueCounts[val] = (valueCounts[val] ?? 0) + 1;
          }
        }

        if (valueCounts.isEmpty) {
          debugPrint('   ⚠️ Column "$f": No valid categorical values found');
          continue;
        }

        final mode = valueCounts.entries
            .reduce((a, b) => a.value > b.value ? a : b)
            .key;

        stats[f] = {'mode': mode, 'type': 'categorical', 'method': method};

        debugPrint('   Column "$f": mode="$mode"');
      }
    }

    // Apply KNN or Simple Imputation
    if (method == 'KNN Imputation') {
      return _knnImpute(rows, features, columnTypes, stats);
    }

    // Apply imputation (Simple, Mean, Median) — respecting per-attribute overrides
    int imputedCount = 0;
    final result = rows.map((row) {
      final newRow = Map<String, dynamic>.from(row);

      for (final f in features) {
        if (isMissing(row[f])) {
          final stat = stats[f];
          if (stat == null) {
            newRow[f] = null;
            continue;
          }

          imputedCount++;

          // Resolve the method for this specific column
          final colMethod = perAttributeOverrides?[f] ?? method;

          // Per-attribute Drop Rows: treat the cell as a missing signal but
          // we cannot drop the row mid-loop here — collect them after.
          // For now fall through to mode/mean so we don't lose the whole row.

          if (stat['type'] == 'numerical') {
            double fillValue;
            switch (colMethod) {
              case 'Median':
                fillValue = stat['median'] as double;
                break;
              case 'Mean':
              case 'Simple Imputation':
              default:
                fillValue = stat['mean'] as double;
            }
            newRow[f] = double.parse(fillValue.toStringAsFixed(2));
          } else {
            // Categorical: mode for all applicable methods
            // 'Mode', 'Most Frequent', 'Constant Value' all map to mode here.
            // 'Constant Value' uses the mode as the constant (no UI input yet).
            newRow[f] = stat['mode'];
          }
        }
      }

      return newRow;
    }).toList();

    debugPrint('   Imputed $imputedCount missing values');
    return result;
  }

  // ── KNN Imputation (optimized: index-based, handles mixed types, ASYNC) ──
  static List<Map<String, dynamic>> _knnImpute(
    List<Map<String, dynamic>> rows,
    List<String> features,
    Map<String, String> columnTypes,
    Map<String, dynamic> stats,
  ) {
    const int k = 5;
    const int maxCandidates = 100; // Reduced from 200 for performance
    const int maxRowsForKNN = 5000; // Skip KNN if dataset too large

    // Fallback to simple imputation for large datasets
    if (rows.length > maxRowsForKNN) {
      debugPrint(
        '   Dataset too large (${rows.length} rows) for KNN. Using simple imputation instead.',
      );
      return _simpleFallbackImpute(rows, features, columnTypes, stats);
    }

    bool isMissing(dynamic value) {
      if (value == null) return true;
      final str = value.toString().trim();
      return str.isEmpty || str.toLowerCase() == 'null';
    }

    final numFeatures = features
        .where((f) => _isNumericCol(f, columnTypes, rows))
        .toList();
    final catFeatures = features
        .where((f) => !_isNumericCol(f, columnTypes, rows))
        .toList();

    if (numFeatures.isEmpty && catFeatures.isEmpty) {
      return rows;
    }

    // Normalize numerical features for fair distance calculation
    final normMin = <String, double>{};
    final normMax = <String, double>{};
    for (final f in numFeatures) {
      final vals = rows
          .map((r) => double.tryParse(r[f]?.toString() ?? ''))
          .whereType<double>()
          .toList();
      if (vals.isNotEmpty) {
        normMin[f] = vals.reduce((a, b) => a < b ? a : b);
        normMax[f] = vals.reduce((a, b) => a > b ? a : b);
      }
    }

    // Mixed distance: Euclidean for numerical + Hamming for categorical
    double distance(Map<String, dynamic> a, Map<String, dynamic> b) {
      double sum = 0;
      int dims = 0;

      for (final f in numFeatures) {
        final av = double.tryParse(a[f]?.toString() ?? '');
        final bv = double.tryParse(b[f]?.toString() ?? '');
        if (av == null || bv == null) continue;

        final range = (normMax[f] ?? 1) - (normMin[f] ?? 0);
        final diff = range > 0 ? (av - bv) / range : 0.0;
        sum += diff * diff;
        dims++;
      }

      for (final f in catFeatures) {
        final av = a[f]?.toString() ?? '';
        final bv = b[f]?.toString() ?? '';
        if (av.isEmpty || bv.isEmpty) continue;
        sum += av == bv ? 0.0 : 1.0;
        dims++;
      }

      return dims > 0 ? sqrt(sum / dims) : double.infinity;
    }

    final rng = Random(42);
    final indices = List<int>.generate(rows.length, (i) => i);

    int imputedCount = 0;
    final result = List<Map<String, dynamic>>.generate(rows.length, (rowIdx) {
      final row = rows[rowIdx];
      final newRow = Map<String, dynamic>.from(row);

      for (final f in features) {
        if (!isMissing(row[f])) continue;

        // Find candidates with values for this feature
        var candidateIndices = indices
            .where((i) => i != rowIdx && !isMissing(rows[i][f]))
            .toList();

        if (candidateIndices.isEmpty) {
          // Fallback to global stat
          final stat = stats[f];
          if (stat != null && stat['type'] == 'numerical') {
            newRow[f] = (stat['mean'] as double).toStringAsFixed(2);
          } else if (stat != null) {
            newRow[f] = stat['mode'];
          }
          continue;
        }

        // Limit candidates for performance
        if (candidateIndices.length > maxCandidates) {
          candidateIndices.shuffle(rng);
          candidateIndices = candidateIndices.take(maxCandidates).toList();
        }

        // Find k nearest neighbors (only calculate distance once per candidate)
        final distances = <int, double>{};
        for (final i in candidateIndices) {
          distances[i] = distance(row, rows[i]);
        }

        final sortedCandidates = distances.entries.toList()
          ..sort((a, b) => a.value.compareTo(b.value));

        final kNeighbours = sortedCandidates
            .take(k)
            .map((e) => rows[e.key])
            .toList();

        if (kNeighbours.isEmpty) {
          final stat = stats[f];
          if (stat != null) {
            newRow[f] = stat['type'] == 'numerical'
                ? (stat['mean'] as double).toStringAsFixed(2)
                : stat['mode'];
          }
          continue;
        }

        imputedCount++;

        if (_isNumericCol(f, columnTypes, rows)) {
          final vals = kNeighbours
              .map((r) => double.tryParse(r[f].toString()))
              .whereType<double>()
              .toList();
          if (vals.isNotEmpty) {
            final avg = vals.reduce((a, b) => a + b) / vals.length;
            newRow[f] = avg.toStringAsFixed(2);
          }
        } else {
          // Majority vote for categorical
          final counts = <String, int>{};
          for (final n in kNeighbours) {
            final v = n[f].toString();
            counts[v] = (counts[v] ?? 0) + 1;
          }
          newRow[f] = counts.entries
              .reduce((a, b) => a.value > b.value ? a : b)
              .key;
        }
      }

      return newRow;
    }).toList();

    debugPrint(
      '   KNN imputed $imputedCount missing values (k=$k, maxCandidates=$maxCandidates)',
    );
    return result;
  }

  // Fallback simple imputation for large datasets
  static List<Map<String, dynamic>> _simpleFallbackImpute(
    List<Map<String, dynamic>> rows,
    List<String> features,
    Map<String, String> columnTypes,
    Map<String, dynamic> stats,
  ) {
    bool isMissing(dynamic value) {
      if (value == null) return true;
      final str = value.toString().trim();
      return str.isEmpty || str.toLowerCase() == 'null';
    }

    int imputedCount = 0;
    final result = rows.map((row) {
      final newRow = Map<String, dynamic>.from(row);

      for (final f in features) {
        if (isMissing(row[f])) {
          final stat = stats[f];
          if (stat == null) {
            newRow[f] = null;
            continue;
          }

          imputedCount++;

          if (stat['type'] == 'numerical') {
            newRow[f] = (stat['mean'] as double).toStringAsFixed(2);
          } else {
            newRow[f] = stat['mode'];
          }
        }
      }

      return newRow;
    }).toList();

    debugPrint('   Fallback: Simple imputed $imputedCount missing values');
    return result;
  }

  // ═══════════════════════════════════════════════════════════════
  // OUTLIERS - FIXED
  // ═══════════════════════════════════════════════════════════════

  static List<Map<String, dynamic>> _handleOutliers(
    List<Map<String, dynamic>> rows,
    List<String> features,
    Map<String, String> columnTypes,
    String method,
  ) {
    final bounds = <String, Map<String, double>>{};

    // Calculate IQR bounds for each numerical column
    for (final f in features) {
      if (!_isNumericCol(f, columnTypes, rows)) continue;

      final values = <double>[];
      for (final row in rows) {
        final val = row[f];
        if (val != null && val.toString().trim().isNotEmpty) {
          final parsed = double.tryParse(val.toString());
          if (parsed != null) {
            values.add(parsed);
          }
        }
      }

      if (values.length < 4) {
        debugPrint(
          '   Column "$f": Only ${values.length} values (need 4+ for outlier detection)',
        );
        continue;
      }

      values.sort();
      final q1 = values[(values.length * 0.25).floor()];
      final q3 = values[(values.length * 0.75).floor()];
      final iqr = q3 - q1;
      final lower = q1 - 1.5 * iqr;
      final upper = q3 + 1.5 * iqr;
      final mean = values.reduce((a, b) => a + b) / values.length;
      final std = sqrt(
        values.map((v) => pow(v - mean, 2)).reduce((a, b) => a + b) /
            values.length,
      );

      bounds[f] = {
        'lower': lower,
        'upper': upper,
        'mean': mean,
        'std': std,
        'q1': q1,
        'q3': q3,
        'iqr': iqr,
      };
      debugPrint(
        '   Column "$f": bounds [${lower.toStringAsFixed(2)}, ${upper.toStringAsFixed(2)}]',
      );
    }

    if (bounds.isEmpty) {
      debugPrint('   No columns suitable for outlier detection');
      return rows;
    }

    if (method == 'Z-Score') {
      // Modified Z-Score using median and MAD — matches Python implementation:
      //   modified_z = 0.6745 * (x - median) / MAD   (threshold: 3.5)
      // Falls back to std when MAD == 0, and to 1 when std == 0 too.
      int removedCount = 0;

      // Pre-compute per-column median and MAD
      final modifiedBounds = <String, Map<String, double>>{};
      for (final f in features) {
        if (!_isNumericCol(f, columnTypes, rows)) continue;
        final values = <double>[];
        for (final row in rows) {
          final v = double.tryParse(row[f]?.toString() ?? '');
          if (v != null) values.add(v);
        }
        if (values.length < 4) continue;
        values.sort();
        final median = values[values.length ~/ 2];
        final deviations = values.map((v) => (v - median).abs()).toList()
          ..sort();
        final mad = deviations[deviations.length ~/ 2];
        final mean = values.reduce((a, b) => a + b) / values.length;
        final std = sqrt(
          values.map((v) => pow(v - mean, 2)).reduce((a, b) => a + b) /
              values.length,
        );
        // Same fallback chain as Python: MAD → std → 1
        final scale = mad > 0 ? mad : (std > 0 ? std : 1.0);
        modifiedBounds[f] = {'median': median, 'scale': scale};
      }

      final result = rows.where((row) {
        for (final entry in modifiedBounds.entries) {
          final f = entry.key;
          final val = double.tryParse(row[f]?.toString() ?? '');
          if (val == null) continue;
          final mz =
              0.6745 *
              (val - entry.value['median']!).abs() /
              entry.value['scale']!;
          if (mz >= 3.5) {
            removedCount++;
            return false;
          }
        }
        return true;
      }).toList();

      if (result.isEmpty && rows.isNotEmpty) {
        debugPrint('   Z-Score: all rows would be removed — keeping original');
        return rows;
      }

      debugPrint('   Modified Z-Score: removed $removedCount outlier rows');
      return result;
    }

    if (method == 'Isolation Forest') {
      // Approximate Isolation Forest using a 2.5×IQR fence — matches the
      // Python fallback for datasets > 10 000 rows (which uses IQR there too).
      // For smaller datasets the real IF uses contamination = min(0.15, 1/n);
      // the fence approximation is close enough for the local preview.
      int removedCount = 0;
      final result = rows.where((row) {
        for (final entry in bounds.entries) {
          final f = entry.key;
          final s = entry.value;
          final val = double.tryParse(row[f]?.toString() ?? '');
          if (val != null) {
            final lowerIF = s['q1']! - 2.5 * s['iqr']!;
            final upperIF = s['q3']! + 2.5 * s['iqr']!;
            if (val < lowerIF || val > upperIF) {
              removedCount++;
              return false;
            }
          }
        }
        return true;
      }).toList();

      if (result.isEmpty && rows.isNotEmpty) {
        debugPrint(
          '   Isolation Forest: all rows would be removed — keeping original',
        );
        return rows;
      }

      debugPrint('   Isolation Forest: removed $removedCount outlier rows');
      return result;
    }

    // Default: IQR — remove rows outside [Q1 - 1.5·IQR, Q3 + 1.5·IQR]
    // Matches Python: df[mask] where mask = (col >= lower) & (col <= upper)
    int removedCount = 0;
    final result = rows.where((row) {
      for (final entry in bounds.entries) {
        final f = entry.key;
        final val = double.tryParse(row[f]?.toString() ?? '');
        if (val == null) continue;
        final lower = entry.value['lower']!;
        final upper = entry.value['upper']!;
        if (val < lower || val > upper) {
          removedCount++;
          return false;
        }
      }
      return true;
    }).toList();

    // Never return an empty dataset — fall back to original if all rows filtered
    if (result.isEmpty && rows.isNotEmpty) {
      debugPrint('   IQR: all rows would be removed — keeping original');
      return rows;
    }

    debugPrint('   IQR: removed $removedCount outlier rows');
    return result;
  }

  // ═══════════════════════════════════════════════════════════════
  // NORMALIZATION - FIXED FOR COMPATIBILITY
  // ═══════════════════════════════════════════════════════════════

  static List<Map<String, dynamic>> _normalize(
    List<Map<String, dynamic>> rows,
    List<String> features,
    Map<String, String> columnTypes,
    String method, {
    List<String>? columnsToNormalize,
  }) {
    debugPrint('   Method: $method');
    // If columnsToNormalize is provided, only normalize those columns.
    // Otherwise normalize all numeric columns (previous behavior).
    final normalizeSet = columnsToNormalize != null
        ? Set<String>.from(columnsToNormalize)
        : null;
    debugPrint(
      normalizeSet != null
          ? '   Columns to normalize: $columnsToNormalize'
          : '   Columns to normalize: all numeric',
    );

    final stats = <String, Map<String, double>>{};

    // Calculate statistics for every numerical column — target included
    for (final f in features) {
      if (!_isNumericCol(f, columnTypes, rows)) continue;
      // Skip columns not in the selection (if selection is provided)
      if (normalizeSet != null && !normalizeSet.contains(f)) continue;

      final values = <double>[];
      for (final row in rows) {
        final val = row[f];
        if (val != null && val.toString().trim().isNotEmpty) {
          final parsed = double.tryParse(val.toString());
          if (parsed != null) {
            values.add(parsed);
          }
        }
      }

      if (values.isEmpty) {
        debugPrint('   Column "$f": No values to normalize');
        continue;
      }

      if (values.length == 1) {
        debugPrint('   Column "$f": Only 1 value, skipping normalization');
        continue;
      }

      values.sort();
      final min = values.first;
      final max = values.last;
      final mean = values.reduce((a, b) => a + b) / values.length;

      // Standard deviation — population std (N denominator) to match
      // sklearn StandardScaler and RobustScaler which both use ddof=0.
      final variance =
          values.map((v) => pow(v - mean, 2)).reduce((a, b) => a + b) /
          values.length;
      final std = sqrt(variance);

      // Median and IQR
      final median = values[values.length ~/ 2];
      final q1 = values[(values.length * 0.25).floor()];
      final q3 = values[(values.length * 0.75).floor()];
      final iqr = q3 - q1;

      stats[f] = {
        'min': min,
        'max': max,
        'mean': mean,
        'std': std > 0 ? std : 1.0,
        'median': median,
        'iqr': iqr > 0 ? iqr : 1.0,
      };

      debugPrint(
        '   Column "$f": min=${min.toStringAsFixed(2)}, max=${max.toStringAsFixed(2)}, mean=${mean.toStringAsFixed(2)}',
      );
    }

    if (stats.isEmpty) {
      debugPrint('   No columns to normalize');
      return rows;
    }

    // Save normalization stats to a special row for backend
    _normalizationStats[method] = stats;
    debugPrint('   ✓ Saved normalization stats: ${stats.keys.join(", ")}');

    // Apply normalization
    int normalizedCount = 0;
    final result = rows.map((row) {
      final newRow = Map<String, dynamic>.from(row);

      for (final entry in stats.entries) {
        final f = entry.key;
        final val = row[f];

        if (val != null && val.toString().trim().isNotEmpty) {
          final parsed = double.tryParse(val.toString());

          if (parsed != null) {
            final s = entry.value;
            double normalized;

            switch (method) {
              case 'Min-Max Scaling':
                final range = s['max']! - s['min']!;
                normalized = range > 0 ? (parsed - s['min']!) / range : 0.5;
                break;

              case 'Standard Scaling (Z-score)':
                normalized = (parsed - s['mean']!) / s['std']!;
                break;

              case 'Robust Scaling':
                normalized = (parsed - s['median']!) / s['iqr']!;
                break;

              case 'Max Abs Scaling':
                final maxAbs = max(s['max']!.abs(), s['min']!.abs());
                normalized = maxAbs > 0 ? parsed / maxAbs : 0.0;
                break;

              case 'L2 Normalization':
                // Handled row-wise after this column loop (see below).
                normalized = parsed;
                break;

              case 'Quantile Transformation':
                // Map value to quantile rank in [0, 1].
                // Count values strictly less than parsed (like numpy searchsorted
                // 'left') to get a stable rank even for duplicate values.
                final allVals =
                    rows
                        .map((r) => double.tryParse(r[f]?.toString() ?? ''))
                        .whereType<double>()
                        .toList()
                      ..sort();
                final rank = allVals.where((v) => v < parsed).length;
                final n = allVals.length - 1;
                normalized = n > 0 ? rank / n : 0.5;
                break;

              case 'Power Transformation':
                // Yeo-Johnson transform: handle positive and negative values.
                // Re-standardize using the YJ *output* mean/std (not the input
                // stats), matching sklearn PowerTransformer(standardize=True).
                double yjVal;
                if (parsed >= 0) {
                  yjVal = parsed > 0 ? (pow(parsed + 1, 0.5) - 1) / 0.5 : 0.0;
                } else {
                  yjVal = -(pow(-parsed + 1, 0.5) - 1) / 0.5;
                }
                // Store raw YJ value; final standardization done in a second
                // pass below after all rows are transformed.
                normalized = yjVal;
                break;

              default:
                normalized = parsed;
            }

            newRow[f] = double.parse(normalized.toStringAsFixed(6));
            normalizedCount++;
          }
        }
      }

      return newRow;
    }).toList();

    debugPrint('   Normalized $normalizedCount values using $method');

    // ── Power Transformation: second pass to re-standardize ───────────────
    // The per-column loop stored raw Yeo-Johnson values. Now compute the
    // YJ output mean and population std (matching sklearn StandardScaler
    // which uses ddof=0), then standardize — this is what sklearn's
    // PowerTransformer(standardize=True) does internally.
    if (method == 'Power Transformation') {
      final numCols = stats.keys.toList();
      for (final f in numCols) {
        final yjVals = result
            .map((r) => double.tryParse(r[f]?.toString() ?? ''))
            .whereType<double>()
            .toList();
        if (yjVals.isEmpty) continue;
        final yjMean = yjVals.reduce((a, b) => a + b) / yjVals.length;
        // Population std (ddof=0) — matches sklearn StandardScaler
        final yjStd = yjVals.length > 1
            ? sqrt(
                yjVals.map((v) => pow(v - yjMean, 2)).reduce((a, b) => a + b) /
                    yjVals.length,
              )
            : 1.0;
        final scale = yjStd > 1e-10 ? yjStd : 1.0;
        for (final row in result) {
          final v = double.tryParse(row[f]?.toString() ?? '');
          if (v != null) {
            row[f] = double.parse(((v - yjMean) / scale).toStringAsFixed(6));
          }
        }
      }
    }

    // ── L2 Normalization: row-wise pass ───────────────────────────────────
    // sklearn Normalizer(norm='l2') divides each row vector by its L2 norm.
    // The per-column loop above stored the raw values; we now scale each row.
    if (method == 'L2 Normalization') {
      final numCols = stats.keys.toList(); // only the numeric cols we tracked
      final l2Result = result.map((row) {
        final newRow = Map<String, dynamic>.from(row);
        // Compute L2 norm over the numeric columns for this row
        double normSq = 0.0;
        for (final f in numCols) {
          final v = double.tryParse(newRow[f]?.toString() ?? '');
          if (v != null) normSq += v * v;
        }
        final l2Norm = sqrt(normSq);
        if (l2Norm > 0) {
          for (final f in numCols) {
            final v = double.tryParse(newRow[f]?.toString() ?? '');
            if (v != null) {
              newRow[f] = double.parse((v / l2Norm).toStringAsFixed(6));
            }
          }
        }
        return newRow;
      }).toList();
      return l2Result;
    }

    return result;
  }

  // ═══════════════════════════════════════════════════════════════
  // TYPE HELPERS — tolerant numeric detection
  // ═══════════════════════════════════════════════════════════════

  /// Returns true for any type string that represents a numeric column.
  /// Tolerates: 'int', 'double', 'float', 'numeric', 'number', 'integer',
  /// 'real', 'decimal', 'bigint', 'Int64', 'Float64', and any variant that
  /// starts with those roots (case-insensitive).
  static bool _isNumericType(String type) {
    final t = type.toLowerCase().trim();
    return t == 'int' ||
        t == 'double' ||
        t == 'float' ||
        t == 'numeric' ||
        t == 'number' ||
        t == 'integer' ||
        t == 'real' ||
        t == 'decimal' ||
        t == 'bigint' ||
        t.startsWith('int') ||
        t.startsWith('float') ||
        t.startsWith('double') ||
        t.startsWith('numeric') ||
        t.startsWith('decimal');
  }

  /// Returns true if the column should be treated as numeric.
  ///
  /// Priority:
  ///   1. Explicit 'string' declaration → always false (never coerce).
  ///   2. Any other declared type      → delegate to _isNumericType.
  ///   3. Undeclared                   → require ≥ 95 % of non-null values
  ///      to be parseable as double (mirrors Python's _complete_column_types
  ///      safeguard 2 — the old single-value heuristic was wrong for mixed
  ///      columns where the first non-null happened to be a number).
  static bool _isNumericCol(
    String col,
    Map<String, String> columnTypes,
    List<Map<String, dynamic>> rows,
  ) {
    final declared = columnTypes[col];
    if (declared != null && declared.isNotEmpty) {
      if (declared == 'string') return false;
      return _isNumericType(declared);
    }
    // Fallback: 95 % numeric-parse threshold (mirrors Python _complete_column_types)
    final colValues = rows.map((r) => r[col]).where((v) => v != null).toList();
    if (colValues.isEmpty) return false;
    if (colValues.every((v) => v is num)) return true;
    final nonNull = colValues.length;
    final parsed = colValues
        .where((v) => double.tryParse(v.toString()) != null)
        .length;
    return nonNull > 0 && parsed / nonNull >= 0.95;
  }

  /// Get normalization stats for sending to backend
  static Map<String, dynamic> getNormalizationStats() {
    return {
      'normalization_stats': _normalizationStats,
      'timestamp': DateTime.now().toIso8601String(),
    };
  }

  // ═══════════════════════════════════════════════════════════════
  // CATEGORICAL ENCODING - ADD THIS METHOD
  // ═══════════════════════════════════════════════════════════════

  static List<Map<String, dynamic>> _encodeCategorical(
    List<Map<String, dynamic>> rows,
    List<String> features,
    Map<String, String> columnTypes,
    String method,
    String targetVariable, {
    List<String>? columnsToEncode,
    Map<String, String>? perAttributeOverrides,
  }) {
    debugPrint('   Method: $method');

    // All columns in the rows (features may not include target after step 4)
    final allCols = rows.isNotEmpty ? rows.first.keys.toList() : <String>[];

    // Identify ALL categorical columns — target included, no exceptions.
    var catCols = allCols
        .where((f) => !_isNumericCol(f, columnTypes, rows))
        .toList();

    // If a specific subset of columns was selected for encoding, restrict to it.
    // Columns not in columnsToEncode are left as-is (pass-through).
    if (columnsToEncode != null && columnsToEncode.isNotEmpty) {
      catCols = catCols.where((f) => columnsToEncode.contains(f)).toList();
      debugPrint(
        '   Encoding restricted to ${catCols.length} selected column(s): $catCols',
      );
    }

    if (catCols.isEmpty) {
      debugPrint('   No categorical columns to encode');
      return rows;
    }

    debugPrint(
      '   Encoding ${catCols.length} columns (including target if categorical)',
    );

    // ── Global mode: all columns use the same method ───────────────────────
    if (perAttributeOverrides == null || perAttributeOverrides.isEmpty) {
      return _applyEncodingMethod(
        rows,
        catCols,
        method,
        targetVariable,
        label: 'global',
      );
    }

    // ── Per-attribute mode: group columns by their resolved method ─────────
    // Log the full plan to the terminal.
    debugPrint('   ┌─ Per-attribute encoding plan:');
    for (final col in catCols) {
      final colMethod = perAttributeOverrides[col] ?? method;
      debugPrint('   │  $col → $colMethod');
    }
    debugPrint('   └─');

    // Group columns by method to minimise passes (e.g. 5 OHE cols → 1 call).
    final methodGroups = <String, List<String>>{};
    for (final col in catCols) {
      final colMethod = perAttributeOverrides[col] ?? method;
      methodGroups.putIfAbsent(colMethod, () => []).add(col);
    }

    // We apply each group's encoder to the current rows in sequence.
    // OHE expands columns so it must be tracked across passes.
    var currentRows = rows;
    for (final entry in methodGroups.entries) {
      final groupMethod = entry.key;
      final groupCols = entry.value;
      debugPrint(
        '   Applying $groupMethod to ${groupCols.length} column(s): $groupCols',
      );

      // For methods that don't expand columns we can apply in-place.
      // For OHE we need to handle the column expansion carefully.
      currentRows = _applyEncodingMethod(
        currentRows,
        groupCols,
        groupMethod,
        targetVariable,
        label: groupMethod,
      );
    }

    return currentRows;
  }

  /// Applies a single encoding [method] to [catCols] within [rows].
  /// [label] is used only for debug output.
  static List<Map<String, dynamic>> _applyEncodingMethod(
    List<Map<String, dynamic>> rows,
    List<String> catCols,
    String method,
    String targetVariable, {
    String label = '',
  }) {
    switch (method) {
      case 'One-Hot Encoding':
        return _oneHotEncode(rows, catCols);
      case 'Label Encoding':
        return _labelEncode(rows, catCols);
      case 'Frequency Encoding':
        return _frequencyEncode(rows, catCols);
      case 'Ordinal Encoding':
        return _ordinalEncode(rows, catCols);
      case 'Target Encoding':
        return _targetEncode(rows, catCols, targetVariable);
      case 'Binary Encoding':
        return _binaryEncode(rows, catCols);
      case 'Feature Hashing':
        return _featureHashEncode(rows, catCols);
      case 'CatBoost Encoding':
        return _catBoostEncode(rows, catCols, targetVariable);
      default:
        debugPrint('   ⚠️ Unknown encoding method "$method" — fallback to OHE');
        return _oneHotEncode(rows, catCols);
    }
  }

  // ── One-Hot Encoding ────────────────────────────────────────────
  static List<Map<String, dynamic>> _oneHotEncode(
    List<Map<String, dynamic>> rows,
    List<String> catCols,
  ) {
    // Python: normalise (strip+lower) then pd.get_dummies(drop_first=False)
    // Column naming: "${col}_${category}" — matches pandas default.
    // NaN/null → 'nan' (via _normaliseVal, same as Python fillna("nan").str.lower())

    final categoryMaps = <String, Set<String>>{};
    for (final col in catCols) {
      final values = <String>{};
      for (final row in rows) {
        values.add(_normaliseVal(row[col]));
      }
      categoryMaps[col] = values;
    }

    debugPrint('   One-Hot: Found ${categoryMaps.length} categorical columns');

    final result = rows.map((row) {
      final newRow = <String, dynamic>{};

      // Keep non-categorical columns
      for (final entry in row.entries) {
        if (!catCols.contains(entry.key)) {
          newRow[entry.key] = entry.value;
        }
      }

      // Add one-hot encoded columns (int 0/1, matching pandas astype(int))
      for (final col in catCols) {
        final value = _normaliseVal(row[col]);
        for (final category in categoryMaps[col]!) {
          newRow['${col}_$category'] = (value == category) ? 1 : 0;
        }
      }

      return newRow;
    }).toList();

    debugPrint('   One-Hot encoding complete');
    return result;
  }

  // ── Label Encoding ──────────────────────────────────────────────
  static List<Map<String, dynamic>> _labelEncode(
    List<Map<String, dynamic>> rows,
    List<String> catCols,
  ) {
    // Python: _normalise_col (strip+lower) then LabelEncoder (alphabetical sort → int)
    final labelMaps = <String, Map<String, int>>{};
    for (final col in catCols) {
      final uniqueVals = <String>{};
      for (final row in rows) {
        uniqueVals.add(_normaliseVal(row[col]));
      }
      final sorted = uniqueVals.toList()..sort();
      final labels = <String, int>{};
      for (var i = 0; i < sorted.length; i++) {
        labels[sorted[i]] = i;
      }
      labelMaps[col] = labels;
    }

    debugPrint('   Label Encoding: ${labelMaps.length} columns');

    return rows.map((row) {
      final newRow = Map<String, dynamic>.from(row);
      for (final col in catCols) {
        final value = _normaliseVal(row[col]);
        newRow[col] = labelMaps[col]![value] ?? 0;
      }
      return newRow;
    }).toList();
  }

  // ── Frequency Encoding ──────────────────────────────────────────
  static List<Map<String, dynamic>> _frequencyEncode(
    List<Map<String, dynamic>> rows,
    List<String> catCols,
  ) {
    // Python: _normalise_col then value_counts(normalize=True)
    // All dirty variants collapse to one frequency count.
    final frequencyMaps = <String, Map<String, double>>{};
    for (final col in catCols) {
      final counts = <String, int>{};
      for (final row in rows) {
        final val = _normaliseVal(row[col]);
        counts[val] = (counts[val] ?? 0) + 1;
      }
      final frequencies = <String, double>{};
      for (final entry in counts.entries) {
        frequencies[entry.key] = entry.value / rows.length;
      }
      frequencyMaps[col] = frequencies;
    }

    debugPrint('   Frequency Encoding: ${frequencyMaps.length} columns');

    return rows.map((row) {
      final newRow = Map<String, dynamic>.from(row);
      for (final col in catCols) {
        final value = _normaliseVal(row[col]);
        newRow[col] = frequencyMaps[col]![value] ?? 0.0;
      }
      return newRow;
    }).toList();
  }

  // ── Ordinal Encoding ─────────────────────────────────────────
  /// Known semantic orderings (lowercase keys match _normaliseVal output).
  /// Mirrors Python's KNOWN_ORDERINGS dict in encode_categorical.
  static const Map<String, List<String>> _knownOrderings = {
    'chl_class': ['faible', 'moyenne', 'forte'],
    'quality': ['low', 'medium', 'high'],
    'qualite': ['faible', 'moyenne', 'bonne', 'excellente'],
    'risk': ['low', 'medium', 'high', 'critical'],
    'risque': ['faible', 'moyen', 'eleve', 'critique'],
    'concentration': ['faible', 'moyenne', 'forte'],
    'niveau': ['faible', 'moyen', 'fort', 'tres fort'],
    'level': ['low', 'medium', 'high', 'very high'],
    'size': ['small', 'medium', 'large', 'extra large'],
    'taille': ['petite', 'moyenne', 'grande'],
  };

  static List<Map<String, dynamic>> _ordinalEncode(
    List<Map<String, dynamic>> rows,
    List<String> catCols,
  ) {
    // Python: _normalise_col first, then apply semantic order where known,
    // otherwise alphabetical on the clean values (mirrors encode_categorical).
    final labelMaps = <String, Map<String, int>>{};
    for (final col in catCols) {
      final uniqueNorm = <String>{};
      for (final row in rows) {
        uniqueNorm.add(_normaliseVal(row[col]));
      }
      final colKey = col.trim().toLowerCase();
      final ordering = _knownOrderings[colKey];

      List<String> ordered;
      if (ordering != null) {
        final rankMap = {
          for (var i = 0; i < ordering.length; i++) ordering[i]: i,
        };
        final allVals = uniqueNorm.toList()..sort();
        final known = allVals.where((v) => rankMap.containsKey(v)).toList()
          ..sort((a, b) => rankMap[a]!.compareTo(rankMap[b]!));
        final unknown = allVals.where((v) => !rankMap.containsKey(v)).toList()
          ..sort();
        ordered = [...known, ...unknown];
      } else {
        ordered = uniqueNorm.toList()..sort();
      }

      final labels = <String, int>{};
      for (var i = 0; i < ordered.length; i++) {
        labels[ordered[i]] = i;
      }
      labelMaps[col] = labels;
    }

    debugPrint('   Ordinal Encoding: ${labelMaps.length} columns');

    return rows.map((row) {
      final newRow = Map<String, dynamic>.from(row);
      for (final col in catCols) {
        final value = _normaliseVal(row[col]);
        newRow[col] = labelMaps[col]![value] ?? 0;
      }
      return newRow;
    }).toList();
  }

  // ── Target Encoding ──────────────────────────────────────────
  static List<Map<String, dynamic>> _targetEncode(
    List<Map<String, dynamic>> rows,
    List<String> catCols,
    String targetVariable,
  ) {
    // Python logic with _normalise_col:
    //   1. If target is categorical → label-encode (normalised) to numeric.
    //   2. For each non-target cat col: replace value with mean(target)
    //      grouped on the NORMALISED value. Unseen → global mean.
    //   3. If target itself was categorical → store the label-encoded values.
    //   4. No target → fall back to label encoding.
    if (targetVariable.isEmpty || !rows.first.containsKey(targetVariable)) {
      return _labelEncode(rows, catCols);
    }

    // Resolve numeric target series — label-encode if categorical
    final rawTarget = rows.map((r) => r[targetVariable]).toList();
    final parsedTarget = rawTarget
        .map((v) => double.tryParse(_normaliseVal(v)))
        .toList();
    final bool targetIsNumeric = parsedTarget.every((v) => v != null);

    List<double> targetVals;
    if (targetIsNumeric) {
      targetVals = parsedTarget.cast<double>();
    } else {
      final unique = rawTarget.map(_normaliseVal).toSet().toList()..sort();
      final labelMap = {
        for (var i = 0; i < unique.length; i++) unique[i]: i.toDouble(),
      };
      targetVals = rawTarget
          .map((v) => labelMap[_normaliseVal(v)] ?? 0.0)
          .toList();
    }

    // Global mean fallback
    final globalMean = targetVals.isEmpty
        ? 0.0
        : targetVals.reduce((a, b) => a + b) / targetVals.length;

    // Build per-category mean maps for each non-target column
    final targetMaps = <String, Map<String, double>>{};
    for (final col in catCols) {
      if (col == targetVariable) continue;
      final sums = <String, double>{};
      final counts = <String, int>{};
      for (var i = 0; i < rows.length; i++) {
        final val = _normaliseVal(rows[i][col]);
        sums[val] = (sums[val] ?? 0) + targetVals[i];
        counts[val] = (counts[val] ?? 0) + 1;
      }
      targetMaps[col] = {
        for (final e in sums.entries) e.key: e.value / (counts[e.key] ?? 1),
      };
    }

    debugPrint('   Target Encoding: ${targetMaps.length} non-target columns');

    return List<Map<String, dynamic>>.generate(rows.length, (i) {
      final row = rows[i];
      final newRow = Map<String, dynamic>.from(row);

      for (final col in catCols) {
        if (col == targetVariable) continue;
        final value = _normaliseVal(row[col]);
        newRow[col] = targetMaps[col]![value] ?? globalMean;
      }

      // Encode the target itself if it was categorical
      if (catCols.contains(targetVariable) && !targetIsNumeric) {
        newRow[targetVariable] = targetVals[i];
      }

      return newRow;
    });
  }

  // ── Binary Encoding ──────────────────────────────────────────
  static List<Map<String, dynamic>> _binaryEncode(
    List<Map<String, dynamic>> rows,
    List<String> catCols,
  ) {
    // Python: _normalise_col then LabelEncoder (sorted) → bit columns.
    // n_bits = max(1, ceil(log2(n_classes + 1))); bit0 = LSB.
    final labelMaps = <String, Map<String, int>>{};
    final bitCounts = <String, int>{};
    for (final col in catCols) {
      final uniqueVals = <String>{};
      for (final row in rows) {
        uniqueVals.add(_normaliseVal(row[col]));
      }
      final sorted = uniqueVals.toList()..sort();
      final labels = <String, int>{};
      for (var i = 0; i < sorted.length; i++) {
        labels[sorted[i]] = i;
      }
      labelMaps[col] = labels;
      final nClasses = sorted.length;
      bitCounts[col] = nClasses <= 1 ? 1 : (log(nClasses + 1) / log(2)).ceil();
    }

    debugPrint('   Binary Encoding: ${labelMaps.length} columns');

    return rows.map((row) {
      final newRow = <String, dynamic>{};
      for (final entry in row.entries) {
        if (!catCols.contains(entry.key)) {
          newRow[entry.key] = entry.value;
        }
      }
      for (final col in catCols) {
        final value = _normaliseVal(row[col]);
        final label = labelMaps[col]![value] ?? 0;
        final bits = bitCounts[col]!;
        for (var b = 0; b < bits; b++) {
          newRow['${col}_bit$b'] = (label >> b) & 1;
        }
      }
      return newRow;
    }).toList();
  }

  // ── Feature Hashing ──────────────────────────────────────────
  static List<Map<String, dynamic>> _featureHashEncode(
    List<Map<String, dynamic>> rows,
    List<String> catCols, {
    int nFeatures = 8,
  }) {
    debugPrint(
      '   Feature Hashing: ${catCols.length} columns → $nFeatures buckets each',
    );

    // Python: _normalise_col (strip+lower) before hashing so "Faible ",
    // "FAIBLE", " faible" all land in the same bucket.
    int hashString(String s, int buckets) {
      int h = 5381;
      for (final c in s.codeUnits) {
        h = ((h << 5) + h) ^ c;
      }
      return h.abs() % buckets;
    }

    return rows.map((row) {
      final newRow = <String, dynamic>{};
      for (final entry in row.entries) {
        if (!catCols.contains(entry.key)) {
          newRow[entry.key] = entry.value;
        }
      }
      for (final col in catCols) {
        final value = _normaliseVal(row[col]);
        final buckets = List<int>.filled(nFeatures, 0);
        buckets[hashString(value, nFeatures)] = 1;
        for (var b = 0; b < nFeatures; b++) {
          newRow['${col}_hash$b'] = buckets[b];
        }
      }
      return newRow;
    }).toList();
  }

  // ── CatBoost Encoding ────────────────────────────────────────
  static List<Map<String, dynamic>> _catBoostEncode(
    List<Map<String, dynamic>> rows,
    List<String> catCols,
    String targetVariable,
  ) {
    debugPrint('   CatBoost Encoding: ${catCols.length} columns');

    // Python: _normalise_col before cumsum/cumcount so dirty variants of the
    // same category share one running mean instead of diverging statistics.
    if (targetVariable.isEmpty || !rows.first.containsKey(targetVariable)) {
      return _labelEncode(rows, catCols);
    }

    // Resolve numeric target series — label-encode if categorical
    final rawTarget = rows.map((r) => r[targetVariable]).toList();
    final parsedTarget = rawTarget
        .map((v) => double.tryParse(_normaliseVal(v)))
        .toList();
    final bool targetIsNumeric = parsedTarget.every((v) => v != null);

    List<double> targetVals;
    if (targetIsNumeric) {
      targetVals = parsedTarget.cast<double>();
    } else {
      final unique = rawTarget.map(_normaliseVal).toSet().toList()..sort();
      final labelMap = {
        for (var i = 0; i < unique.length; i++) unique[i]: i.toDouble(),
      };
      targetVals = rawTarget
          .map((v) => labelMap[_normaliseVal(v)] ?? 0.0)
          .toList();
    }

    final globalMean = targetVals.isEmpty
        ? 0.0
        : targetVals.reduce((a, b) => a + b) / targetVals.length;

    return List<Map<String, dynamic>>.generate(rows.length, (rowIdx) {
      final row = rows[rowIdx];
      final newRow = Map<String, dynamic>.from(row);

      for (final col in catCols) {
        if (col == targetVariable) continue;
        final value = _normaliseVal(row[col]);

        double cumSum = 0;
        int cumCount = 0;
        for (var i = 0; i < rowIdx; i++) {
          if (_normaliseVal(rows[i][col]) == value) {
            cumSum += targetVals[i];
            cumCount++;
          }
        }

        newRow[col] = cumCount > 0 ? cumSum / cumCount : globalMean;
      }

      // Encode the target itself if it was categorical
      if (catCols.contains(targetVariable) && !targetIsNumeric) {
        newRow[targetVariable] = targetVals[rowIdx];
      }

      return newRow;
    });
  }
}
