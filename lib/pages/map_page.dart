import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import '../providers/dataset_provider_uml.dart';
import '../providers/language_provider.dart';
import '../models/domain_models.dart';
import '../theme/app_theme.dart';
import '../routes/app_router.dart';
import '../services/api_service.dart';

// Data structures (unchanged)
class HeatMapData {
  final double lat;
  final double lng;
  final double value;
  HeatMapData({required this.lat, required this.lng, required this.value});
}

class TimeFrame {
  final DateTime date;
  final List<HeatMapData> phytoplankton;
  final List<HeatMapData> temperature;
  final List<HeatMapData> salinity;
  final List<HeatMapData> biodiversity;
  TimeFrame({
    required this.date,
    required this.phytoplankton,
    required this.temperature,
    required this.salinity,
    required this.biodiversity,
  });
}

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> with TickerProviderStateMixin {
  final MapController _mapController = MapController();
  List<TimeFrame> _timeFrames = [];
  int _currentTimeIndex = 0;
  String _activeLayer = 'phytoplankton';
  double _layerOpacity = 0.7;
  bool _isAnimating = false;
  bool _showLegend = true;
  Timer? _animationTimer;

  // Real geospatial state
  bool _hasGeospatialData = false;
  bool _isLoadingPoints = false;
  List<LatLng> _datasetPoints = [];
  String? _datasetName;
  String? _latColumn;
  String? _lngColumn;
  int _pointCount = 0;
  int _variableCount = 0;
  LatLng? _mapCenter;
  Dataset? _lastCheckedDataset;

  // FIX #5 — polygon cache to avoid rebuilding thousands of objects every setState
  List<Polygon>? _cachedPolygons;
  String? _cachedLayer;
  int? _cachedTimeIndex;
  double? _cachedOpacity;

  // Legend gradient widgets (purely visual, language-independent)
  final Map<String, Widget> _legendGradients = {
    'phytoplankton': Container(
      height: 32,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF10B981), Color(0xFFB9B981)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(4),
      ),
    ),
    'temperature': Container(
      height: 32,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3B82F6), Color(0xFFFBBF24), Color(0xFFEF4444)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(4),
      ),
    ),
    'salinity': Container(
      height: 32,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF9333EA), Color(0xFFEAB308)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(4),
      ),
    ),
    'biodiversity': Container(
      height: 32,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF059669), Color(0xFF969669)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(4),
      ),
    ),
  };

  // Layer label metadata — resolved from lang at render time
  Map<String, Map<String, dynamic>> _layerLabels(LanguageProvider lang) => {
    'phytoplankton': {
      'name': lang.t(
        'Phytoplankton/Chlorophyll Concentration',
        'Concentration Phytoplancton/Chlorophylle',
      ),
      'unit': 'mg/m³',
      'min': lang.t('Low', 'Faible'),
      'max': lang.t('High', 'Élevé'),
    },
    'temperature': {
      'name': lang.t(
        'Sea Surface Temperature',
        'Température de surface de la mer',
      ),
      'unit': '°C',
      'min': lang.t('Cold (5°C)', 'Froid (5°C)'),
      'max': lang.t('Warm (25°C)', 'Chaud (25°C)'),
    },
    'salinity': {
      'name': lang.t('Salinity Levels', 'Niveaux de salinité'),
      'unit': 'PSU',
      'min': lang.t('Low (30)', 'Faible (30)'),
      'max': lang.t('High (40)', 'Élevé (40)'),
    },
    'biodiversity': {
      'name': lang.t('Biodiversity Density', 'Densité de biodiversité'),
      'unit': 'Species/km²',
      'min': lang.t('Low', 'Faible'),
      'max': lang.t('High', 'Élevé'),
    },
  };

  @override
  void initState() {
    super.initState();
    // FIX #4 — defer heavy mock-data generation off the first frame
    // so the UI is not blocked on initial load / hot reload.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _generateMockData());
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // FIX #6 — use listen:false so provider rebuilds don't repeatedly
    // trigger didChangeDependencies and re-fire the async load.
    final ds = Provider.of<DatasetProviderUML>(
      context,
      listen: false,
    ).currentDataset;
    if (ds != null && ds != _lastCheckedDataset) {
      _lastCheckedDataset = ds;
      _checkAndLoadGeospatial(ds);
    } else if (ds == null && _hasGeospatialData) {
      setState(() {
        _hasGeospatialData = false;
        _datasetPoints = [];
      });
    }
  }

  @override
  void dispose() {
    // FIX #1 — cancel timer on dispose so the periodic callback
    // never fires on a dead widget.
    _animationTimer?.cancel();
    _animationTimer = null;
    super.dispose();
  }

  // ── Detect lat/lng columns ──────────────────────────────────────────────
  static const _latNames = ['latitude', 'lat', 'y', 'decimallatitude'];
  static const _lngNames = [
    'longitude',
    'lng',
    'lon',
    'long',
    'x',
    'decimallongitude',
  ];

  String? _detectColumn(List<String> features, List<String> candidates) {
    for (final c in candidates) {
      final match = features.firstWhere(
        (f) =>
            f.toLowerCase().replaceAll(RegExp(r'[\s_]'), '') ==
            c.replaceAll(RegExp(r'[\s_]'), ''),
        orElse: () => '',
      );
      if (match.isNotEmpty) return match;
    }
    return null;
  }

  // Fetch only up to 20 rows — one fast API call, instant rendering.
  static const int _kMaxPoints = 20;

  Future<void> _checkAndLoadGeospatial(Dataset ds) async {
    if (ds is! DatasetOriginal) return;
    final orig = ds;

    final latCol = _detectColumn(orig.features, _latNames);
    final lngCol = _detectColumn(orig.features, _lngNames);

    if (latCol == null || lngCol == null) {
      if (!mounted) return;
      setState(() {
        _hasGeospatialData = false;
        _datasetPoints = [];
      });
      return;
    }

    if (!mounted) return;
    setState(() {
      _isLoadingPoints = true;
      _latColumn = latCol;
      _lngColumn = lngCol;
      _datasetName = orig.name;
      _variableCount = orig.features.length;
      _datasetPoints = []; // clear stale points from previous dataset
    });

    try {
      // Fetch only 20 rows — single fast API call, instant render.
      final response = await DatasetService.getRows(
        orig.path,
        limit: _kMaxPoints,
        offset: 0,
      );

      if (!mounted) return;

      final rows = response['rows'] as List? ?? [];
      final points = <LatLng>[];

      for (final rowData in rows) {
        final data = rowData is Map ? Map<String, dynamic>.from(rowData) : {};
        if (data.isEmpty) continue;
        final latVal = double.tryParse(data[latCol]?.toString() ?? '');
        final lngVal = double.tryParse(data[lngCol]?.toString() ?? '');
        if (latVal != null && lngVal != null) {
          points.add(LatLng(latVal, lngVal));
        }
      }

      if (!mounted) return;

      if (points.isEmpty) {
        setState(() {
          _hasGeospatialData = false;
          _isLoadingPoints = false;
          _datasetPoints = [];
        });
        return;
      }

      final avgLat =
          points.map((p) => p.latitude).reduce((a, b) => a + b) / points.length;
      final avgLng =
          points.map((p) => p.longitude).reduce((a, b) => a + b) /
          points.length;

      setState(() {
        _datasetPoints = points;
        _pointCount = points.length;
        _mapCenter = LatLng(avgLat, avgLng);
        _hasGeospatialData = true;
        _isLoadingPoints = false;
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _mapController.move(_mapCenter!, 5);
      });
    } catch (e) {
      debugPrint('Error loading geospatial points: $e');
      if (!mounted) return;
      setState(() => _isLoadingPoints = false);
    }
  }

  void _generateMockData() {
    const double minLat = 35.0;
    const double maxLat = 62.0;
    const double minLon = -12.0;
    const double maxLon = 20.0;
    const double step = 0.8;
    final int latSteps = ((maxLat - minLat) / step).ceil();
    final int lonSteps = ((maxLon - minLon) / step).ceil();

    double baseValue(double lat, double lng, int timeIndex) {
      double base = sin(lat / 10) * cos(lng / 10);
      double timeVar = sin(timeIndex / 2) * 0.3;
      Random rand = Random((lat * 1000 + lng * 1000).toInt());
      double randomVal = rand.nextDouble() * 0.3;
      double coastal = sin(lat / 5) * 0.2;
      double val = base + timeVar + randomVal + coastal + 0.3;
      return val.clamp(0.0, 1.0);
    }

    _timeFrames = [];
    for (int t = 0; t < 4; t++) {
      DateTime date = DateTime(2026, 2, 10 + t * 5);
      List<HeatMapData> phytoplankton = [];
      List<HeatMapData> temperature = [];
      List<HeatMapData> salinity = [];
      List<HeatMapData> biodiversity = [];

      for (int i = 0; i <= latSteps; i++) {
        double lat = minLat + i * step;
        for (int j = 0; j <= lonSteps; j++) {
          double lon = minLon + j * step;
          double base = baseValue(lat, lon, t);

          double phyto =
              (base *
                      (0.6 +
                          Random(lat.toInt() + lon.toInt() + t).nextDouble() *
                              0.4))
                  .clamp(0.0, 1.0);
          double temp =
              (base *
                      (0.5 +
                          Random(
                                lat.toInt() + lon.toInt() + t + 100,
                              ).nextDouble() *
                              0.5))
                  .clamp(0.0, 1.0);
          double sal =
              (base *
                      (0.4 +
                          Random(
                                lat.toInt() + lon.toInt() + t + 200,
                              ).nextDouble() *
                              0.6))
                  .clamp(0.0, 1.0);
          double bio =
              (base *
                      (0.7 +
                          Random(
                                lat.toInt() + lon.toInt() + t + 300,
                              ).nextDouble() *
                              0.3))
                  .clamp(0.0, 1.0);

          phytoplankton.add(HeatMapData(lat: lat, lng: lon, value: phyto));
          temperature.add(HeatMapData(lat: lat, lng: lon, value: temp));
          salinity.add(HeatMapData(lat: lat, lng: lon, value: sal));
          biodiversity.add(HeatMapData(lat: lat, lng: lon, value: bio));
        }
      }

      _timeFrames.add(
        TimeFrame(
          date: date,
          phytoplankton: phytoplankton,
          temperature: temperature,
          salinity: salinity,
          biodiversity: biodiversity,
        ),
      );
    }
  }

  Color _getColorForValue(double value, String layerType) {
    double opacity = 0.4 + value * 0.5;
    opacity = opacity.clamp(0.0, 1.0);

    switch (layerType) {
      case 'phytoplankton':
        int green = 16 + (value * 169).round();
        return Color.fromRGBO(0, green, 129, opacity);
      case 'temperature':
        if (value < 0.33) return Color.fromRGBO(59, 130, 246, opacity);
        if (value < 0.67) return Color.fromRGBO(251, 191, 36, opacity);
        return Color.fromRGBO(239, 68, 68, opacity);
      case 'salinity':
        if (value < 0.5) return Color.fromRGBO(147, 51, 234, opacity);
        return Color.fromRGBO(234, 179, 8, opacity);
      case 'biodiversity':
        int bio = 5 + (value * 145).round();
        return Color.fromRGBO(bio, 150, 105, opacity);
      default:
        return Colors.transparent;
    }
  }

  // FIX #5 — cache polygon list; only rebuild when layer / time / opacity changes
  List<Polygon> _buildHeatMapPolygons() {
    if (_activeLayer == 'none') return [];

    // Return cache if nothing relevant changed
    if (_cachedPolygons != null &&
        _cachedLayer == _activeLayer &&
        _cachedTimeIndex == _currentTimeIndex &&
        _cachedOpacity == _layerOpacity) {
      return _cachedPolygons!;
    }

    if (_timeFrames.isEmpty) return [];

    final timeFrame = _timeFrames[_currentTimeIndex];
    List<HeatMapData> data;
    switch (_activeLayer) {
      case 'phytoplankton':
        data = timeFrame.phytoplankton;
        break;
      case 'temperature':
        data = timeFrame.temperature;
        break;
      case 'salinity':
        data = timeFrame.salinity;
        break;
      case 'biodiversity':
        data = timeFrame.biodiversity;
        break;
      default:
        return [];
    }

    const double halfStep = 0.4;
    final polygons = <Polygon>[];
    for (var point in data) {
      final color = _getColorForValue(point.value, _activeLayer);
      polygons.add(
        Polygon(
          points: [
            LatLng(point.lat - halfStep, point.lng - halfStep),
            LatLng(point.lat - halfStep, point.lng + halfStep),
            LatLng(point.lat + halfStep, point.lng + halfStep),
            LatLng(point.lat + halfStep, point.lng - halfStep),
          ],
          color: color.withOpacity(_layerOpacity),
          borderColor: color.withOpacity(0),
          borderStrokeWidth: 0,
        ),
      );
    }

    // Store cache
    _cachedPolygons = polygons;
    _cachedLayer = _activeLayer;
    _cachedTimeIndex = _currentTimeIndex;
    _cachedOpacity = _layerOpacity;

    return polygons;
  }

  // FIX #1 — check mounted inside Timer callback; cancel on dispose (already in dispose())
  void _startAnimation() {
    _stopAnimation(); // cancel any existing timer first
    setState(() => _isAnimating = true);
    _animationTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _currentTimeIndex = (_currentTimeIndex + 1) % _timeFrames.length;
      });
    });
  }

  void _stopAnimation() {
    _animationTimer?.cancel();
    _animationTimer = null;
    _isAnimating = false;
  }

  void _handleTimeSliderChanged(int value) {
    setState(() {
      _currentTimeIndex = value;
      _stopAnimation();
    });
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final lang = Provider.of<LanguageProvider>(context);
    final isAuthenticated = auth.isAuthenticated;

    if (!isAuthenticated) {
      return _buildGuestAlert(lang);
    }

    if (_isLoadingPoints) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!_hasGeospatialData) {
      return _buildNoGeospatialData(lang);
    }

    // With geospatial data – full map interface
    return Container(
      padding: const EdgeInsets.all(24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 320,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _buildDatasetInfoCard(lang),
                  const SizedBox(height: 16),
                  _buildLayerControlsCard(lang),
                  const SizedBox(height: 16),
                  _buildInfoCard(lang),
                ],
              ),
            ),
          ),
          const SizedBox(width: 24),
          Expanded(child: _buildMapCard(lang)),
        ],
      ),
    );
  }

  // ── Guest alert ───────────────────────────────────────────────────────────

  Widget _buildGuestAlert(LanguageProvider lang) {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(32),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFCD34D)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.warning_amber, size: 48, color: Color(0xFFF59E0B)),
            const SizedBox(height: 16),
            Text(
              lang.t('Sign in required', 'Connexion requise'),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF92400E),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              lang.t(
                'You need to be signed in to access the Map visualization. Please sign in to view geospatial data.',
                'Vous devez être connecté pour accéder à la visualisation de la carte. Veuillez vous connecter pour voir les données géospatiales.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF92400E)),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => context.go(AppRoutes.login),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryBlue,
              ),
              child: Text(lang.signIn),
            ),
          ],
        ),
      ),
    );
  }

  // ── No geospatial data ────────────────────────────────────────────────────

  Widget _buildNoGeospatialData(LanguageProvider lang) {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(32),
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFEF3C7), Colors.white],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF59E0B)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: Color(0xFFF59E0B),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.map, size: 40, color: Colors.white),
            ),
            const SizedBox(height: 24),
            Text(
              lang.t(
                'No Geospatial Data Available',
                'Aucune donnée géospatiale disponible',
              ),
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Color(0xFF92400E),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              lang.t(
                'We don\'t have any actual geospatial information about this area in your current dataset. The dataset you uploaded does not contain location data (latitude/longitude coordinates).',
                'Votre jeu de données actuel ne contient pas d\'informations géospatiales. Le fichier importé ne contient pas de données de localisation (coordonnées latitude/longitude).',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF92400E)),
            ),
            const SizedBox(height: 24),
            Container(
              constraints: const BoxConstraints(maxWidth: 500),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.primaryBlue),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.info,
                        color: AppTheme.primaryBlue,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        lang.t(
                          'To view map visualizations:',
                          'Pour afficher les visualisations de carte :',
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.foregroundText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(left: 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          lang.t(
                            '• Upload a dataset that includes latitude and longitude columns',
                            '• Importez un jeu de données avec des colonnes latitude et longitude',
                          ),
                        ),
                        Text(
                          lang.t(
                            '• Ensure location coordinates are in decimal format (e.g., 43.5, 7.2)',
                            '• Assurez-vous que les coordonnées sont en format décimal (ex. 43,5 / 7,2)',
                          ),
                        ),
                        Text(
                          lang.t(
                            '• Try importing sample datasets from URLs containing "phytoplankton", "coral", or "fish"',
                            '• Essayez d\'importer des données depuis des URLs contenant "phytoplankton", "corail" ou "poisson"',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () => context.go(AppRoutes.datasetManagement),
              icon: const Icon(Icons.upload),
              label: Text(
                lang.t(
                  'Go to Dataset Management',
                  'Aller à la gestion des données',
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryBlue,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Dataset info card ─────────────────────────────────────────────────────

  Widget _buildDatasetInfoCard(LanguageProvider lang) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFF14B8A6)),
      ),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF0FDFA), Colors.white],
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.dataset, size: 20, color: Color(0xFF14B8A6)),
                  const SizedBox(width: 8),
                  Text(
                    lang.t('Active Dataset', 'Jeu de données actif'),
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.foregroundText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _datasetName ?? '',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryBlue,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _infoChip(
                    Icons.place_outlined,
                    '$_pointCount ${lang.t('points', 'points')}',
                    const Color(0xFF0D9488),
                  ),
                  const SizedBox(width: 8),
                  _infoChip(
                    Icons.view_column_outlined,
                    '$_variableCount ${lang.t('variables', 'variables')}',
                    AppTheme.primaryBlue,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _infoChip(
                    Icons.arrow_upward_rounded,
                    'Lat: $_latColumn',
                    const Color(0xFF7C3AED),
                  ),
                  const SizedBox(width: 8),
                  _infoChip(
                    Icons.arrow_forward_rounded,
                    'Lng: $_lngColumn',
                    const Color(0xFFDB2777),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // ── Layer controls card ───────────────────────────────────────────────────

  Widget _buildLayerControlsCard(LanguageProvider lang) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppTheme.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.layers,
                  size: 20,
                  color: AppTheme.foregroundText,
                ),
                const SizedBox(width: 8),
                Text(
                  lang.t('Marine Data Layers', 'Couches de données marines'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.foregroundText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              lang.t('Active Layer', 'Couche active'),
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _activeLayer,
              items: [
                DropdownMenuItem(
                  value: 'none',
                  child: Text(lang.t('None', 'Aucune')),
                ),
                DropdownMenuItem(
                  value: 'phytoplankton',
                  child: Text(
                    lang.t(
                      'Phytoplankton/Chlorophyll',
                      'Phytoplancton/Chlorophylle',
                    ),
                  ),
                ),
                DropdownMenuItem(
                  value: 'temperature',
                  child: Text(
                    lang.t('Sea Surface Temperature', 'Température de surface'),
                  ),
                ),
                DropdownMenuItem(
                  value: 'salinity',
                  child: Text(lang.t('Salinity', 'Salinité')),
                ),
                DropdownMenuItem(
                  value: 'biodiversity',
                  child: Text(
                    lang.t('Biodiversity Density', 'Densité de biodiversité'),
                  ),
                ),
              ],
              onChanged: (value) {
                setState(() {
                  _activeLayer = value!;
                });
              },
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: AppTheme.border),
                ),
              ),
            ),
            if (_activeLayer != 'none') ...[
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(lang.t('Layer Intensity', 'Intensité de la couche')),
                  Text('${(_layerOpacity * 100).round()}%'),
                ],
              ),
              Slider(
                value: _layerOpacity,
                min: 0.2,
                max: 1.0,
                divisions: 8,
                label: '${(_layerOpacity * 100).round()}%',
                onChanged: (value) {
                  setState(() {
                    _layerOpacity = value;
                  });
                },
                activeColor: AppTheme.primaryBlue,
              ),
              const SizedBox(height: 16),
              Text(
                lang.t('Time Frame', 'Période temporelle'),
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  IconButton(
                    icon: Icon(_isAnimating ? Icons.pause : Icons.play_arrow),
                    onPressed: () {
                      setState(() {
                        if (_isAnimating) {
                          _stopAnimation();
                        } else {
                          _startAnimation();
                        }
                      });
                    },
                    style: IconButton.styleFrom(
                      backgroundColor: _isAnimating
                          ? AppTheme.primaryBlue
                          : Colors.transparent,
                      foregroundColor: _isAnimating
                          ? Colors.white
                          : AppTheme.primaryBlue,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F2FE),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Center(
                        child: Text(
                          _timeFrames.isNotEmpty
                              ? _timeFrames[_currentTimeIndex].date
                                    .toString()
                                    .substring(0, 10)
                              : '',
                          style: const TextStyle(color: AppTheme.primaryBlue),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_timeFrames.isNotEmpty)
                Slider(
                  value: _currentTimeIndex.toDouble(),
                  min: 0,
                  max: (_timeFrames.length - 1).toDouble(),
                  divisions: _timeFrames.length - 1,
                  label: _timeFrames[_currentTimeIndex].date
                      .toString()
                      .substring(0, 10),
                  onChanged: (value) => _handleTimeSliderChanged(value.round()),
                  activeColor: AppTheme.primaryBlue,
                ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Checkbox(
                    value: _showLegend,
                    onChanged: (value) {
                      setState(() {
                        _showLegend = value ?? false;
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => setState(() => _showLegend = !_showLegend),
                    child: Row(
                      children: [
                        const Icon(Icons.info, size: 16),
                        const SizedBox(width: 4),
                        Text(
                          lang.t('Show Color Legend', 'Afficher la légende'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Info card ─────────────────────────────────────────────────────────────

  Widget _buildInfoCard(LanguageProvider lang) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppTheme.border),
      ),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFE0F2FE), Color(0xFFF0FDFA)],
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                lang.t(
                  '📊 Marine Data Visualization',
                  '📊 Visualisation des données marines',
                ),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.foregroundText,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                lang.t(
                  'Explore real-time marine environmental data across ${_datasetName ?? 'your selected region'}. Select different layers to visualize phytoplankton concentration, temperature, salinity, and biodiversity patterns.',
                  'Explorez les données environnementales marines de ${_datasetName ?? 'votre région sélectionnée'}. Sélectionnez différentes couches pour visualiser la concentration en phytoplancton, la température, la salinité et la biodiversité.',
                ),
                style: TextStyle(fontSize: 12, color: AppTheme.mutedForeground),
              ),
              const Divider(color: AppTheme.border, height: 24),
              Text(
                lang.t(
                  '💡 Tip: Use the animation controls to observe temporal changes in marine conditions.',
                  '💡 Astuce : Utilisez les contrôles d\'animation pour observer les changements temporels des conditions marines.',
                ),
                style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Map card ──────────────────────────────────────────────────────────────

  Widget _buildMapCard(LanguageProvider lang) {
    final labels = _layerLabels(lang);
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppTheme.border),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.map, size: 20, color: AppTheme.foregroundText),
                const SizedBox(width: 8),
                Text(
                  lang.t(
                    'Marine Environmental Data Map',
                    'Carte des données environnementales marines',
                  ),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.foregroundText,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _mapCenter ?? const LatLng(20.0, 0.0),
                      initialZoom: 5,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.oceanxplain',
                        additionalOptions: const {
                          'attribution': 'OpenStreetMap contributors',
                        },
                      ),
                      PolygonLayer(polygons: _buildHeatMapPolygons()),
                      // CircleLayer renders all points in a single GPU draw call,
                      // unlike MarkerLayer which creates one Flutter widget per point.
                      // This is dramatically faster for thousands of points.
                      if (_datasetPoints.isNotEmpty)
                        CircleLayer(
                          circles: _datasetPoints
                              .map(
                                (pt) => CircleMarker(
                                  point: pt,
                                  radius: 5,
                                  color: AppTheme.primaryBlue.withOpacity(0.75),
                                  borderColor: Colors.white,
                                  borderStrokeWidth: 1,
                                ),
                              )
                              .toList(),
                        ),
                    ],
                  ),
                ),
                if (_showLegend && _activeLayer != 'none')
                  Positioned(
                    bottom: 24,
                    right: 24,
                    child: Container(
                      width: 250,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: const [
                          BoxShadow(blurRadius: 8, offset: Offset(0, 2)),
                        ],
                        border: Border.all(color: AppTheme.border, width: 2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            labels[_activeLayer]!['name'],
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          _legendGradients[_activeLayer]!,
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                labels[_activeLayer]!['min'],
                                style: const TextStyle(fontSize: 12),
                              ),
                              Text(
                                labels[_activeLayer]!['unit'],
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.primaryBlue,
                                ),
                              ),
                              Text(
                                labels[_activeLayer]!['max'],
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ],
                      ),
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
