import 'package:flutter/material.dart';
import '../models/domain_models.dart';

class PreprocessingProvider extends ChangeNotifier {
  final List<PreprocessingStep> _availableSteps = [
    // Missing value methods
    PreprocessingStep(
      id: '1',
      method: 'Simple Imputation',
      parameters: {'method': 'Simple Imputation'},
      order: 1,
    ),
    PreprocessingStep(
      id: '2',
      method: 'KNN Imputation',
      parameters: {'method': 'KNN Imputation'},
      order: 1,
    ),
    PreprocessingStep(
      id: '3',
      method: 'Median',
      parameters: {'method': 'Median'},
      order: 1,
    ),
    PreprocessingStep(
      id: '4',
      method: 'Mean',
      parameters: {'method': 'Mean'},
      order: 1,
    ),
    PreprocessingStep(
      id: '5',
      method: 'Drop Rows',
      parameters: {'method': 'Drop Rows'},
      order: 1,
    ),
    // Outlier detection methods
    PreprocessingStep(
      id: '6',
      method: 'Outlier Detection',
      parameters: {'method': 'IQR'},
      order: 2,
    ),
    PreprocessingStep(
      id: '7',
      method: 'Outlier Detection',
      parameters: {'method': 'Z-Score'},
      order: 2,
    ),
    PreprocessingStep(
      id: '8',
      method: 'Outlier Detection',
      parameters: {'method': 'Isolation Forest'},
      order: 2,
    ),
    // Normalization methods
    PreprocessingStep(
      id: '9',
      method: 'Min-Max Scaling',
      parameters: {'method': 'Min-Max Scaling'},
      order: 3,
    ),
    PreprocessingStep(
      id: '10',
      method: 'Standard Scaling (Z-score)',
      parameters: {'method': 'Standard Scaling (Z-score)'},
      order: 3,
    ),
    PreprocessingStep(
      id: '11',
      method: 'Robust Scaling',
      parameters: {'method': 'Robust Scaling'},
      order: 3,
    ),
    PreprocessingStep(
      id: '12',
      method: 'Max Abs Scaling',
      parameters: {'method': 'Max Abs Scaling'},
      order: 3,
    ),
    PreprocessingStep(
      id: '13',
      method: 'L2 Normalization',
      parameters: {'method': 'L2 Normalization'},
      order: 3,
    ),
    PreprocessingStep(
      id: '14',
      method: 'Quantile Transformation',
      parameters: {'method': 'Quantile Transformation'},
      order: 3,
    ),
    PreprocessingStep(
      id: '15',
      method: 'Power Transformation',
      parameters: {'method': 'Power Transformation'},
      order: 3,
    ),
    // Encoding methods
    PreprocessingStep(
      id: '16',
      method: 'One-Hot Encoding',
      parameters: {'method': 'One-Hot Encoding'},
      order: 4,
    ),
    PreprocessingStep(
      id: '17',
      method: 'Label Encoding',
      parameters: {'method': 'Label Encoding'},
      order: 4,
    ),
    PreprocessingStep(
      id: '18',
      method: 'Frequency Encoding',
      parameters: {'method': 'Frequency Encoding'},
      order: 4,
    ),
    PreprocessingStep(
      id: '19',
      method: 'Ordinal Encoding',
      parameters: {'method': 'Ordinal Encoding'},
      order: 4,
    ),
    PreprocessingStep(
      id: '20',
      method: 'Target Encoding',
      parameters: {'method': 'Target Encoding'},
      order: 4,
    ),
    PreprocessingStep(
      id: '21',
      method: 'Binary Encoding',
      parameters: {'method': 'Binary Encoding'},
      order: 4,
    ),
    // FIX: these two methods exist in the Python engine but were missing
    // from the Flutter provider — users could not select them from the UI.
    PreprocessingStep(
      id: '22',
      method: 'Feature Hashing',
      parameters: {'method': 'Feature Hashing'},
      order: 4,
    ),
    PreprocessingStep(
      id: '23',
      method: 'CatBoost Encoding',
      parameters: {'method': 'CatBoost Encoding'},
      order: 4,
    ),
  ];

  List<PreprocessingStep> get availableSteps => _availableSteps;

List<PreprocessingStep> createPipeline(List<String> stepIds) {
    return _availableSteps.where((s) => stepIds.contains(s.id)).toList();
}
}
