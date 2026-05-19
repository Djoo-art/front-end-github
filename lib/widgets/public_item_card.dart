import 'package:figma_project/theme/app_theme.dart';
import 'package:flutter/material.dart';


class PublicDatasetCard extends StatelessWidget {
  final String name;
  final String type;
  final String owner;
  final int records;
  final String lastModified;

  const PublicDatasetCard({
    super.key,
    required this.name,
    required this.type,
    required this.owner,
    required this.records,
    required this.lastModified,
  });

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
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: type == 'Classification'
                      ? AppTheme.primaryBlue.withOpacity(0.1)
                      : AppTheme.accentTeal.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  type,
                  style: TextStyle(
                    fontSize: 12,
                    color: type == 'Classification'
                        ? AppTheme.primaryBlue
                        : AppTheme.accentTeal,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.person, size: 14, color: Colors.grey),
              const SizedBox(width: 4),
              Text(owner, style: const TextStyle(fontSize: 12)),
              const SizedBox(width: 16),
              Icon(Icons.calendar_today, size: 14, color: Colors.grey),
              const SizedBox(width: 4),
              Text(lastModified, style: const TextStyle(fontSize: 12)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.data_usage, size: 14, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text('$records records', style: const TextStyle(fontSize: 12)),
                ],
              ),
              TextButton(
                onPressed: () {},
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: Size.zero,
                ),
                child: const Text('Import'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class PublicModelCard extends StatelessWidget {
  final String name;
  final int accuracy;
  final String owner;
  final String algorithm;
  final String created;

  const PublicModelCard({
    super.key,
    required this.name,
    required this.accuracy,
    required this.owner,
    required this.algorithm,
    required this.created,
  });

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
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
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
                      '$accuracy%',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.accentTeal,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.person, size: 14, color: Colors.grey),
              const SizedBox(width: 4),
              Text(owner, style: const TextStyle(fontSize: 12)),
              const SizedBox(width: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.muted,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  algorithm,
                  style: TextStyle(
                    fontSize: 10,
                    color: AppTheme.foregroundText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.access_time, size: 14, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(created, style: const TextStyle(fontSize: 12)),
                ],
              ),
              TextButton(
                onPressed: () {},
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: Size.zero,
                ),
                child: const Text('Use Model'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}