import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';

class NotificationCard extends StatelessWidget {
  final Map<String, dynamic> notification;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const NotificationCard({
    super.key,
    required this.notification,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final bool isLu = notification['lue'] ?? false;
    final String type = notification['type'] ?? 'systeme';
    final String priorite = notification['priorite'] ?? 'normale';
    final String titre =
        _readString(notification, ['titre', 'title']) ?? 'Notification';
    final String message = _readString(notification, ['message', 'body']) ?? '';
    final DateTime createdAt = _readDate(notification) ?? DateTime.now();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isLu ? Colors.white : AppColors.primaryDark.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isLu
              ? Colors.grey.shade200
              : AppColors.primaryDark.withOpacity(0.2),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icône
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _getTypeColor(type).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _getTypeIcon(type),
                    color: _getTypeColor(type),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                // Contenu
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              titre,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight:
                                    isLu ? FontWeight.w500 : FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (!isLu)
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: AppColors.primaryDark,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        message,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            _formatDate(createdAt),
                            style: const TextStyle(
                                fontSize: 10, color: Colors.grey),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color:
                                  _getPrioriteColor(priorite).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _getPrioriteLabel(priorite),
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w500,
                                color: _getPrioriteColor(priorite),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Bouton supprimer
                IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  color: Colors.grey.shade400,
                  onPressed: onDelete,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? _readString(Map<String, dynamic> notification, List<String> keys) {
    for (final key in keys) {
      final value = notification[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return null;
  }

  DateTime? _readDate(Map<String, dynamic> notification) {
    final dynamic value =
        notification['createdAt'] ?? notification['timestamp'];
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is Map && value['seconds'] is int) {
      return DateTime.fromMillisecondsSinceEpoch(
        (value['seconds'] as int) * 1000,
      );
    }
    return null;
  }

  IconData _getTypeIcon(String type) {
    switch (type) {
      case 'maintenance':
        return Icons.construction;
      case 'reunion':
        return Icons.groups;
      case 'vote':
        return Icons.how_to_vote;
      case 'finance':
        return Icons.attach_money;
      case 'document':
        return Icons.description;
      default:
        return Icons.notifications;
    }
  }

  Color _getTypeColor(String type) {
    switch (type) {
      case 'maintenance':
        return Colors.orange;
      case 'reunion':
        return Colors.blue;
      case 'vote':
        return Colors.purple;
      case 'finance':
        return Colors.green;
      case 'document':
        return Colors.teal;
      default:
        return AppColors.primaryDark;
    }
  }

  Color _getPrioriteColor(String priorite) {
    switch (priorite) {
      case 'critique':
        return Colors.red;
      case 'haute':
        return Colors.orange;
      case 'normale':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  String _getPrioriteLabel(String priorite) {
    switch (priorite) {
      case 'critique':
        return 'Critique';
      case 'haute':
        return 'Haute';
      case 'normale':
        return 'Normale';
      default:
        return 'Info';
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inDays > 7) {
      return '${date.day}/${date.month}/${date.year}';
    } else if (diff.inDays > 0) {
      return 'Il y a ${diff.inDays} jour(s)';
    } else if (diff.inHours > 0) {
      return 'Il y a ${diff.inHours} heure(s)';
    } else if (diff.inMinutes > 0) {
      return 'Il y a ${diff.inMinutes} minute(s)';
    } else {
      return 'À l\'instant';
    }
  }
}
