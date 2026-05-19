import 'package:flutter/material.dart';
import '../models/domain_models.dart';
import '../theme/app_theme.dart';

class DatasetCard extends StatelessWidget {
  final Dataset dataset;
  final VoidCallback onImport;
  final bool isSelected;
  final String? buttonLabel;

  const DatasetCard({
    super.key,
    required this.dataset,
    required this.onImport,
    this.isSelected = false,
    this.buttonLabel,
  });

  @override
  Widget build(BuildContext context) {
    final bool isOriginal = dataset is DatasetOriginal;
    final bool isPreprocessed = dataset is DatasetPreprocesed;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isSelected
            ? AppTheme.primaryBlue.withOpacity(0.03)
            : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isSelected ? AppTheme.primaryBlue : AppTheme.border,
          width: isSelected ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  dataset.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isOriginal
                      ? AppTheme.primaryBlue.withOpacity(0.1)
                      : AppTheme.accentTeal.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isOriginal ? 'Original' : 'Preprocessed',
                  style: TextStyle(
                    fontSize: 10,
                    color: isOriginal
                        ? AppTheme.primaryBlue
                        : AppTheme.accentTeal,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Owner: ${dataset.owner.name}',
            style: const TextStyle(fontSize: 12),
          ),
          Text('Type: ${dataset.type}', style: const TextStyle(fontSize: 12)),
          if (isOriginal)
            Text(
              'Created: ${(dataset as DatasetOriginal).creationDate.toLocal()}'
                  .split(' ')[0],
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          if (isPreprocessed)
            Text(
              'Preprocessed: ${(dataset as DatasetPreprocesed).preprocessingDate.toLocal()}'
                  .split(' ')[0],
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          const Spacer(),
          Wrap(
            spacing: 4,
            children: dataset.features
                .take(3)
                .map(
                  (f) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.muted,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      f,
                      style: TextStyle(
                        fontSize: 9,
                        color: AppTheme.foregroundText,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          if (dataset.features.length > 3)
            Text(
              '+${dataset.features.length - 3} more',
              style: const TextStyle(fontSize: 9),
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: onImport,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 36),
                side: BorderSide(
                  color: isSelected ? AppTheme.primaryBlue : AppTheme.border,
                ),
                foregroundColor: isSelected
                    ? AppTheme.primaryBlue
                    : AppTheme.foregroundText,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
              ),
              child: Text(
                isSelected ? 'Selected' : (buttonLabel ?? 'Select'),
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
