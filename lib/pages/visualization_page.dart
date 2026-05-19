import 'dart:math' as math;
import 'package:figma_project/theme/app_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../providers/dataset_provider_uml.dart';
import '../providers/language_provider.dart';
import '../services/api_service.dart';
import '../models/domain_models.dart';

class VisualizationPage extends StatefulWidget {
  const VisualizationPage({super.key});

  @override
  State<VisualizationPage> createState() => _VisualizationPageState();
}

class _VisualizationPageState extends State<VisualizationPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Rows fetched from FastAPI backend
  List<Map<String, dynamic>> _loadedRows = [];
  bool _isLoadingRows = false;
  String? _rowsError;

  // Track which dataset's rows are loaded (string backend UUID, not local int id)
  String? _lastDatasetId;

  // Dynamic variable selections (reset when dataset changes)
  String? selectedHistogramVar;
  String? selectedXVar;
  String? selectedYVar;

  // True while heavy computation is running (variable/tab switch)
  bool _isComputing = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(_onTabChanged);
  }

  void _onTabChanged() async {
    if (!_tabController.indexIsChanging) return;
    final targetTab = _tabController.index;
    setState(() => _isComputing = true);
    final ds = Provider.of<DatasetProviderUML>(
      context,
      listen: false,
    ).currentDataset;
    if (ds != null && _loadedRows.isNotEmpty) {
      final numCols = _numericalColumns(ds);
      if (targetTab == 0 && selectedHistogramVar != null) {
        await _recomputeHistogram(selectedHistogramVar!);
      } else if (targetTab == 1 && numCols.length >= 2) {
        await _recomputeScatter(
          selectedXVar ?? numCols.first,
          selectedYVar ?? numCols[1],
        );
      } else if (targetTab == 2 && numCols.length >= 2) {
        await _recomputeCorrelation(numCols);
      }
    }
    if (!mounted) return;
    setState(() => _isComputing = false);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ── API row loader ────────────────────────────────────────────────────

  Future<void> _loadRows(dynamic ds) async {
    // BUG FIX 2: for original datasets use backendId (the API UUID),
    // not ds.path which is a local file path and is rejected by the backend.
    final datasetId = (ds is DatasetPreprocesed)
        ? ds.backendId
        : (ds.backendId as String?);

    if (datasetId == null || datasetId.isEmpty) {
      setState(() {
        _rowsError = 'Invalid dataset ID';
        _isLoadingRows = false;
      });
      return;
    }

    setState(() {
      _isLoadingRows = true;
      _rowsError = null;
      _loadedRows = [];
    });

    try {
      final response = await DatasetService.getRows(
        datasetId,
        //limit: 1500,
        limit: ds.rowCount,
        offset: 0,
      );

      final rows =
          (response['rows'] as List?)
              ?.map((row) => Map<String, dynamic>.from(row as Map))
              .toList() ??
          [];

      if (!mounted) return;
      setState(() {
        _loadedRows = rows;
        _isLoadingRows = false;
        _isComputing = true;
      });
      await _recomputeAll(ds);
      if (!mounted) return;
      setState(() => _isComputing = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _rowsError = 'Failed to load rows: $e';
        _isLoadingRows = false;
      });
    }
  }

  // Detects dataset change and triggers row fetch + resets selections
  void _syncDataset(dynamic ds) {
    // Check for null FIRST before accessing any properties
    if (ds == null) {
      return;
    }

    // BUG FIX 1: resolve the same backend ID string that _loadRows will use,
    // and compare against it — not ds.id (a local int that is often null).
    final resolvedId = (ds is DatasetPreprocesed)
        ? ds.backendId
        : (ds.backendId as String?);

    if (resolvedId == null || resolvedId == _lastDatasetId) {
      return;
    }
    _lastDatasetId = resolvedId;

    final numCols = _numericalColumns(ds);
    selectedHistogramVar = numCols.isNotEmpty ? numCols.first : null;
    selectedXVar = numCols.isNotEmpty ? numCols.first : null;
    selectedYVar = numCols.length > 1 ? numCols[1] : numCols.firstOrNull;

    _loadRows(ds);
  }

  // ── Cached pre-computed chart data ───────────────────────────────────────
  // All heavy work runs in a background isolate via compute().
  // build() reads ONLY from these cached fields — never computes inline.

  // Histogram cache
  List<Map<String, dynamic>> _cachedBins = [];
  double _cachedMean = 0, _cachedStd = 0, _cachedMin = 0, _cachedMax = 0;
  int _cachedCount = 0;

  // Scatter cache
  List<Map<String, dynamic>> _cachedPoints = [];
  double _cachedCorr = 0;

  // Correlation cache
  List<String> _cachedCorrLabels = [];
  List<List<double>> _cachedCorrMatrix = [];
  List<Map<String, dynamic>> _cachedCorrPairs = [];

  // ── Variable change entry points ──────────────────────────────────────────

  Future<void> _selectHistogramVar(String col) async {
    if (selectedHistogramVar == col) return;
    setState(() {
      _isComputing = true;
      selectedHistogramVar = col;
    });
    await _recomputeHistogram(col);
    if (!mounted) return;
    setState(() => _isComputing = false);
  }

  Future<void> _selectScatterVar({String? x, String? y}) async {
    setState(() {
      _isComputing = true;
      if (x != null) selectedXVar = x;
      if (y != null) selectedYVar = y;
    });
    final ds = Provider.of<DatasetProviderUML>(
      context,
      listen: false,
    ).currentDataset;
    final numCols = _numericalColumns(ds);
    await _recomputeScatter(
      selectedXVar ?? numCols.first,
      selectedYVar ?? (numCols.length > 1 ? numCols[1] : numCols.first),
    );
    if (!mounted) return;
    setState(() => _isComputing = false);
  }

  // ── Background isolate recompute methods ──────────────────────────────────

  Future<void> _recomputeHistogram(String col) async {
    final result = await compute(_isolateHistogram, {
      'rows': _loadedRows,
      'col': col,
    });
    if (!mounted) return;
    _cachedBins = (result['bins'] as List).cast<Map<String, dynamic>>();
    _cachedMean = result['mean'] as double;
    _cachedStd = result['std'] as double;
    _cachedMin = result['min'] as double;
    _cachedMax = result['max'] as double;
    _cachedCount = result['count'] as int;
  }

  Future<void> _recomputeScatter(String xCol, String yCol) async {
    final result = await compute(_isolateScatter, {
      'rows': _loadedRows,
      'x': xCol,
      'y': yCol,
    });
    if (!mounted) return;
    _cachedPoints = (result['points'] as List).cast<Map<String, dynamic>>();
    _cachedCorr = result['corr'] as double;
  }

  Future<void> _recomputeCorrelation(List<String> numCols) async {
    final result = await compute(_isolateCorrelation, {
      'rows': _loadedRows,
      'cols': numCols,
    });
    if (!mounted) return;
    _cachedCorrLabels = (result['labels'] as List).cast<String>();
    _cachedCorrMatrix = (result['matrix'] as List)
        .map((r) => (r as List).cast<double>())
        .toList();
    _cachedCorrPairs = (result['pairs'] as List).cast<Map<String, dynamic>>();
  }

  /// Called after rows finish loading — precomputes ALL tabs at once.
  Future<void> _recomputeAll(dynamic ds) async {
    final numCols = _numericalColumns(ds);
    if (numCols.isEmpty) return;
    final histCol = selectedHistogramVar ?? numCols.first;
    final xCol = selectedXVar ?? numCols.first;
    final yCol =
        selectedYVar ?? (numCols.length > 1 ? numCols[1] : numCols.first);
    await Future.wait([
      _recomputeHistogram(histCol),
      if (numCols.length >= 2) _recomputeScatter(xCol, yCol),
      if (numCols.length >= 2) _recomputeCorrelation(numCols),
    ]);
  }

  // ── Pure static functions — safe to run in isolates ───────────────────────

  static Map<String, dynamic> _isolateHistogram(Map<String, dynamic> args) {
    final rows = (args['rows'] as List).cast<Map<String, dynamic>>();
    final col = args['col'] as String;
    final values = rows
        .map((r) => double.tryParse(r[col]?.toString() ?? ''))
        .whereType<double>()
        .toList();
    if (values.isEmpty) {
      return {
        'bins': [],
        'mean': 0.0,
        'std': 0.0,
        'min': 0.0,
        'max': 0.0,
        'count': 0,
      };
    }
    double minV = values[0], maxV = values[0], sum = 0;
    for (final v in values) {
      if (v < minV) minV = v;
      if (v > maxV) maxV = v;
      sum += v;
    }
    final mean = sum / values.length;
    double varSum = 0;
    for (final v in values) {
      varSum += (v - mean) * (v - mean);
    }
    final std = math.sqrt(varSum / values.length);
    const bins = 6;
    final range = maxV - minV;
    List<Map<String, dynamic>> binList;
    if (range == 0) {
      binList = [
        {'range': minV.toStringAsFixed(1), 'frequency': values.length},
      ];
    } else {
      final binSize = range / bins;
      final counts = List<int>.filled(bins, 0);
      for (final v in values) {
        int idx = ((v - minV) / binSize).floor();
        if (idx >= bins) idx = bins - 1;
        counts[idx]++;
      }
      binList = List.generate(bins, (i) {
        final lo = minV + i * binSize;
        final hi = lo + binSize;
        return {
          'range': '${lo.toStringAsFixed(1)}-${hi.toStringAsFixed(1)}',
          'frequency': counts[i],
        };
      });
    }
    return {
      'bins': binList,
      'mean': mean,
      'std': std,
      'min': minV,
      'max': maxV,
      'count': values.length,
    };
  }

  static Map<String, dynamic> _isolateScatter(Map<String, dynamic> args) {
    final rows = (args['rows'] as List).cast<Map<String, dynamic>>();
    final xCol = args['x'] as String;
    final yCol = args['y'] as String;
    final points = <Map<String, dynamic>>[];
    for (final r in rows) {
      final x = double.tryParse(r[xCol]?.toString() ?? '');
      final y = double.tryParse(r[yCol]?.toString() ?? '');
      if (x != null && y != null) points.add({'x': x, 'y': y});
    }
    final corr = _pearsonStatic(
      points.map((p) => p['x'] as double).toList(),
      points.map((p) => p['y'] as double).toList(),
    );
    return {'points': points, 'corr': corr};
  }

  static Map<String, dynamic> _isolateCorrelation(Map<String, dynamic> args) {
    final rows = (args['rows'] as List).cast<Map<String, dynamic>>();
    final cols = (args['cols'] as List).cast<String>();
    final colValues = <String, List<double>>{};
    for (final c in cols) {
      colValues[c] = rows
          .map((r) => double.tryParse(r[c]?.toString() ?? ''))
          .whereType<double>()
          .toList();
    }
    final matrix = List.generate(
      cols.length,
      (i) => List.generate(
        cols.length,
        (j) => _pearsonStatic(colValues[cols[i]]!, colValues[cols[j]]!),
      ),
    );
    final pairs = <Map<String, dynamic>>[];
    for (int i = 0; i < cols.length; i++) {
      for (int j = i + 1; j < cols.length; j++) {
        pairs.add({'a': cols[i], 'b': cols[j], 'r': matrix[i][j]});
      }
    }
    pairs.sort(
      (a, b) => (b['r'] as double).abs().compareTo((a['r'] as double).abs()),
    );
    return {'labels': cols, 'matrix': matrix, 'pairs': pairs};
  }

  static double _pearsonStatic(List<double> xs, List<double> ys) {
    final len = math.min(xs.length, ys.length);
    if (len < 2) return 0;
    final mx = xs.take(len).reduce((a, b) => a + b) / len;
    final my = ys.take(len).reduce((a, b) => a + b) / len;
    double num = 0, dx2 = 0, dy2 = 0;
    for (int i = 0; i < len; i++) {
      num += (xs[i] - mx) * (ys[i] - my);
      dx2 += (xs[i] - mx) * (xs[i] - mx);
      dy2 += (ys[i] - my) * (ys[i] - my);
    }
    final denom = math.sqrt(dx2 * dy2);
    return denom == 0 ? 0 : num / denom;
  }

  // ── Kept for dataset-info tab (no heavy compute needed) ───────────────────

  List<String> _numericalColumns(dynamic ds) {
    if (ds == null) return [];
    return (ds.features as List<String>).where((f) {
      final t = (ds.columnTypes as Map<String, String>)[f] ?? 'string';
      return t == 'int' || t == 'double';
    }).toList();
  }

  // Used only in Dataset Info tab (lightweight, non-chart usage)
  List<double> _columnValues(String col) => _loadedRows
      .map((r) => double.tryParse(r[col]?.toString() ?? ''))
      .whereType<double>()
      .toList();

  double _mean(List<double> v) =>
      v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;

  String _fmt(double v) {
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toStringAsFixed(2);
  }

  String _friendlyType(String raw, LanguageProvider lang) {
    switch (raw) {
      case 'int':
      case 'double':
        return lang.t('Numerical', 'Numérique');
      case 'bool':
        return lang.t('Boolean', 'Booléen');
      default:
        return lang.t('Text', 'Texte');
    }
  }

  Color _typeColor(String friendly, LanguageProvider lang) {
    if (friendly == lang.t('Numerical', 'Numérique')) {
      return const Color(0xFF0D9488);
    } else if (friendly == lang.t('Boolean', 'Booléen')) {
      return const Color(0xFF7C3AED);
    }
    return const Color(0xFF64748B);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<DatasetProviderUML>(context);
    final lang = Provider.of<LanguageProvider>(context);
    final ds = provider.currentDataset;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncDataset(ds);
    });

    return Column(
      children: [
        // ── Header ───────────────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.fromLTRB(32, 32, 32, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                lang.visualization,
                style: GoogleFonts.poppins(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.foregroundText,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      lang.visualizationSub,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        color: AppTheme.mutedForeground,
                      ),
                    ),
                  ),
                  if (ds != null) ...[
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryBlue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppTheme.primaryBlue.withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.dataset,
                            size: 14,
                            color: AppTheme.primaryBlue,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            ds.name,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primaryBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (_isLoadingRows)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            lang.loading,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: AppTheme.mutedForeground,
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        '${_loadedRows.length} ${lang.rows}',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppTheme.mutedForeground,
                        ),
                      ),
                  ],
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // ── Tab Bar ──────────────────────────────────────────────────────
        Container(
          color: Colors.white,
          child: TabBar(
            controller: _tabController,
            labelColor: AppTheme.primaryBlue,
            unselectedLabelColor: AppTheme.mutedForeground,
            indicatorColor: AppTheme.primaryBlue,
            tabs: [
              Tab(text: lang.histogram),
              Tab(text: lang.scatterPlot),
              Tab(text: lang.correlationHeatmap),
              Tab(text: lang.t('Dataset Info', 'Infos jeu de données')),
            ],
          ),
        ),

        // ── Tab Content ──────────────────────────────────────────────────
        Expanded(
          child: ds == null
              ? _buildNoDatasetPlaceholder(lang)
              : _isLoadingRows
              ? _buildLoadingRows(lang)
              : _rowsError != null
              ? _buildRowsError(lang)
              : _isComputing
              ? _buildComputingPlaceholder(lang)
              : Container(
                  padding: const EdgeInsets.all(32),
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildHistogramTab(ds, lang),
                      _buildScatterPlotTab(ds, lang),
                      _buildCorrelationTab(ds, lang),
                      _buildDatasetInfoTab(ds, lang),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  // ── State screens ─────────────────────────────────────────────────────────

  Widget _buildNoDatasetPlaceholder(LanguageProvider lang) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.bar_chart_outlined,
            size: 72,
            color: AppTheme.mutedForeground.withOpacity(0.4),
          ),
          const SizedBox(height: 20),
          Text(
            lang.t('No Dataset Selected', 'Aucun jeu de données sélectionné'),
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: AppTheme.foregroundText,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            lang.t(
              'Go to Dataset Management, upload a file and select it\nto see dynamic visualizations here.',
              'Allez dans Gestion des données, importez un fichier et sélectionnez-le\npour voir les visualisations dynamiques ici.',
            ),
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: AppTheme.mutedForeground,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingRows(LanguageProvider lang) {
    final provider = Provider.of<DatasetProviderUML>(context, listen: false);
    final ds = provider.currentDataset;
    final int? rowCount = ds is DatasetOriginal
        ? ds.rowCount
        : ds is DatasetPreprocesed
        ? ds.rowCount
        : null;

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Animated spinner with accent color
          SizedBox(
            width: 56,
            height: 56,
            child: CircularProgressIndicator(
              strokeWidth: 4,
              color: AppTheme.primaryBlue,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            lang.t('Loading dataset rows…', 'Chargement des lignes…'),
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppTheme.foregroundText,
            ),
          ),
          const SizedBox(height: 8),
          // "Please wait" message
          Text(
            lang.t('Please wait', 'Veuillez patienter'),
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: AppTheme.mutedForeground,
            ),
          ),
          // Show estimated time for large datasets
          if (rowCount != null && rowCount > 5000) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.primaryBlue.withOpacity(0.08),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppTheme.primaryBlue.withOpacity(0.2),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 14,
                    color: AppTheme.primaryBlue,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    lang.t(
                      'Large dataset ($rowCount rows) — this may take a moment',
                      'Grand jeu de données ($rowCount lignes) — cela peut prendre un moment',
                    ),
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppTheme.primaryBlue,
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

  Widget _buildRowsError(LanguageProvider lang) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 48, color: AppTheme.destructive),
          const SizedBox(height: 16),
          Text(
            _rowsError ?? lang.t('Unknown error', 'Erreur inconnue'),
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: AppTheme.destructive,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () {
              final ds = Provider.of<DatasetProviderUML>(
                context,
                listen: false,
              ).currentDataset;
              if (ds != null) _loadRows(ds);
            },
            icon: const Icon(Icons.refresh),
            label: Text(lang.t('Retry', 'Réessayer')),
          ),
        ],
      ),
    );
  }

  Widget _buildComputingPlaceholder(LanguageProvider lang) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: AppTheme.primaryBlue,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            lang.t(
              'Preparing visualization…',
              'Préparation de la visualisation…',
            ),
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppTheme.foregroundText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            lang.t('Please wait', 'Veuillez patienter'),
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppTheme.mutedForeground,
            ),
          ),
        ],
      ),
    );
  }

  // ── Histogram Tab ─────────────────────────────────────────────────────────

  Widget _buildHistogramTab(dynamic ds, LanguageProvider lang) {
    final numCols = _numericalColumns(ds);
    if (numCols.isEmpty) return _buildNoNumericalColumns(lang);

    final activeVar = selectedHistogramVar ?? numCols.first;
    // Read from cache — never compute inline
    final bins = _cachedBins;
    final m = _cachedMean;
    final sd = _cachedStd;
    final minV = _cachedMin;
    final maxV = _cachedMax;
    final count = _cachedCount;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // ── Variable selector (wraps to new lines for many columns) ───────
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                lang.selectVariable,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w500,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: numCols.map((col) {
                  final selected = activeVar == col;
                  return ChoiceChip(
                    label: Text(col, style: GoogleFonts.poppins(fontSize: 12)),
                    selected: selected,
                    onSelected: (_) => _selectHistogramVar(col),
                    selectedColor: AppTheme.primaryBlue.withOpacity(0.15),
                    labelStyle: TextStyle(
                      color: selected
                          ? AppTheme.primaryBlue
                          : AppTheme.foregroundText,
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ── Chart + Stats ─────────────────────────────────────────────────
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Histogram chart — fixed height so the page can scroll
              Expanded(
                flex: 2,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${lang.t('Distribution of', 'Distribution de')} $activeVar',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '$count ${lang.t('values', 'valeurs')}',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppTheme.mutedForeground,
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 300,
                        child: bins.isEmpty
                            ? _emptyChart(
                                lang.t(
                                  'No numerical data',
                                  'Aucune donnée numérique',
                                ),
                              )
                            : CustomPaint(
                                size: const Size(double.infinity, 300),
                                painter: DynamicHistogramPainter(
                                  bins: bins,
                                  color: AppTheme.primaryBlue,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              // Statistics panel
              Expanded(
                flex: 1,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lang.statistics,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildStatCard(lang.t('Count', 'Nombre'), '$count'),
                      const SizedBox(height: 10),
                      _buildStatCard(lang.t('Mean', 'Moyenne'), _fmt(m)),
                      const SizedBox(height: 10),
                      _buildStatCard(lang.t('Std Dev', 'Écart-type'), _fmt(sd)),
                      const SizedBox(height: 10),
                      _buildStatCard(lang.t('Min', 'Min'), _fmt(minV)),
                      const SizedBox(height: 10),
                      _buildStatCard(lang.t('Max', 'Max'), _fmt(maxV)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Scatter Plot Tab ──────────────────────────────────────────────────────

  Widget _buildScatterPlotTab(dynamic ds, LanguageProvider lang) {
    final numCols = _numericalColumns(ds);
    if (numCols.length < 2) {
      return _buildNoNumericalColumns(
        lang,
        message: lang.t(
          'Need at least 2 numerical columns for a scatter plot.',
          'Au moins 2 colonnes numériques sont nécessaires pour un nuage de points.',
        ),
      );
    }

    final activeX = selectedXVar ?? numCols.first;
    final activeY = selectedYVar ?? numCols[1];

    // Read from cache — never compute inline
    final points = _cachedPoints;
    final corr = _cachedCorr;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.border),
          ),
          child: Row(
            children: [
              _axisDropdown(
                lang.t('X-axis', 'Axe X'),
                activeX,
                numCols,
                (v) => _selectScatterVar(x: v),
              ),
              const SizedBox(width: 20),
              _axisDropdown(
                lang.t('Y-axis', 'Axe Y'),
                activeY,
                numCols,
                (v) => _selectScatterVar(y: v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$activeY vs $activeX',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    _correlationBadge(corr, lang),
                  ],
                ),
                Text(
                  '${points.length} ${lang.t('data points', 'points de données')}',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppTheme.mutedForeground,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: points.isEmpty
                      ? _emptyChart(
                          lang.t('No paired data', 'Aucune donnée pairée'),
                        )
                      : LayoutBuilder(
                          builder: (ctx, constraints) => CustomPaint(
                            size: Size(
                              constraints.maxWidth,
                              constraints.maxHeight,
                            ),
                            painter: DynamicScatterPainter(
                              points: points,
                              color: AppTheme.primaryBlue,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── Correlation Tab ───────────────────────────────────────────────────────

  Widget _buildCorrelationTab(dynamic ds, LanguageProvider lang) {
    final numCols = _numericalColumns(ds);
    if (numCols.length < 2) {
      return _buildNoNumericalColumns(
        lang,
        message: lang.t(
          'Need at least 2 numerical columns for correlation.',
          'Au moins 2 colonnes numériques sont nécessaires pour la corrélation.',
        ),
      );
    }

    // Read from cache — never compute inline
    final matrix = _cachedCorrMatrix;
    final pairs = _cachedCorrPairs;
    final cachedLabels = _cachedCorrLabels.isNotEmpty
        ? _cachedCorrLabels
        : numCols;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lang.t('Correlation Matrix', 'Matrice de corrélation'),
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  lang.t(
                    'Pearson r between numerical columns',
                    'Pearson r entre les colonnes numériques',
                  ),
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppTheme.mutedForeground,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: LayoutBuilder(
                    builder: (ctx, constraints) => CustomPaint(
                      size: Size(constraints.maxWidth, constraints.maxHeight),
                      painter: DynamicHeatmapPainter(
                        labels: cachedLabels,
                        matrix: matrix,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          flex: 1,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lang.t('Top Correlations', 'Meilleures corrélations'),
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView.separated(
                    itemCount: math.min(pairs.length, 8),
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final p = pairs[i];
                      final r = p['r'] as double;
                      final isPos = r >= 0;
                      final color = isPos
                          ? AppTheme.accentTeal
                          : AppTheme.destructive;
                      return _buildFindingCard(
                        '${p['a']} ↔ ${p['b']}',
                        'r = ${r.toStringAsFixed(3)}',
                        isPos ? Icons.trending_up : Icons.trending_down,
                        color,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── Dataset Info Tab ──────────────────────────────────────────────────────

  Widget _buildDatasetInfoTab(dynamic ds, LanguageProvider lang) {
    final features = ds.features as List<String>;
    final columnTypes = ds.columnTypes as Map<String, String>;
    final numCols = features
        .where((f) => ['int', 'double'].contains(columnTypes[f]))
        .toList();
    final textCols = features.where((f) => columnTypes[f] == 'string').toList();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _infoSummaryCard(
                Icons.view_column_outlined,
                lang.t('Columns', 'Colonnes'),
                '${features.length}',
                AppTheme.primaryBlue,
              ),
              const SizedBox(width: 12),
              _infoSummaryCard(
                Icons.table_rows_outlined,
                lang.t('Rows', 'Lignes'),
                '${ds.rowCount}',
                AppTheme.accentTeal,
              ),
              const SizedBox(width: 12),
              _infoSummaryCard(
                Icons.numbers,
                lang.t('Numerical', 'Numérique'),
                '${numCols.length}',
                const Color(0xFF0D9488),
              ),
              const SizedBox(width: 12),
              _infoSummaryCard(
                Icons.text_fields,
                lang.t('Text', 'Texte'),
                '${textCols.length}',
                const Color(0xFF7C3AED),
              ),
            ],
          ),
          const SizedBox(height: 20),

          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    lang.t('Column Attributes', 'Attributs des colonnes'),
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const Divider(height: 1),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  color: AppTheme.muted,
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(
                          lang.t('Column', 'Colonne'),
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.mutedForeground,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          lang.t('Type', 'Type'),
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.mutedForeground,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          lang.t('Mean / Unique', 'Moyenne / Unique'),
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.mutedForeground,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          lang.t('Min / Max', 'Min / Max'),
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.mutedForeground,
                          ),
                        ),
                      ),
                      const SizedBox(width: 60),
                    ],
                  ),
                ),
                ...features.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final col = entry.value;
                  final rawType = columnTypes[col] ?? 'string';
                  final isNum = rawType == 'int' || rawType == 'double';
                  final isTarget = col == (ds.targetVariable as String);
                  final vals = _columnValues(col);

                  String statA = '—';
                  String statB = '—';
                  if (isNum && vals.isNotEmpty) {
                    statA = _fmt(_mean(vals));
                    statB =
                        '${_fmt(vals.reduce(math.min))} / ${_fmt(vals.reduce(math.max))}';
                  } else if (!isNum && _loadedRows.isNotEmpty) {
                    final unique = _loadedRows
                        .map((r) => r[col]?.toString() ?? '')
                        .toSet()
                        .length;
                    statA = '$unique ${lang.t('unique', 'unique')}';
                  }

                  final friendlyType = _friendlyType(rawType, lang);
                  final tc = _typeColor(friendlyType, lang);

                  return Container(
                    decoration: BoxDecoration(
                      color: idx.isEven
                          ? Colors.white
                          : AppTheme.muted.withOpacity(0.4),
                      border: const Border(
                        bottom: BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Row(
                              children: [
                                if (isTarget)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: Icon(
                                      Icons.adjust_rounded,
                                      size: 14,
                                      color: AppTheme.primaryBlue,
                                    ),
                                  ),
                                Expanded(
                                  child: Text(
                                    col,
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: isTarget
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isTarget
                                          ? AppTheme.primaryBlue
                                          : AppTheme.foregroundText,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: tc.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                friendlyType,
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: tc,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              statA,
                              style: GoogleFonts.poppins(fontSize: 12),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              statB,
                              style: GoogleFonts.poppins(fontSize: 12),
                            ),
                          ),
                          SizedBox(
                            width: 60,
                            child: isNum && vals.isNotEmpty
                                ? _miniSparkline(vals)
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Reusable sub-widgets ──────────────────────────────────────────────────

  Widget _buildNoNumericalColumns(LanguageProvider lang, {String? message}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 48,
            color: Colors.orange.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            message ??
                lang.t(
                  'No numerical columns found in this dataset.',
                  'Aucune colonne numérique trouvée dans ce jeu de données.',
                ),
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: AppTheme.mutedForeground,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyChart(String msg) => Center(
    child: Text(
      msg,
      style: GoogleFonts.poppins(color: AppTheme.mutedForeground),
    ),
  );

  Widget _axisDropdown(
    String label,
    String current,
    List<String> cols,
    ValueChanged<String?> onChanged,
  ) {
    return Expanded(
      child: Row(
        children: [
          Text(
            '$label:',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonFormField<String>(
              initialValue: current,
              items: cols
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: onChanged,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                isDense: true,
              ),
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: AppTheme.foregroundText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _correlationBadge(double r, LanguageProvider lang) {
    final isPos = r >= 0;
    final abs = r.abs();
    final label = abs > 0.7
        ? lang.t('Strong', 'Fort')
        : abs > 0.4
        ? lang.t('Moderate', 'Modéré')
        : lang.t('Weak', 'Faible');
    final color = isPos ? AppTheme.accentTeal : AppTheme.destructive;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(
        '$label ${isPos ? '↑' : '↓'} r=${r.toStringAsFixed(2)}',
        style: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _buildStatCard(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.muted,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppTheme.mutedForeground,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFindingCard(
    String title,
    String detail,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                    color: color,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  detail,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: AppTheme.foregroundText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoSummaryCard(
    IconData icon,
    String label,
    String value,
    Color color,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppTheme.mutedForeground,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniSparkline(List<double> values) {
    return LayoutBuilder(
      builder: (ctx, c) {
        return CustomPaint(
          size: Size(c.maxWidth, 28),
          painter: SparklinePainter(
            values: values,
            color: AppTheme.primaryBlue,
          ),
        );
      },
    );
  }
}

// ── Custom Painters ───────────────────────────────────────────────────────────

class DynamicHistogramPainter extends CustomPainter {
  final List<Map<String, dynamic>> bins;
  final Color color;

  DynamicHistogramPainter({required this.bins, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (bins.isEmpty) return;

    const double leftPad = 48, bottomPad = 36, topPad = 8, rightPad = 8;
    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - topPad - bottomPad;

    final maxFreq = bins
        .map((b) => (b['frequency'] as num?)?.toInt() ?? 0)
        .reduce(math.max)
        .toDouble();

    final paint = Paint()..style = PaintingStyle.fill;
    final barW = chartW / bins.length;
    const gap = 4.0;

    final gridPaint = Paint()
      ..color = Colors.grey.shade200
      ..strokeWidth = 1;
    for (int g = 0; g <= 4; g++) {
      final y = topPad + chartH * (1 - g / 4);
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(leftPad + chartW, y),
        gridPaint,
      );
      _drawText(
        canvas,
        (maxFreq * g / 4).round().toString(),
        Offset(0, y - 7),
        38,
        TextAlign.right,
        color: Colors.grey.shade500,
        fontSize: 9,
      );
    }

    for (int i = 0; i < bins.length; i++) {
      final freq = ((bins[i]['frequency'] as num?)?.toInt() ?? 0).toDouble();
      final barH = (freq / maxFreq) * chartH;
      final left = leftPad + i * barW + gap / 2;
      final top = topPad + chartH - barH;

      paint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color, color.withOpacity(0.65)],
      ).createShader(Rect.fromLTWH(left, top, barW - gap, barH));

      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(left, top, barW - gap, barH),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        paint,
      );

      final label = bins[i]['range'] as String;
      _drawText(
        canvas,
        label.split('-').first,
        Offset(left, topPad + chartH + 6),
        barW - gap,
        TextAlign.center,
        color: Colors.grey.shade600,
        fontSize: 8,
      );
    }

    final axisPaint = Paint()
      ..color = Colors.grey.shade400
      ..strokeWidth = 1.5;
    canvas.drawLine(
      Offset(leftPad, topPad),
      Offset(leftPad, topPad + chartH),
      axisPaint,
    );
    canvas.drawLine(
      Offset(leftPad, topPad + chartH),
      Offset(leftPad + chartW, topPad + chartH),
      axisPaint,
    );
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset,
    double width,
    TextAlign align, {
    Color? color,
    double fontSize = 10,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color ?? Colors.black87,
          fontSize: fontSize,
          fontFamily: 'Poppins',
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: align,
    )..layout(minWidth: 0, maxWidth: width);
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant DynamicHistogramPainter old) =>
      old.bins != bins || old.color != color;
}

// ─────────────────────────────────────────────────────────────────────────────

class DynamicScatterPainter extends CustomPainter {
  final List<Map<String, dynamic>> points;
  final Color color;

  DynamicScatterPainter({required this.points, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    const double pad = 36;
    final chartW = size.width - pad * 2;
    final chartH = size.height - pad * 2;

    final xs = points.map<double>((p) => p['x'] as double).toList();
    final ys = points.map<double>((p) => p['y'] as double).toList();
    final minX = xs.reduce(math.min), maxX = xs.reduce(math.max);
    final minY = ys.reduce(math.min), maxY = ys.reduce(math.max);
    final rangeX = (maxX - minX) == 0 ? 1.0 : maxX - minX;
    final rangeY = (maxY - minY) == 0 ? 1.0 : maxY - minY;

    final gridPaint = Paint()
      ..color = Colors.grey.shade200
      ..strokeWidth = 1;
    for (int g = 0; g <= 4; g++) {
      canvas.drawLine(
        Offset(pad + chartW * g / 4, pad),
        Offset(pad + chartW * g / 4, pad + chartH),
        gridPaint,
      );
      canvas.drawLine(
        Offset(pad, pad + chartH * g / 4),
        Offset(pad + chartW, pad + chartH * g / 4),
        gridPaint,
      );
    }

    for (final p in points) {
      final px = pad + ((p['x'] as double) - minX) / rangeX * chartW;
      final py = pad + chartH - ((p['y'] as double) - minY) / rangeY * chartH;
      canvas.drawCircle(
        Offset(px, py),
        5,
        Paint()..color = color.withOpacity(0.5),
      );
      canvas.drawCircle(
        Offset(px, py),
        5,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    final axisPaint = Paint()
      ..color = Colors.grey.shade400
      ..strokeWidth = 1.5;
    canvas.drawLine(Offset(pad, pad), Offset(pad, pad + chartH), axisPaint);
    canvas.drawLine(
      Offset(pad, pad + chartH),
      Offset(pad + chartW, pad + chartH),
      axisPaint,
    );
  }

  @override
  bool shouldRepaint(covariant DynamicScatterPainter old) =>
      old.points != points;
}

// ─────────────────────────────────────────────────────────────────────────────

class DynamicHeatmapPainter extends CustomPainter {
  final List<String> labels;
  final List<List<double>> matrix;

  DynamicHeatmapPainter({required this.labels, required this.matrix});

  @override
  void paint(Canvas canvas, Size size) {
    final n = labels.length;
    if (n == 0) return;

    const labelSpace = 52.0;
    final cellW = (size.width - labelSpace) / n;
    final cellH = (size.height - labelSpace) / n;

    for (int i = 0; i < n; i++) {
      for (int j = 0; j < n; j++) {
        final r = matrix[i][j];
        final left = labelSpace + j * cellW;
        final top = labelSpace + i * cellH;

        canvas.drawRect(
          Rect.fromLTWH(left + 1, top + 1, cellW - 2, cellH - 2),
          Paint()
            ..color = r >= 0
                ? const Color(0xFF0D9488).withOpacity(r.abs())
                : const Color(0xFFEF4444).withOpacity(r.abs()),
        );

        final tp = TextPainter(
          text: TextSpan(
            text: r.toStringAsFixed(2),
            style: TextStyle(
              color: r.abs() > 0.5 ? Colors.white : Colors.black87,
              fontSize: math.min(cellH * 0.28, 11),
              fontFamily: 'Poppins',
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: cellW);
        tp.paint(
          canvas,
          Offset(left + (cellW - tp.width) / 2, top + (cellH - tp.height) / 2),
        );
      }

      final lbl = labels[i].length > 6 ? labels[i].substring(0, 6) : labels[i];

      final colTp = TextPainter(
        text: TextSpan(
          text: lbl,
          style: TextStyle(
            color: Colors.grey.shade700,
            fontSize: 10,
            fontFamily: 'Poppins',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: cellW);
      colTp.paint(
        canvas,
        Offset(
          labelSpace + i * cellW + (cellW - colTp.width) / 2,
          labelSpace - colTp.height - 4,
        ),
      );

      final rowTp = TextPainter(
        text: TextSpan(
          text: lbl,
          style: TextStyle(
            color: Colors.grey.shade700,
            fontSize: 10,
            fontFamily: 'Poppins',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: labelSpace - 4);
      rowTp.paint(
        canvas,
        Offset(
          labelSpace - rowTp.width - 4,
          labelSpace + i * cellH + (cellH - rowTp.height) / 2,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant DynamicHeatmapPainter old) =>
      old.labels != labels || old.matrix != matrix;
}

// ─────────────────────────────────────────────────────────────────────────────

class SparklinePainter extends CustomPainter {
  final List<double> values;
  final Color color;

  SparklinePainter({required this.values, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final range = (maxV - minV) == 0 ? 1.0 : maxV - minV;

    final path = Path();
    for (int i = 0; i < values.length; i++) {
      final x = i / (values.length - 1) * size.width;
      final y = size.height - (values[i] - minV) / range * size.height;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant SparklinePainter old) => old.values != values;
}
