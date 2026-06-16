import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class ActivityLogPage extends StatefulWidget {
  final String userId;

  const ActivityLogPage({super.key, required this.userId});

  @override
  State<ActivityLogPage> createState() => _ActivityLogPageState();
}

class _ActivityLogPageState extends State<ActivityLogPage> {
  final _firestoreService = FirestoreService();
  List<Map<String, dynamic>> _activities = [];
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _loadActivities();
  }

  Future<void> _loadActivities() async {
    try {
      final activities =
          await _firestoreService.getUserActivities(widget.userId);
      setState(() {
        _activities = activities;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  String _formatDate(dynamic timestamp) {
    if (timestamp == null) return '';

    if (timestamp is Timestamp) {
      final date = timestamp.toDate();
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inMinutes < 1) {
        return 'À l\'instant';
      } else if (difference.inHours < 1) {
        return 'Il y a ${difference.inMinutes} min';
      } else if (difference.inDays < 1) {
        return 'Il y a ${difference.inHours} h';
      } else if (difference.inDays == 1) {
        return 'Hier';
      } else {
        return '${date.day}/${date.month}/${date.year}';
      }
    }
    return '';
  }

  IconData _getActivityIcon(String action) {
    switch (action) {
      case 'login':
        return Icons.login;
      case 'logout':
        return Icons.logout;
      case 'profile_updated':
        return Icons.person;
      case 'settings_update':
        return Icons.settings;
      case 'security_update':
        return Icons.security;
      case 'theme_update':
        return Icons.palette;
      case 'payment':
        return Icons.payment;
      default:
        return Icons.history;
    }
  }

  Color _getActivityColor(String action) {
    switch (action) {
      case 'login':
        return AppColors.success;
      case 'logout':
        return AppColors.error;
      case 'profile_updated':
        return AppColors.primaryDark;
      case 'settings_update':
        return AppColors.accentBlue;
      case 'security_update':
        return AppColors.warning;
      case 'theme_update':
        return AppColors.primaryLight;
      case 'payment':
        return AppColors.success;
      default:
        return AppColors.textSecondary;
    }
  }

  String _getActivityDescription(String action) {
    switch (action) {
      case 'login':
        return 'Connexion à l\'application';
      case 'logout':
        return 'Déconnexion';
      case 'profile_updated':
        return 'Mise à jour du profil';
      case 'settings_update':
        return 'Modification des paramètres';
      case 'security_update':
        return 'Modification de la sécurité';
      case 'theme_update':
        return 'Changement de thème';
      case 'payment':
        return 'Paiement effectué';
      default:
        return action;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const LoadingScreen(message: 'Chargement de l\'historique...');
    }

    if (_hasError) {
      return ErrorScreen(
        message: 'Erreur de chargement',
        onRetry: _loadActivities,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        title: 'Historique des activités',
      ),
      body: _activities.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.history_outlined,
                    size: 80,
                    color: AppColors.textSecondary.withOpacity(0.3),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Aucune activité',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Votre historique d\'activité apparaîtra ici',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _activities.length,
              itemBuilder: (context, index) {
                final activity = _activities[index];
                final action = activity['action'] as String? ?? '';
                final timestamp = activity['timestamp'];

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _getActivityColor(action).withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _getActivityIcon(action),
                        color: _getActivityColor(action),
                        size: 20,
                      ),
                    ),
                    title: Text(
                      _getActivityDescription(action),
                      style: const TextStyle(
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      _formatDate(timestamp),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
