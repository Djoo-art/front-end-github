import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:excel/excel.dart' hide Border, TextSpan;
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/domain_models.dart';
import '../providers/dataset_provider_uml.dart';
import '../providers/language_provider.dart';
import '../theme/app_theme.dart';

class DatasetManagementPage extends StatefulWidget {
  final void Function(int index)? onNavigate;
  const DatasetManagementPage({super.key, this.onNavigate});

  @override
  State<DatasetManagementPage> createState() => _DatasetManagementPageState();
}

class _DatasetManagementPageState extends State<DatasetManagementPage> {
  late DatasetProviderUML datasetProvider;

  bool _autoDetectTaskType = true;
  String _manualTaskType = 'Classification';
  bool isPublic = false;

  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _urlController = TextEditingController();
  final _previewVerticalScroll = ScrollController();
  final _previewHorizontalScroll = ScrollController();

  bool _isLoading = false;
  bool _isSaving = false;
  bool _isSaved = false;

  List<Map<String, dynamic>> _previewData = []; // First 50 rows for display
  List<Map<String, dynamic>> _allDataRows = []; // ALL rows to send to backend
  int _totalRowCount = 0;
  List<String> _detectedFeatures = []; // ALL columns from file
  Map<String, String> _columnTypes = {};
  String? _errorMessage;
  String? _selectedTargetVariable;

  // Max columns to display in the preview table (UI only)
  static const int _maxDisplayColumns = 50;

  final Set<String> _expandedCards = {};
  final Map<String, String> _pendingTarget = {};
  final Map<String, String> _pendingTaskType = {};

  /// Get columns to display in the UI (limited to 50)
  List<String> get _displayedFeatures {
    return _detectedFeatures.take(_maxDisplayColumns).toList();
  }

  String get _resolvedTaskType {
    if (_autoDetectTaskType && _selectedTargetVariable != null) {
      final raw = _columnTypes[_selectedTargetVariable] ?? 'string';
      return _friendlyType(raw) == 'Numerical'
          ? 'Regression'
          : 'Classification';
    }
    return _manualTaskType;
  }

  bool _warningDismissed = false;

  bool get _showRegressionWarning {
    if (_warningDismissed) return false;
    if (_autoDetectTaskType || _selectedTargetVariable == null) return false;
    final friendly = _friendlyType(
      _columnTypes[_selectedTargetVariable!] ?? 'string',
    );
    final isNum = friendly == 'Numerical';
    if (_manualTaskType == 'Regression' && !isNum) return true;
    if (_manualTaskType == 'Classification' && isNum) return true;
    return false;
  }

