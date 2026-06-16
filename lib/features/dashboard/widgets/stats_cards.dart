// lib/features/dashboard/widgets/stats_cards.dart
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:flutter/material.dart';

class StatsCards extends StatelessWidget {
  final String residence;
  final String location;
  final String details;

  const StatsCards({
    super.key,
    required this.residence,
    required this.location,
    required this.details,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 500;

    if (isSmallScreen) {
      return Column(
        children: [
          _buildStatCard(
            icon: Icons.apartment,
            value: residence,
            label: 'Résidence',
            color: AppColors.primaryDark,
          ),
          const SizedBox(height: 12),
          _buildStatCard(
            icon: Icons.location_on,
            value: location,
            label: 'Localisation',
            color: AppColors.accentBlue,
          ),
          const SizedBox(height: 12),
          _buildStatCard(
            icon: Icons.info,
            value: details,
            label: 'Détails',
            color: AppColors.primaryLight,
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            icon: Icons.apartment,
            value: residence.isNotEmpty ? residence : 'Non défini',
            label: 'Résidence',
            color: AppColors.primaryDark,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            icon: Icons.location_on,
            value: location,
            label: 'Localisation',
            color: AppColors.accentBlue,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            icon: Icons.info,
            value: details,
            label: 'Détails',
            color: AppColors.primaryLight,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
