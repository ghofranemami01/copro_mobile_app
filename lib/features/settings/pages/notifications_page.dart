import 'package:copro_mobile_app/data/models/settings_model.dart';
import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/core/services/push_notifications_service.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class NotificationsPage extends StatefulWidget {
  final String userId;

  const NotificationsPage({super.key, required this.userId});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final _firestoreService = FirestoreService();
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = true;
  bool _hasError = false;
  SettingsModel? _settingsModel;
  bool _soundEnabled = true;
  bool _vibrationEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    try {
      final notifications =
          await _firestoreService.getUserNotifications(widget.userId);
      final settings = await _firestoreService.getUserSettings(widget.userId);
      setState(() {
        _notifications = notifications;
        _settingsModel = settings;
        final prefs = settings?.notificationPreferences;
        _soundEnabled = prefs == null ? true : (prefs['sound'] ?? true);
        _vibrationEnabled = prefs == null ? true : (prefs['vibration'] ?? true);
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  Future<void> _updatePref({required String key, required bool value}) async {
    try {
      final current = _settingsModel?.notificationPreferences ?? {};
      final updated = Map<String, dynamic>.from(current);
      updated[key] = value;
      await _firestoreService.updateUserSettings(widget.userId, {
        'notificationPreferences': updated,
      });
      final settings = await _firestoreService.getUserSettings(widget.userId);
      setState(() {
        _settingsModel = settings;
        final prefs = settings?.notificationPreferences;
        _soundEnabled = prefs == null ? true : (prefs['sound'] ?? true);
        _vibrationEnabled = prefs == null ? true : (prefs['vibration'] ?? true);
      });
      // Update Android channel to reflect preferences (so background system notifications respect them)
      try {
        await PushNotificationsService().updateChannelSettings(
          playSound: _soundEnabled,
          enableVibration: _vibrationEnabled,
        );
      } catch (e) {
        if (kDebugMode) debugPrint('Impossible de mettre à jour le canal: $e');
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Erreur mise à jour préférences: $e');
    }
  }

  Future<void> _markAsRead(String notificationId) async {
    await _firestoreService.markNotificationAsRead(
        widget.userId, notificationId);
    setState(() {
      final index = _notifications.indexWhere((n) => n['id'] == notificationId);
      if (index != -1) {
        _notifications[index]['read'] = true;
      }
    });
  }

  Future<void> _markAllAsRead() async {
    await _firestoreService.markAllNotificationsAsRead(widget.userId);
    setState(() {
      for (var notification in _notifications) {
        notification['read'] = true;
      }
    });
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const LoadingScreen(message: 'Chargement des notifications...');
    }

    if (_hasError) {
      return ErrorScreen(
        message: 'Erreur de chargement',
        onRetry: _loadNotifications,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        title: 'Notifications',
        actions: [
          if (_notifications.any((n) => !(n['read'] ?? false)))
            TextButton(
              onPressed: _markAllAsRead,
              child: const Text(
                'Tout marquer',
                style: TextStyle(color: Colors.white),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Son des notifications'),
                  value: _soundEnabled,
                  onChanged: (v) => _updatePref(key: 'sound', value: v),
                ),
                SwitchListTile(
                  title: const Text('Vibration'),
                  value: _vibrationEnabled,
                  onChanged: (v) => _updatePref(key: 'vibration', value: v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (_notifications.isEmpty)
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.notifications_none_outlined,
                    size: 80,
                    color: AppColors.textSecondary.withOpacity(0.3),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Aucune notification',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Vous n\'avez pas encore de notifications',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            )
          else
            ..._notifications.map((notification) {
              final isRead = notification['read'] ?? false;
              return GestureDetector(
                onTap: () {
                  if (!isRead) {
                    _markAsRead(notification['id']);
                  }
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: isRead
                        ? Colors.white
                        : AppColors.primaryLight.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isRead
                          ? AppColors.divider
                          : AppColors.primaryLight.withOpacity(0.2),
                    ),
                  ),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _getNotificationColor(notification['type'])
                            .withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _getNotificationIcon(notification['type']),
                        color: _getNotificationColor(notification['type']),
                        size: 20,
                      ),
                    ),
                    title: Text(
                      notification['title'] ?? 'Notification',
                      style: TextStyle(
                        fontWeight:
                            isRead ? FontWeight.normal : FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Text(
                          notification['body'] ?? '',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatDate(notification['timestamp']),
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    trailing: isRead
                        ? null
                        : Container(
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(
                              color: AppColors.primaryDark,
                              shape: BoxShape.circle,
                            ),
                          ),
                  ),
                ),
              );
            }).toList(),
        ],
      ),
    );
  }

  IconData _getNotificationIcon(String? type) {
    switch (type) {
      case 'payment':
        return Icons.payment;
      case 'work':
        return Icons.build;
      case 'message':
        return Icons.message;
      case 'alert':
        return Icons.warning;
      default:
        return Icons.notifications;
    }
  }

  Color _getNotificationColor(String? type) {
    switch (type) {
      case 'payment':
        return AppColors.success;
      case 'work':
        return AppColors.warning;
      case 'message':
        return AppColors.accentBlue;
      case 'alert':
        return AppColors.error;
      default:
        return AppColors.primaryDark;
    }
  }
}