  late LanguageProvider _lang;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    datasetProvider = Provider.of<DatasetProviderUML>(context);
    _lang = Provider.of<LanguageProvider>(context);
  }

  @override
  void dispose() {
    _urlController.dispose();
    _nameController.dispose();
    _descController.dispose();
    _previewVerticalScroll.dispose();
    _previewHorizontalScroll.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────
  // FILE HANDLING
  // ─────────────────────────────────────────────

  Future<void> _pickFile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _isSaved = false;
    });
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'xlsx', 'xls', 'json'],
        allowMultiple: false,
        withData: true,
      );
      if (result == null) {
        setState(() => _isLoading = false);
        return;
      }
      final f = result.files.single;
      if (f.bytes != null) {
        await _parseBytes(f.bytes!, f.extension ?? 'csv');
      } else {
        throw Exception('Could not read file data.');
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error picking file: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _importFromUrl() async {
    return showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import from URL'),
        content: TextField(
          controller: _urlController,
          decoration: const InputDecoration(
            labelText: 'File URL',
            hintText: 'https://example.com/data.csv  |  .xlsx  |  .json',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              _urlController.clear();
              Navigator.pop(ctx);
            },
            child: Text(_lang.cancel),
          ),
          ElevatedButton(
            onPressed: () async {
              final url = _urlController.text.trim();
              _urlController.clear();
              Navigator.pop(ctx);
              if (url.isNotEmpty) await _downloadAndParseUrl(url);
            },
            child: const Text('Import'),
          ),
        ],
      ),
    );
  }

  Future<void> _downloadAndParseUrl(String url) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _isSaved = false;
    });
    try {
      final response = await http.get(Uri.parse(url));
      if (!mounted) return;
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      final ext = Uri.parse(url).path.split('.').last.toLowerCase();
      await _parseBytes(response.bodyBytes, ext);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Error downloading: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _parseBytes(Uint8List bytes, String extension) async {
    try {
      List<List<dynamic>> rows = [];
      final ext = extension.toLowerCase();
      if (ext == 'csv') {
        final content = utf8.decode(bytes);
        final rawRows = _parseCsv(content);
        if (rawRows.isEmpty) throw Exception('No data rows found in CSV');
        rows = rawRows.map((r) => List<dynamic>.from(r)).toList();
      } else if (ext == 'json') {
        final content = utf8.decode(bytes);
        final List<dynamic> jsonData = jsonDecode(content);
        if (jsonData.isNotEmpty && jsonData.first is Map) {
          final headers = (jsonData.first as Map).keys.toList();
          rows.add(headers);
          for (var item in jsonData) {
            rows.add(headers.map((h) => item[h]).toList());
          }
        } else {
          throw Exception('JSON must be an array of objects');
        }
      } else if (ext == 'xlsx' || ext == 'xls') {
        final excel = Excel.decodeBytes(bytes);
        if (excel.tables.isEmpty) throw Exception('Excel file has no sheets');
        final sheet = excel.tables[excel.tables.keys.first];
        if (sheet != null) {
          rows = sheet.rows.map((row) {
            return row.map((cell) {
              final v = cell?.value;
              if (v == null) return null;
              // Unwrap typed cell values from excel package v2+
              // ✅ FIX: Always convert to String for type consistency across
              // CSV / JSON / Excel — prevents 'String is not a subtype of int'
              if (v is TextCellValue) return v.value;
              if (v is IntCellValue) return v.value.toString();
              if (v is DoubleCellValue) return v.value.toString();
              if (v is BoolCellValue) return v.value.toString();
              if (v is DateCellValue) {
                return v.asDateTimeLocal().toIso8601String();
              }
              if (v is TimeCellValue) return v.toString();
              return v.toString(); // fallback
            }).toList();
          }).toList();
        }
      } else {
        throw Exception('Unsupported format: $ext');
      }
      if (!mounted) return;
      _processRows(rows);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Error parsing file: $e';
        _isLoading = false;
      });
    }
  }

  // ✅ FIXED: Properly handle null/empty values
  void _processRows(List<List<dynamic>> rows) {
    if (!mounted) return;
    if (rows.isEmpty) {
      setState(() {
        _errorMessage = 'No data found';
        _isLoading = false;
      });
      return;
    }

    // Parse headers
    final raw = rows.first.map((e) => e?.toString() ?? '').toList();
    final headers = List<String>.from(raw);
    for (int i = 0; i < headers.length; i++) {
      if (headers[i].isEmpty) headers[i] = 'column_$i';
    }

    // Ensure unique headers
    final seen = <String>{};
    for (int i = 0; i < headers.length; i++) {
      final base = headers[i];
      int c = 1;
      while (seen.contains(headers[i])) {
        headers[i] = '${base}_$c';
        c++;
      }
      seen.add(headers[i]);
    }

    // ✅ FIX: Convert rows to maps, preserving null for empty cells
    final dataRows = rows.skip(1).map((row) {
      final map = <String, dynamic>{};
      for (int i = 0; i < headers.length; i++) {
        if (i >= row.length) {
          map[headers[i]] = null; // Missing column = null
        } else {
          final val = row[i];
          // Empty string, "null", whitespace → null
          if (val == null ||
              val.toString().trim().isEmpty ||
              val.toString().trim().toLowerCase() == 'null') {
            map[headers[i]] = null;
          } else {
            map[headers[i]] = val; // Keep actual value
          }
        }
      }
      return map;
    }).toList();

    // Convert all rows to strings for type detection
    final allRows = rows
        .skip(1)
        .map((r) => r.map((e) => e?.toString() ?? '').toList())
        .toList();

    final types = _detectColumnTypes(headers, allRows);

    // Deep-copy rows so _previewData and _allDataRows always share
    // the same source — never stale after preprocessing updates.
    final freshRows = dataRows
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
    setState(() {
      _totalRowCount = freshRows.length;
      _allDataRows = freshRows;
      _previewData = freshRows.take(50).toList();
      _detectedFeatures = List<String>.from(headers);
      _columnTypes = Map<String, String>.from(types);
      // Default target = last column (most datasets end with the label column)
      _selectedTargetVariable = headers.isNotEmpty ? headers.last : null;
      _isLoading = false;
      _isSaved = false;
      _isSaving = false;
      _errorMessage = null;
      _warningDismissed = false;
    });
  }

  List<List<String>> _parseCsv(String content) {
    final rows = <List<String>>[];
    for (var line in content.split(RegExp(r'\r?\n'))) {
      line = line.trim();
      if (line.isEmpty) continue;
      final fields = <String>[];
      final buf = StringBuffer();
      bool inQ = false;
      for (int i = 0; i < line.length; i++) {
        final c = line[i];
        if (c == '"' && (i == 0 || line[i - 1] != '\\')) {
          inQ = !inQ;
        } else if (c == ',' && !inQ) {
          fields.add(buf.toString().trim());
          buf.clear();
        } else {
          buf.write(c);
        }
      }
      fields.add(buf.toString().trim());
      rows.add(
        fields.map((f) {
          if (f.startsWith('"') && f.endsWith('"') && f.length >= 2) {
            return f.substring(1, f.length - 1).replaceAll('""', '"');
          }
          return f;
        }).toList(),
      );
    }
    return rows;
  }

  // ✅ FIXED: Skip null/empty values in type detection
  Map<String, String> _detectColumnTypes(
    List<String> headers,
    List<List<String>> dataRows,
  ) {
    final types = <String, String>{};
    for (int i = 0; i < headers.length; i++) {
      bool isInt = true, isDouble = true, isBool = true;
      int nonEmptyCount = 0;

      for (final row in dataRows) {
        if (i >= row.length) continue;
        final v = row[i].trim();

        // ✅ Skip empty/null values in type detection
        if (v.isEmpty || v.toLowerCase() == 'null') continue;

        nonEmptyCount++;
        if (int.tryParse(v) == null) isInt = false;
        if (double.tryParse(v) == null) isDouble = false;
        if (v.toLowerCase() != 'true' && v.toLowerCase() != 'false') {
          isBool = false;
        }
        if (!isInt && !isDouble && !isBool) break;
      }

      // If all values were empty, default to string
      if (nonEmptyCount == 0) {
        types[headers[i]] = 'string';
      } else {
        types[headers[i]] = isInt
            ? 'int'
            : isDouble
            ? 'double'
            : isBool
            ? 'bool'
            : 'string';
      }
    }
    return types;
  }

  // ─────────────────────────────────────────────
  // SAVE
  // ─────────────────────────────────────────────

  Future<void> _saveDataset() async {
    if (_nameController.text.trim().isEmpty) {
      setState(
        () => _errorMessage = 'Please enter a dataset name before saving.',
      );
      return;
    }
    if (_previewData.isEmpty) {
      setState(
        () => _errorMessage = 'No data loaded. Please upload a file first.',
      );
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final dataset = await datasetProvider.uploadDataset(
      name: _nameController.text,
      description: _descController.text,
      taskType: _resolvedTaskType,
      targetVariable: _selectedTargetVariable ?? '',
      features: _detectedFeatures, // Send ALL columns
      columnTypes: _columnTypes,
      rows: _allDataRows, // Send ALL rows, not just preview
      isPublic: isPublic,
    );

    if (!mounted) return;

    if (dataset == null) {
      setState(() {
        _errorMessage = datasetProvider.error ?? 'Upload failed';
        _isSaving = false;
      });
      return;
    }

    setState(() {
      _isSaving = false;
      _isSaved = true;
    });
  }

  void _resetForm() {
    setState(() {
      _previewData = [];
      _allDataRows = [];
      _totalRowCount = 0;
      _detectedFeatures = [];
      _columnTypes = {};
      _selectedTargetVariable = null;
      _nameController.clear();
      _descController.clear();
      isPublic = false;
      _autoDetectTaskType = true;
      _manualTaskType = 'Classification';
      _isSaved = false;
      _isSaving = false;
      _warningDismissed = false;
      _errorMessage = null;
      _expandedCards.clear();
      _pendingTarget.clear();
      _pendingTaskType.clear();
    });
  }

  // ─────────────────────────────────────────────
  // HELPERS
  // ─────────────────────────────────────────────

  String _friendlyType(String raw) {
    switch (raw) {
      case 'int':
      case 'double':
        return 'Numerical';
      case 'bool':
        return 'Boolean';
      default:
        return 'Text';
    }
  }

  Color _typeColor(String friendly) {
    switch (friendly) {
      case 'Numerical':
        return const Color(0xFF0D9488);
      case 'Boolean':
        return const Color(0xFF7C3AED);
      default:
        return const Color(0xFF64748B);
    }
  }

  BoxDecoration _cardDecoration() => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(12),
    border: Border.all(color: AppTheme.border),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withOpacity(0.04),
        blurRadius: 8,
        offset: const Offset(0, 2),
      ),
    ],
  );

  // ─────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final currentDataset = datasetProvider.currentDataset;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _lang.datasetManagement,
            style: GoogleFonts.poppins(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppTheme.foregroundText,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _lang.datasetManagementSub,
            style: GoogleFonts.poppins(
              fontSize: 16,
              color: AppTheme.mutedForeground,
            ),
          ),
          const SizedBox(height: 32),

          // Upload cards
          if (_previewData.isEmpty && !_isLoading) ...[
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => _pickFile(),
                    child: _uploadCard(
                      icon: Icons.cloud_upload_outlined,
                      color: AppTheme.primaryBlue,
                      title: _lang.selectLocalFile,
                      subtitle: 'Browse from your device',
                      formats: const ['CSV', 'Excel', 'JSON'],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: GestureDetector(
                    onTap: _importFromUrl,
                    child: _uploadCard(
                      icon: Icons.link_rounded,
                      color: AppTheme.secondaryCyan,
                      title: _lang.importFromUrl,
                      subtitle: _lang.enterDirectUrl,
                      formats: const ['CSV', 'Excel', 'JSON'],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
          ],

          if (_isLoading) const Center(child: CircularProgressIndicator()),

          if (_errorMessage != null)
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.destructive.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.destructive),
              ),
              child: Row(
                children: [
                  Icon(Icons.error, color: AppTheme.destructive),
                  const SizedBox(width: 12),
                  Expanded(child: Text(_errorMessage!)),
                  IconButton(
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => setState(() => _errorMessage = null),
                  ),
                ],
              ),
            ),

          // Saved banner
          if (_isSaved)
            Container(
              margin: const EdgeInsets.only(bottom: 20),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF86EFAC)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFF22C55E).withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF16A34A),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '✓ "${_nameController.text.trim()}" saved successfully!',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF15803D),
                          ),
                        ),
                        Text(
                          isPublic
                              ? 'Visible in the Community tab of Dataset Library.'
                              : 'Saved as private — visible only to you.',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: const Color(0xFF166534),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _resetForm,
                    icon: const Icon(
                      Icons.add,
                      size: 16,
                      color: Color(0xFF0D9488),
                    ),
                    label: Text(
                      _lang.uploadAnother,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: const Color(0xFF0D9488),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Data cards — remain visible after save
          if (_previewData.isNotEmpty) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 2, child: _buildPreviewTable()),
                const SizedBox(width: 20),
                Expanded(flex: 1, child: _buildConfigForm()),
              ],
            ),
            const SizedBox(height: 20),
            if (!_isSaved) _buildLoadedBanner(),
            if (!_isSaved) const SizedBox(height: 20),
            if (_showRegressionWarning) ...[
              _buildRegressionWarning(),
              const SizedBox(height: 20),
            ],
            _buildTargetVariableCard(),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _buildTaskTypeCard()),
                const SizedBox(width: 20),
                Expanded(child: _buildVariableTypesCard()),
              ],
            ),
            const SizedBox(height: 32),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isSaving ? null : (_isSaved ? () {} : _saveDataset),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isSaved
                      ? const Color(0xFF16A34A)
                      : const Color(0xFF0D9488),
                  disabledBackgroundColor: _isSaved
                      ? const Color(0xFF16A34A)
                      : null,
                  disabledForegroundColor: _isSaved ? Colors.white : null,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _isSaved ? Icons.check_circle : Icons.save_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isSaved ? _lang.saved : _lang.saveDataset,
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 32),
          ],

          // ── EXISTING DATASETS LIST ───────────────────────────────
          if (datasetProvider.isLoadingDatasets)
            const Center(child: CircularProgressIndicator())
          else if (datasetProvider.originalDatasets.isNotEmpty &&
              _previewData.isEmpty) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _lang.yourDatasets,
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${datasetProvider.originalDatasets.length} ${_lang.savedCount}',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: AppTheme.mutedForeground,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: datasetProvider.originalDatasets.length,
              itemBuilder: (ctx, i) {
                final ds = datasetProvider.originalDatasets[i];
                return _buildDatasetCard(ds, currentDataset);
              },
            ),
          ],
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  // EXPANDABLE DATASET CARD
  // ─────────────────────────────────────────────

  Widget _buildDatasetCard(dynamic ds, dynamic currentDataset) {
    final isSelected =
        datasetProvider.selectedOriginalDataset?.id == ds.id ||
        currentDataset?.id == ds.id;
    final isExpanded = _expandedCards.contains(ds.id);
    final hasDetails =
        ds.targetVariable.isNotEmpty ||
        ds.description.isNotEmpty ||
        ds.features.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected
            ? AppTheme.primaryBlue.withOpacity(0.03)
            : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? AppTheme.primaryBlue : AppTheme.border,
        ),
      ),
      child: Column(
        children: [
          // ── Main row ──
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.dataset,
                    color: AppTheme.primaryBlue,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              ds.name,
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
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
                              color: ds.isPublic
                                  ? AppTheme.primaryBlue.withOpacity(0.1)
                                  : AppTheme.accentTeal.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  ds.isPublic
                                      ? Icons.public
                                      : Icons.lock_outline,
                                  size: 10,
                                  color: ds.isPublic
                                      ? AppTheme.primaryBlue
                                      : AppTheme.accentTeal,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  ds.isPublic
                                      ? _lang.publicBadge
                                      : _lang.privateBadge,
                                  style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    color: ds.isPublic
                                        ? AppTheme.primaryBlue
                                        : AppTheme.accentTeal,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${ds.type} · ${ds.features.length} features'
                        '${ds.rowCount > 0 ? ' · ${ds.rowCount} rows' : ''}'
                        ' · ${_formatDate(ds.creationDate)}',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppTheme.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),

                if (hasDetails)
                  IconButton(
                    icon: AnimatedRotation(
                      turns: isExpanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: const Icon(Icons.keyboard_arrow_down, size: 22),
                    ),
                    color: AppTheme.mutedForeground,
                    tooltip: isExpanded ? 'Collapse' : 'Show details',
                    onPressed: () => setState(() {
                      if (isExpanded) {
                        _expandedCards.remove(ds.id);
                        _pendingTarget.remove(ds.id);
                        _pendingTaskType.remove(ds.id);
                      } else {
                        _expandedCards.add(ds.id);
                      }
                    }),
                  ),

                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                    size: 20,
                  ),
                  tooltip: 'Delete dataset',
                  onPressed: () => _confirmDelete(ds.path, ds.id, ds.name),
                ),

                const SizedBox(width: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 80,
                    maxWidth: 120,
                  ),
                  child: OutlinedButton(
                    onPressed: () => datasetProvider.setSelectedOriginalDataset(
                      ds as DatasetOriginal,
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: isSelected
                            ? AppTheme.primaryBlue
                            : AppTheme.border,
                      ),
                      foregroundColor: isSelected
                          ? AppTheme.primaryBlue
                          : AppTheme.foregroundText,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                    child: SizedBox(
                      width: 60,
                      height: 20,
                      child: Text(
                        isSelected ? _lang.selected : _lang.select,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (isExpanded && hasDetails) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (ds.description.isNotEmpty) ...[
                    _detailRow(
                      Icons.description_outlined,
                      _lang.descriptionLabel,
                      ds.description,
                    ),
                    const SizedBox(height: 12),
                  ],

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.task_alt,
                                  size: 13,
                                  color: AppTheme.mutedForeground,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _lang.taskType,
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.mutedForeground,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                _taskTypePill(
                                  label: _lang.t(
                                    'Classification',
                                    'Classification',
                                  ),
                                  icon: Icons.category_outlined,
                                  color: AppTheme.primaryBlue,
                                  selected:
                                      (_pendingTaskType[ds.id] ??
                                              ds.taskType ??
                                              'Classification')
                                          .toLowerCase() ==
                                      'classification',
                                  onTap: () => setState(
                                    () => _pendingTaskType[ds.id] =
                                        'Classification',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _taskTypePill(
                                  label: _lang.t('Regression', 'Régression'),
                                  icon: Icons.show_chart,
                                  color: AppTheme.accentTeal,
                                  selected:
                                      (_pendingTaskType[ds.id] ??
                                              ds.taskType ??
                                              'Classification')
                                          .toLowerCase() ==
                                      'regression',
                                  onTap: () => setState(
                                    () =>
                                        _pendingTaskType[ds.id] = 'Regression',
                                  ),
                                ),
                              ],
                            ),
                            if (_pendingTaskType.containsKey(ds.id) &&
                                (_pendingTaskType[ds.id]?.toLowerCase() !=
                                    (ds.taskType ?? 'classification')
                                        .toLowerCase())) ...[
                              const SizedBox(height: 6),
                              SizedBox(
                                height: 30,
                                child: ElevatedButton(
                                  onPressed: () async {
                                    final newType = _pendingTaskType[ds.id]!;
                                    await datasetProvider.updateDatasetTaskType(
                                      ds,
                                      newType,
                                    );
                                    setState(
                                      () => _pendingTaskType.remove(ds.id),
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.primaryBlue,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    textStyle: GoogleFonts.poppins(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                  child: Text(_lang.t('Apply', 'Appliquer')),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      if (ds.features.isNotEmpty)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.track_changes_rounded,
                                    size: 13,
                                    color: AppTheme.mutedForeground,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _lang.targetVariableLabel,
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.mutedForeground,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Container(
                                height: 36,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: AppTheme.primaryBlue.withOpacity(
                                      0.4,
                                    ),
                                  ),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: _getValidDropdownValue(
                                      ds.id,
                                      ds.targetVariable,
                                      ds.features,
                                    ),
                                    isExpanded: true,
                                    isDense: true,
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      color: AppTheme.foregroundText,
                                    ),
                                    icon: Icon(
                                      Icons.unfold_more_rounded,
                                      size: 16,
                                      color: AppTheme.primaryBlue,
                                    ),
                                    items: List<String>.from(ds.features)
                                        .map<DropdownMenuItem<String>>(
                                          (f) => DropdownMenuItem<String>(
                                            value: f,
                                            child: Text(
                                              f,
                                              style: GoogleFonts.poppins(
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (newTarget) {
                                      if (newTarget == null) return;
                                      setState(
                                        () => _pendingTarget[ds.id] = newTarget,
                                      );
                                    },
                                  ),
                                ),
                              ),
                              if (_pendingTarget.containsKey(ds.id) &&
                                  _pendingTarget[ds.id] !=
                                      ds.targetVariable) ...[
                                const SizedBox(height: 6),
                                SizedBox(
                                  height: 30,
                                  child: ElevatedButton(
                                    onPressed: () async {
                                      final newTarget = _pendingTarget[ds.id]!;
                                      // Find the actual dataset from the provider
                                      final actualDataset = datasetProvider
                                          .originalDatasets
                                          .firstWhere(
                                            (d) => d.id == ds.id,
                                            orElse: () => ds as DatasetOriginal,
                                          );

                                      await datasetProvider
                                          .updateDatasetTargetVariable(
                                            actualDataset,
                                            newTarget,
                                          );
                                      setState(
                                        () => _pendingTarget.remove(ds.id),
                                      );
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.primaryBlue,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      textStyle: GoogleFonts.poppins(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                    child: const Text('Apply'),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (widget.onNavigate != null) ...[
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              datasetProvider.setSelectedOriginalDataset(
                                ds as DatasetOriginal,
                              );
                              widget.onNavigate!(3);
                            },
                            icon: const Icon(Icons.tune_rounded, size: 16),
                            label: Text(
                              _lang.useForPreprocessing,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.accentTeal,
                              side: BorderSide(
                                color: AppTheme.accentTeal.withOpacity(0.6),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              datasetProvider.setSelectedOriginalDataset(
                                ds as DatasetOriginal,
                              );
                              widget.onNavigate!(4);
                            },
                            icon: const Icon(Icons.model_training, size: 16),
                            label: Text(
                              _lang.t(
                                'Use for Training',
                                "Utiliser pour l'entraînement",
                              ),
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.primaryBlue,
                              side: BorderSide(
                                color: AppTheme.primaryBlue.withOpacity(0.5),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              datasetProvider.setSelectedOriginalDataset(
                                ds as DatasetOriginal,
                              );
                              widget.onNavigate!(6);
                            },
                            icon: const Icon(
                              Icons.psychology_outlined,
                              size: 16,
                            ),
                            label: Text(
                              _lang.useForExplainability,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.accentTeal,
                              side: BorderSide(
                                color: AppTheme.accentTeal.withOpacity(0.5),
                              ),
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

                  Text(
                    'Variables (${ds.features.length})',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.mutedForeground,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: ds.features.map<Widget>((f) {
                      final isTarget = f == ds.targetVariable;
                      final rawType = ds.columnTypes[f] ?? 'string';
                      final friendly = _friendlyType(rawType);
                      final tc = _typeColor(friendly);
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isTarget
                              ? AppTheme.primaryBlue
                              : tc.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isTarget
                                ? AppTheme.primaryBlue
                                : tc.withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isTarget) ...[
                              const Icon(
                                Icons.adjust_rounded,
                                size: 11,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                            ],
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 120),
                              child: Text(
                                f,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: isTarget
                                      ? Colors.white
                                      : AppTheme.foregroundText,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              friendly,
                              style: GoogleFonts.poppins(
                                fontSize: 9,
                                color: isTarget ? Colors.white70 : tc,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 13, color: AppTheme.mutedForeground),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.mutedForeground,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: AppTheme.foregroundText,
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime dt) => '${dt.day}/${dt.month}/${dt.year}';

  Future<void> _confirmDelete(String docId, String localId, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_lang.deleteDataset),
        content: Text(
          '${_lang.deleteConfirm} "$name"? ${_lang.cannotBeUndone}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_lang.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.destructive,
            ),
            child: Text(
              _lang.delete,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await datasetProvider.deleteDataset(docId);
      if (mounted && datasetProvider.error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(datasetProvider.error ?? 'Error')),
        );
      }
    }
  }

  // ─────────────────────────────────────────────
  // CARD WIDGETS
  // ─────────────────────────────────────────────

  Widget _buildPreviewTable() {
    const double colWidth = 140.0;
    final double tableMinWidth =
        _displayedFeatures.length * (colWidth + 20) + 20;

    return Container(
      height: 420,
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        _lang.dataPreview,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (_isSaved) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF22C55E).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle,
                                size: 12,
                                color: Color(0xFF16A34A),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Saved',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF16A34A),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    _detectedFeatures.length > _maxDisplayColumns
                        ? '$_totalRowCount rows · ${_displayedFeatures.length}/${_detectedFeatures.length} variables (showing first 50)'
                        : '$_totalRowCount rows · ${_detectedFeatures.length} variables',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppTheme.mutedForeground,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                tooltip: 'Clear and upload new file',
                onPressed: _resetForm,
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 8),

          Expanded(
            child: Scrollbar(
              controller: _previewVerticalScroll,
              thumbVisibility: true,
              child: Scrollbar(
                controller: _previewHorizontalScroll,
                thumbVisibility: true,
                notificationPredicate: (n) => n.depth == 1,
                child: SingleChildScrollView(
                  controller: _previewVerticalScroll,
                  scrollDirection: Axis.vertical,
                  child: SingleChildScrollView(
                    controller: _previewHorizontalScroll,
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minWidth: tableMinWidth),
                      child: DataTable(
                        headingRowHeight: 40,
                        dataRowMinHeight: 36,
                        dataRowMaxHeight: 36,
                        columnSpacing: 20,
                        columns: _displayedFeatures.map((f) {
                          final friendly = _friendlyType(
                            _columnTypes[f] ?? 'string',
                          );
                          return DataColumn(
                            label: SizedBox(
                              width: colWidth,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Expanded(
                                    child: Text(
                                      f,
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _typeColor(
                                        friendly,
                                      ).withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      friendly,
                                      style: GoogleFonts.poppins(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w600,
                                        color: _typeColor(friendly),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                        rows: _previewData.map((row) {
                          return DataRow(
                            cells: _displayedFeatures
                                .map(
                                  (f) => DataCell(
                                    SizedBox(
                                      width: colWidth,
                                      child: Text(
                                        row[f]?.toString() ?? '',
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          color: row[f] == null
                                              ? Colors.grey.shade400
                                              : Colors.black,
                                          fontStyle: row[f] == null
                                              ? FontStyle.italic
                                              : FontStyle.normal,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadedBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF86EFAC)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFF22C55E).withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_box_rounded,
              color: Color(0xFF16A34A),
              size: 26,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _lang.datasetLoadedTitle,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF15803D),
                  ),
                ),
                const SizedBox(height: 2),
                RichText(
                  text: TextSpan(
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: const Color(0xFF166534),
                    ),
                    children: [
                      TextSpan(
                        text: '${_detectedFeatures.length} ',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: const Color(0xFF15803D),
                        ),
                      ),
                      const TextSpan(text: 'variables across '),
                      TextSpan(
                        text: '$_totalRowCount ',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: const Color(0xFF15803D),
                        ),
                      ),
                      const TextSpan(text: 'rows detected.'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRegressionWarning() {
    final friendly = _friendlyType(
      _columnTypes[_selectedTargetVariable!] ?? 'string',
    );
    final isNum = friendly == 'Numerical';
    final title = isNum
        ? 'Classification requires a categorical target'
        : 'Regression requires a numerical target';
    final body = isNum
        ? '"$_selectedTargetVariable" is Numerical — consider Regression.'
        : '"$_selectedTargetVariable" is $friendly — consider Classification.';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.warning_amber_rounded,
              color: Color(0xFFDC2626),
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFDC2626),
                  ),
                ),
                Text(
                  body,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: const Color(0xFF9F1239),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // ── Dismiss button ──────────────────────────────────
          GestureDetector(
            onTap: () => setState(() => _warningDismissed = true),
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.close_rounded,
                size: 16,
                color: Color(0xFFDC2626),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Helper function to ensure dropdown value is valid and in the features list
  String _getValidDropdownValue(
    String datasetId,
    String currentTarget,
    List<String> features,
  ) {
    // If there's a pending change, use that
    if (_pendingTarget.containsKey(datasetId)) {
      return _pendingTarget[datasetId]!;
    }

    // If current target is valid, use it
    if (currentTarget.isNotEmpty && features.contains(currentTarget)) {
      return currentTarget;
    }

    // Otherwise, use the first feature
    if (features.isNotEmpty) {
      return features.first;
    }

    // Fallback (shouldn't happen if dropdown is only shown when features exist)
    return '';
  }

  Widget _buildTargetVariableCard() {
    final selected = _selectedTargetVariable;
    final selectedFriendly = selected != null
        ? _friendlyType(_columnTypes[selected] ?? 'string')
        : '';
    final selectedColor = selected != null
        ? _typeColor(selectedFriendly)
        : Colors.transparent;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFEEFBFB), Color(0xFFF0F9FF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFB2DFDB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.track_changes_rounded,
                color: Color(0xFF0D9488),
                size: 22,
              ),
              const SizedBox(width: 10),
              Text(
                _lang.targetVariableTitle,
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F4C5C),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 32),
            child: Text(
              _lang.targetVariableSub,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: const Color(0xFF0D9488),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            _lang.targetVariableLabel,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFB2DFDB)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedTargetVariable,
                isExpanded: true,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Color(0xFF0D9488),
                ),
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: const Color(0xFF1E293B),
                ),
                items: _detectedFeatures.map((f) {
                  final friendly = _friendlyType(_columnTypes[f] ?? 'string');
                  final fc = _typeColor(friendly);
                  return DropdownMenuItem<String>(
                    value: f,
                    child: Row(
                      children: [
                        Text(
                          f,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            color: const Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: fc.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            friendly,
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: fc,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (v) => setState(() => _selectedTargetVariable = v),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (selected != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFB2DFDB)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _lang.selectedTarget,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        selected[0].toUpperCase() + selected.substring(1),
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0D9488),
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _lang.detectedType,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: selectedColor,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          selectedFriendly,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTaskTypeCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _lang.taskType,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF0F4C5C),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _lang.taskTypeSub,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: const Color(0xFF0D9488),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFEEFBFB),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFB2DFDB)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _lang.autoDetect,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF0F4C5C),
                        ),
                      ),
                      Text(
                        _lang.autoDetectSub,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: const Color(0xFF0D9488),
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _autoDetectTaskType,
                  onChanged: (v) => setState(() => _autoDetectTaskType = v),
                  activeThumbColor: const Color(0xFF0D9488),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            _lang.manualSelection,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 12),
          _taskTypeTile(
            label: 'Classification',
            subtitle: 'Species identification, presence/absence',
            isSelected: _resolvedTaskType == 'Classification',
            onTap: _autoDetectTaskType
                ? null
                : () => setState(() {
                    _manualTaskType = 'Classification';
                    _warningDismissed = false;
                  }),
            dimmed: _autoDetectTaskType,
          ),
          const SizedBox(height: 10),
          _taskTypeTile(
            label: 'Regression',
            subtitle: 'Abundance prediction, diversity indices',
            isSelected: _resolvedTaskType == 'Regression',
            onTap: _autoDetectTaskType
                ? null
                : () => setState(() {
                    _manualTaskType = 'Regression';
                    _warningDismissed = false;
                  }),
            dimmed: _autoDetectTaskType,
          ),
          if (_autoDetectTaskType && _selectedTargetVariable != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF0D9488).withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 16,
                    color: Color(0xFF0D9488),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Auto-detected: $_resolvedTaskType based on "$_selectedTargetVariable" type',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: const Color(0xFF0D9488),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_showRegressionWarning) ...[
            const SizedBox(height: 14),
            _buildRegressionWarning(),
          ],
        ],
      ),
    );
  }

  Widget _taskTypeTile({
    required String label,
    required String subtitle,
    required bool isSelected,
    required VoidCallback? onTap,
    required bool dimmed,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: dimmed && !isSelected
              ? Colors.grey.shade50
              : isSelected
              ? const Color(0xFF0D9488).withOpacity(0.05)
              : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF0D9488)
                : const Color(0xFFCBD5E1),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: dimmed && !isSelected
                          ? const Color(0xFF94A3B8)
                          : const Color(0xFF0F4C5C),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: dimmed && !isSelected
                          ? const Color(0xFFCBD5E1)
                          : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle_outline_rounded,
                color: Color(0xFF0D9488),
                size: 22,
              ),
          ],
        ),
      ),
    );
  }

  Widget _taskTypePill({
    required String label,
    required IconData icon,
    required Color color,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? color.withOpacity(0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? color : AppTheme.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: selected ? color : AppTheme.mutedForeground,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: selected ? color : AppTheme.mutedForeground,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVariableTypesCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _lang.variableTypes,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF0F4C5C),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _lang.variableTypesSub,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: const Color(0xFF0D9488),
            ),
          ),
          const SizedBox(height: 16),
          ..._detectedFeatures.map((f) {
            final isTarget = f == _selectedTargetVariable;
            final friendly = _friendlyType(_columnTypes[f] ?? 'string');
            final tc = _typeColor(friendly);
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: isTarget
                    ? AppTheme.primaryBlue
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: isTarget
                    ? null
                    : Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Icon(
                    isTarget
                        ? Icons.adjust_rounded
                        : Icons.check_circle_outline_rounded,
                    size: 18,
                    color: isTarget ? Colors.white : const Color(0xFF0D9488),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            f,
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: isTarget
                                  ? Colors.white
                                  : const Color(0xFF1E293B),
                            ),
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
                              color: Colors.white.withOpacity(0.25),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _lang.target,
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isTarget ? Colors.white : tc.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(12),
                      border: isTarget
                          ? null
                          : Border.all(color: tc.withOpacity(0.3)),
                    ),
                    child: Text(
                      friendly,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isTarget ? AppTheme.primaryBlue : tc,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildConfigForm() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _lang.configuration,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _nameController,
            enabled: !_isSaved,
            style: GoogleFonts.poppins(fontSize: 14),
            decoration: InputDecoration(
              labelText: _lang.datasetName,
              hintText: _lang.datasetNameHint,
              suffixIcon: _isSaved
                  ? const Icon(Icons.lock_outline, size: 16, color: Colors.grey)
                  : null,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _descController,
            enabled: !_isSaved,
            maxLines: 3,
            style: GoogleFonts.poppins(fontSize: 14),
            decoration: InputDecoration(
              labelText: _lang.descriptionLabel,
              hintText: _lang.descriptionHint,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_lang.makePublic, style: GoogleFonts.poppins()),
                  Text(
                    _lang.visibleCommunity,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: AppTheme.mutedForeground,
                    ),
                  ),
                ],
              ),
              Switch(
                value: isPublic,
                onChanged: _isSaved
                    ? null
                    : (v) => setState(() => isPublic = v),
                activeThumbColor: AppTheme.accentTeal,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _uploadCard({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    List<String> formats = const [],
  }) {
    return Container(
      height: 210,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: color.withOpacity(0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.35), width: 2),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 32, color: color),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF0F4C5C),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppTheme.mutedForeground,
            ),
          ),
          if (formats.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: formats.map((fmt) {
                final fmtColor = fmt == 'CSV'
                    ? const Color(0xFF16A34A)
                    : fmt == 'Excel'
                    ? const Color(0xFF1D6F42)
                    : const Color(0xFFF59E0B);
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: fmtColor.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: fmtColor.withOpacity(0.35)),
                  ),
                  child: Text(
                    fmt,
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: fmtColor,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}
