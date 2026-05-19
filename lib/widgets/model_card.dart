import 'package:flutter/material.dart';
import '../models/domain_models.dart';
import '../theme/app_theme.dart';

class ModelCard extends StatelessWidget {
  final Model model;
  final VoidCallback onUse;

  const ModelCard({super.key, required this.model, required this.onUse});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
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
                  model.name,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.accentTeal.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.star, size: 12, color: AppTheme.accentTeal),
                    const SizedBox(width: 4),
                    Text(
                      '${(model.performance * 100).round()}%',
                      style: TextStyle(fontSize: 12, color: AppTheme.accentTeal, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.primaryBlue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              model.algorithm,
              style: TextStyle(fontSize: 10, color: AppTheme.primaryBlue, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 12),
          Text('Owner: ${model.trainedOn.owner.name}', style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 4),
          Text('Trained on: ${model.trainedOn.name}', style: const TextStyle(fontSize: 11, color: Colors.grey), maxLines: 1, overflow: TextOverflow.ellipsis),
          const Spacer(),
          Row(
            children: [
              Icon(Icons.analytics, size: 14, color: Colors.grey),
              const SizedBox(width: 4),
              Text('Performance: ${(model.performance * 100).round()}%', style: const TextStyle(fontSize: 11)),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onUse,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 36),
                backgroundColor: AppTheme.accentTeal,
              ),
              child: const Text('Use Model', style: TextStyle(fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }
}