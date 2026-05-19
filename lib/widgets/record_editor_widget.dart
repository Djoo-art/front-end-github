import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:convert';
import '../models/domain_models.dart';
import '../providers/language_provider.dart';

// ═══════════════════════════════════════════════════════════════
// RECORD EDITOR WIDGET
// ═══════════════════════════════════════════════════════════════

/// Displays and edits a record with JSON view, history, and validation.
class RecordEditorWidget extends StatefulWidget {
  /// Initial record values to edit
  final Map<String, dynamic> initialValues;

  /// Feature validations for each field
  final Map<String, FeatureValidation> featureValidations;

  /// Callback when any value changes
  final void Function(String feature, dynamic value) onValueChanged;

  /// Callback for JSON parsing errors
  final void Function(String error)? onJsonError;

  /// Language provider for translations
  final LanguageProvider lang;

  const RecordEditorWidget({super.key, 
    required this.initialValues,
    required this.featureValidations,
    required this.onValueChanged,
    this.onJsonError,
    required this.lang,
  });

  @override
  State<RecordEditorWidget> createState() => _RecordEditorWidgetState();
}

class _RecordEditorWidgetState extends State<RecordEditorWidget>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late Map<String, dynamic> _currentValues;
  late TextEditingController _jsonController;
  final List<RecordEditSnapshot> _history = [];
  late Map<String, TextEditingController> _fieldControllers;
  late Map<String, String> _validationErrors;

  static const Color _primaryBlue = Color(0xFF0369A1);
  static const Color _lightBlue = Color(0xFFBAE6FD);
  static const Color _backgroundBlue = Color(0xFFF0F9FF);
  static const Color _successGreen = Color(0xFF16A34A);
  static const Color _dangerRed = Color(0xFFDC2626);
  static const Color _textPrimary = Color(0xFF0C4A6E);
  static const Color _textSecondary = Color(0xFF0E7490);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);

    _currentValues = Map<String, dynamic>.from(widget.initialValues);
    _jsonController = TextEditingController(
      text: const JsonEncoder.withIndent('  ').convert(_currentValues),
    );

    _fieldControllers = {};
    _validationErrors = {};

    _initializeControllers();
    _addHistorySnapshot('Initial', _currentValues);
  }

  void _initializeControllers() {
    for (final entry in _currentValues.entries) {
      _fieldControllers[entry.key] = TextEditingController(
        text: entry.value.toString(),
      );
      _validationErrors[entry.key] = '';
    }
  }

  void _addHistorySnapshot(String description, Map<String, dynamic> values) {
    _history.add(
      RecordEditSnapshot(
        timestamp: DateTime.now(),
        values: Map<String, dynamic>.from(values),
        description: description,
      ),
    );
  }

  void _updateValue(String feature, dynamic value) {
    final validation = widget.featureValidations[feature];
    final error = validation?.validate(value) ?? '';

    setState(() {
      _validationErrors[feature] = error;
      if (error.isEmpty) {
        _currentValues[feature] = value;
        widget.onValueChanged(feature, value);
        _syncJsonView();
      }
    });
  }

  void _syncJsonView() {
    _jsonController.text = const JsonEncoder.withIndent(
      '  ',
    ).convert(_currentValues);
  }

  void _syncFromJson() {
    try {
      final decoded = jsonDecode(_jsonController.text);
      if (decoded is! Map<String, dynamic>) {
        throw FormatException('JSON must be an object');
      }

      setState(() {
        _currentValues = Map<String, dynamic>.from(decoded);
        _validationErrors.clear();

        for (final entry in _currentValues.entries) {
          final validation = widget.featureValidations[entry.key];
          final error = validation?.validate(entry.value) ?? '';
          _validationErrors[entry.key] = error;

          if (_fieldControllers[entry.key] != null) {
            _fieldControllers[entry.key]!.text = entry.value.toString();
          }
        }
      });

      widget.onJsonError?.call('');
      _addHistorySnapshot('JSON Import', _currentValues);
    } catch (e) {
      widget.onJsonError?.call(e.toString());
    }
  }

  void _restoreSnapshot(int index) {
    final snapshot = _history[index];
    setState(() {
      _currentValues = Map<String, dynamic>.from(snapshot.values);
      _syncJsonView();
      _fieldControllers.forEach((key, ctrl) {
        if (_currentValues.containsKey(key)) {
          ctrl.text = _currentValues[key].toString();
        }
      });
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Restored: ${snapshot.description}'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _resetToInitial() {
    setState(() {
      _currentValues = Map<String, dynamic>.from(widget.initialValues);
      _syncJsonView();
      _fieldControllers.forEach((key, ctrl) {
        if (_currentValues.containsKey(key)) {
          ctrl.text = _currentValues[key].toString();
        }
      });
      _validationErrors.clear();
    });

    _addHistorySnapshot('Reset to Initial', _currentValues);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _jsonController.dispose();
    for (final ctrl in _fieldControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasValidationErrors = _validationErrors.values.any(
      (e) => e.isNotEmpty,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Row(
          children: [
            const Icon(Icons.edit_note, size: 20, color: _primaryBlue),
            const SizedBox(width: 8),
            Text(
              widget.lang.t('Edit Record', 'Éditer l\'enregistrement'),
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _textPrimary,
              ),
            ),
            const Spacer(),
            if (hasValidationErrors)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _dangerRed.withValues(alpha: 0.3)),
                ),
                child: Flex(
                  direction: Axis.horizontal,
                  children: [
                    Icon(Icons.error_outline, size: 12, color: _dangerRed),
                    const SizedBox(width: 4),
                    Text(
                      widget.lang.t(
                        'Validation errors',
                        'Erreurs de validation',
                      ),
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: _dangerRed,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),

        // Tab Bar
        Container(
          decoration: BoxDecoration(
            color: _backgroundBlue,
            borderRadius: BorderRadius.circular(10),
          ),
          child: TabBar(
            controller: _tabController,
            labelColor: _successGreen,
            unselectedLabelColor: _textSecondary,
            indicator: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _lightBlue),
            ),
            indicatorSize: TabBarIndicatorSize.tab,
            dividerColor: Colors.transparent,
            labelStyle: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            tabs: [
              Tab(text: widget.lang.t('📋 Fields', '📋 Champs')),
              Tab(text: widget.lang.t('{ } JSON', '{ } JSON')),
              Tab(
                text: widget.lang.t(
                  '⏱️ History (${_history.length})',
                  '⏱️ Historique (${_history.length})',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Tab Views
        Container(
          constraints: const BoxConstraints(minHeight: 300),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _lightBlue),
          ),
          child: TabBarView(
            controller: _tabController,
            children: [
              // ── Tab 1: Fields ───────────────────────────
              _buildFieldsTab(),

              // ── Tab 2: JSON ──────────────────────────────
              _buildJsonTab(),

              // ── Tab 3: History ──────────────────────────
              _buildHistoryTab(),
            ],
          ),
        ),

        // Action buttons
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _resetToInitial,
                icon: const Icon(Icons.restore, size: 16),
                label: Text(widget.lang.t('Reset', 'Réinitialiser')),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _primaryBlue,
                  side: const BorderSide(color: _primaryBlue),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        widget.lang.t(
                          'JSON copied to clipboard',
                          'JSON copié dans le presse-papiers',
                        ),
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.content_copy, size: 16),
                label: Text(widget.lang.t('Copy JSON', 'Copier JSON')),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _primaryBlue,
                  side: const BorderSide(color: _primaryBlue),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFieldsTab() {
    final features = _currentValues.keys.toList();
    if (features.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            widget.lang.t('No fields available', 'Aucun champ disponible'),
            style: GoogleFonts.poppins(color: _textSecondary),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(20),
      child: ListView.builder(
        itemCount: features.length,
        itemBuilder: (_, idx) {
          final feature = features[idx];
          final ctrl = _fieldControllers[feature]!;
          final error = _validationErrors[feature] ?? '';
          final validation = widget.featureValidations[feature];

          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      feature,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _textPrimary,
                      ),
                    ),
                    if (validation?.required ?? false)
                      const Text(' *', style: TextStyle(color: _dangerRed)),
                    const Spacer(),
                    if (validation?.unit != null)
                      Text(
                        validation!.unit!,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: _textSecondary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: ctrl,
                  onChanged: (val) => _updateValue(feature, val),
                  decoration: InputDecoration(
                    hintText: feature,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(
                        color: error.isNotEmpty ? _dangerRed : _lightBlue,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(
                        color: error.isNotEmpty ? _dangerRed : _lightBlue,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(
                        color: _primaryBlue,
                        width: 2,
                      ),
                    ),
                    errorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: _dangerRed, width: 2),
                    ),
                    filled: true,
                    fillColor: error.isNotEmpty
                        ? const Color(0xFFFEE2E2)
                        : Colors.white,
                  ),
                ),
                if (error.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline, size: 14, color: _dangerRed),
                        const SizedBox(width: 4),
                        Text(
                          error,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: _dangerRed,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildJsonTab() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.lang.t('Edit as JSON', 'Éditer en JSON'),
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
              ElevatedButton.icon(
                onPressed: _syncFromJson,
                icon: const Icon(Icons.publish, size: 14),
                label: Text(widget.lang.t('Apply', 'Appliquer')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: TextField(
              controller: _jsonController,
              maxLines: null,
              expands: true,
              decoration: InputDecoration(
                hintText: '{\n  "key": "value"\n}',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: _lightBlue),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: _primaryBlue, width: 2),
                ),
                filled: true,
                fillColor: Colors.white,
              ),
              style: GoogleFonts.robotoMono(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryTab() {
    if (_history.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            widget.lang.t('No history', 'Pas d\'historique'),
            style: GoogleFonts.poppins(color: _textSecondary),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(20),
      child: ListView.builder(
        itemCount: _history.length,
        itemBuilder: (_, idx) {
          final snapshot = _history[idx];
          final isLatest = idx == _history.length - 1;
          final isCurrent = MapEquality().equals(
            snapshot.values,
            _currentValues,
          );

          return Column(
            children: [
              Card(
                elevation: isLatest ? 2 : 0,
                child: ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isCurrent
                          ? _successGreen.withValues(alpha: 0.1)
                          : _backgroundBlue,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      isCurrent ? Icons.check_circle : Icons.history,
                      size: 18,
                      color: isCurrent ? _successGreen : _textSecondary,
                    ),
                  ),
                  title: Text(
                    snapshot.description ?? 'Change',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    snapshot.timestamp.toString().split('.')[0],
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: _textSecondary,
                    ),
                  ),
                  trailing: !isCurrent
                      ? IconButton(
                          icon: const Icon(Icons.restore),
                          onPressed: () => _restoreSnapshot(idx),
                          tooltip: widget.lang.t('Restore', 'Restaurer'),
                        )
                      : Icon(Icons.check, color: _successGreen),
                ),
              ),
              if (idx < _history.length - 1) const SizedBox(height: 8),
            ],
          );
        },
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// UTILITY: Equality comparison for maps
// ═══════════════════════════════════════════════════════════════

class MapEquality {
  bool equals(Map a, Map b) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key) || a[key] != b[key]) return false;
    }
    return true;
  }
}
