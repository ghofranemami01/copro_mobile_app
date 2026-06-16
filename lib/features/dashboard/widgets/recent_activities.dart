import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:flutter/material.dart';

class RecentActivities extends StatelessWidget {
  const RecentActivities({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: 5,
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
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
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _getActivityColor(index).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _getActivityIcon(index),
                  color: _getActivityColor(index),
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _getActivityTitle(index),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _getActivitySubtitle(index),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                _getActivityTime(index),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  IconData _getActivityIcon(int index) {
    switch (index) {
      case 0:
        return Icons.payment;
      case 1:
        return Icons.build;
      case 2:
        return Icons.description;
      case 3:
        return Icons.notifications;
      default:
        return Icons.event;
    }
  }

  Color _getActivityColor(int index) {
    switch (index) {
      case 0:
        return AppColors.success;
      case 1:
        return AppColors.warning;
      case 2:
        return AppColors.info;
      case 3:
        return AppColors.primaryLight;
      default:
        return AppColors.accentBlue;
    }
  }

  String _getActivityTitle(int index) {
    const titles = [
      'Paiement reçu',
      'Travaux programmés',
      'Document ajouté',
      'Nouvelle notification',
      'Assemblée générale',
    ];
    return titles[index % titles.length];
  }

  String _getActivitySubtitle(int index) {
    const subtitles = [
      'Charge du mois de Février',
      'Entretien ascenseur - Bâtiment A',
      'PV de la dernière réunion',
      'Rappel: paiement des charges',
      'Réunion prévue le 15 Mars',
    ];
    return subtitles[index % subtitles.length];
  }

  String _getActivityTime(int index) {
    const times = [
      'Il y a 2h',
      'Il y a 5h',
      'Hier',
      'Hier',
      'Il y a 2 jours',
    ];
    return times[index % times.length];
  }
}
