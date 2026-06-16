// notifications_page.dart - Version avec NotificationService direct (sans Provider)

import 'package:flutter/material.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/features/notifications/services/notification_service.dart';
import 'package:copro_mobile_app/features/notifications/widgets/notification_card.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, required String userId});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late final NotificationService _service;
  String? _userId;
  static const int _historyLimit = 200;

  @override
  void initState() {
    super.initState();
    _service = NotificationService();
    _loadUserId();
  }

  Future<void> _loadUserId() async {
    final userId = AuthService().currentUser?.uid;
    if (userId != null && userId.isNotEmpty) {
      setState(() => _userId = userId);
      await _service.loadNotifications(userId, limitCount: _historyLimit);
      setState(() {}); // Refresh UI après chargement
    }
  }

  Future<void> _handleNotificationTap(Map<String, dynamic> notification) async {
    final String? lienUrl = notification['lienUrl'];
    final String id = notification['id'];

    if (!_isNotificationRead(notification) && _userId != null) {
      await _service.marquerCommeLue(_userId!, id);
      setState(() {}); // Refresh UI
    }

    if (lienUrl != null && mounted) {
      Navigator.pushNamed(context, lienUrl);
    }
  }

  bool _isNotificationRead(Map<String, dynamic> notification) {
    final dynamic lue = notification['lue'];
    final dynamic read = notification['read'];
    if (lue is bool) return lue;
    if (read is bool) return read;
    return false;
  }

  List<Map<String, dynamic>> _getUnreadNotifications(
      List<Map<String, dynamic>> notifications) {
    return notifications.where((n) => !_isNotificationRead(n)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Notifications'),
          centerTitle: true,
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          actions: [
            TextButton(
              onPressed: _service.unreadCount > 0
                  ? () => _showMarkAllReadDialog(context)
                  : null,
              child: const Text(
                'Tout lire',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(48),
            child: TabBar(
              indicatorColor: AppColors.accentBlue,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              tabs: [
                const Tab(text: 'Toutes'),
                Tab(
                  text: _service.unreadCount > 0
                      ? 'Non lues (${_service.unreadCount})'
                      : 'Non lues',
                ),
              ],
            ),
          ),
        ),
        body: _service.isLoading
            ? const LoadingScreen(message: 'Chargement des notifications...')
            : TabBarView(
                children: [
                  RefreshIndicator(
                    onRefresh: () async {
                      if (_userId != null) {
                        await _service.refresh(_userId!,
                            limitCount: _historyLimit);
                        setState(() {});
                      }
                    },
                    child: _service.notifications.isEmpty
                        ? _buildEmptyState()
                        : ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: _service.notifications.length,
                            itemBuilder: (context, index) {
                              final notification =
                                  _service.notifications[index];
                              return NotificationCard(
                                notification: notification,
                                onTap: () =>
                                    _handleNotificationTap(notification),
                                onDelete: () => _showDeleteDialog(
                                  context,
                                  notification['id'],
                                ),
                              );
                            },
                          ),
                  ),
                  RefreshIndicator(
                    onRefresh: () async {
                      if (_userId != null) {
                        await _service.refresh(_userId!,
                            limitCount: _historyLimit);
                        setState(() {});
                      }
                    },
                    child: () {
                      final unread =
                          _getUnreadNotifications(_service.notifications);
                      return unread.isEmpty
                          ? _buildEmptyState(
                              message: 'Aucune notification non lue')
                          : ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: unread.length,
                              itemBuilder: (context, index) {
                                final notification = unread[index];
                                return NotificationCard(
                                  notification: notification,
                                  onTap: () =>
                                      _handleNotificationTap(notification),
                                  onDelete: () => _showDeleteDialog(
                                    context,
                                    notification['id'],
                                  ),
                                );
                              },
                            );
                    }(),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildEmptyState({String? message}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.notifications_none_outlined,
            size: 80,
            color: AppColors.textSecondary.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          Text(
            message ?? 'Aucune notification',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Vous êtes à jour !',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  void _showMarkAllReadDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tout marquer comme lu'),
        content: const Text('Marquer toutes les notifications comme lues ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              if (_userId != null) {
                await _service.marquerToutesCommeLues(_userId!);
                setState(() {});
              }
            },
            child: const Text('Marquer tout'),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialog(BuildContext context, String notificationId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer'),
        content: const Text(
            'Êtes-vous sûr de vouloir supprimer cette notification ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              if (_userId != null) {
                await _service.deleteNotification(_userId!, notificationId);
                setState(() {});
              }
            },
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
  }
}
