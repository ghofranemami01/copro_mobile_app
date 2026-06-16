import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

// ============================================================================
// ENUMS
// ============================================================================

enum NotificationType {
  impaye,
  budget,
  maintenance,
  reunion,
  vote,
  finance,
  document,
  charge,
  relance,
  bienvenue,
  systeme,
}

enum NotificationPriorite {
  basse,
  normale,
  haute,
  critique,
  info,
}

// ============================================================================
// CONSTANTES UI
// ============================================================================

const Map<NotificationType, String> NOTIFICATION_TYPE_LABELS = {
  NotificationType.impaye: 'Paiement',
  NotificationType.budget: 'Budget',
  NotificationType.maintenance: 'Travaux',
  NotificationType.reunion: 'Réunion',
  NotificationType.vote: 'Vote',
  NotificationType.finance: 'Finance',
  NotificationType.document: 'Document',
  NotificationType.charge: 'Charge',
  NotificationType.relance: 'Relance',
  NotificationType.bienvenue: 'Bienvenue',
  NotificationType.systeme: 'Système',
};

const Map<NotificationType, IconData> NOTIFICATION_TYPE_ICONS = {
  NotificationType.impaye: Icons.credit_card,
  NotificationType.budget: Icons.account_balance_wallet,
  NotificationType.maintenance: Icons.construction,
  NotificationType.reunion: Icons.groups,
  NotificationType.vote: Icons.how_to_vote,
  NotificationType.finance: Icons.attach_money,
  NotificationType.document: Icons.description,
  NotificationType.charge: Icons.receipt_long,
  NotificationType.relance: Icons.mark_email_unread,
  NotificationType.bienvenue: Icons.celebration,
  NotificationType.systeme: Icons.notifications,
};

const Map<NotificationType, Color> NOTIFICATION_TYPE_COLORS = {
  NotificationType.impaye: Colors.red,
  NotificationType.budget: Colors.deepOrange,
  NotificationType.maintenance: Colors.orange,
  NotificationType.reunion: Colors.blue,
  NotificationType.vote: Colors.purple,
  NotificationType.finance: Colors.green,
  NotificationType.document: Colors.teal,
  NotificationType.charge: Colors.indigo,
  NotificationType.relance: Colors.amber,
  NotificationType.bienvenue: Colors.cyan,
  NotificationType.systeme: Colors.grey,
};

const Map<NotificationPriorite, String> NOTIFICATION_PRIORITE_LABELS = {
  NotificationPriorite.basse: 'Basse',
  NotificationPriorite.normale: 'Normale',
  NotificationPriorite.haute: 'Haute',
  NotificationPriorite.critique: 'Critique',
  NotificationPriorite.info: 'Information',
};

const Map<NotificationPriorite, Color> NOTIFICATION_PRIORITE_COLORS = {
  NotificationPriorite.basse: Colors.grey,
  NotificationPriorite.normale: Colors.blue,
  NotificationPriorite.haute: Colors.orange,
  NotificationPriorite.critique: Colors.red,
  NotificationPriorite.info: Colors.teal,
};

// ============================================================================
// MODÈLE PRINCIPAL
// ============================================================================

class NotificationModel {
  final String id;
  final NotificationType type;
  final NotificationPriorite priorite;
  final String titre;
  final String message;
  final bool lue;
  final String?
      destinataireId; // may be null because notifications are stored under user/{uid}/notifications
  final String? entityId;
  final String? entityType;
  final String? lienUrl;
  final String? lienLabel;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const NotificationModel({
    required this.id,
    required this.type,
    required this.priorite,
    required this.titre,
    required this.message,
    required this.lue,
    required this.destinataireId,
    this.entityId,
    this.entityType,
    this.lienUrl,
    this.lienLabel,
    required this.createdAt,
    this.updatedAt,
  });

  // ==========================================================================
  // FACTORY METHODS
  // ==========================================================================

  factory NotificationModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    // Accept both English and French field names and different timestamp keys.
    final title = data['title'] ?? data['titre'];
    final body = data['body'] ?? data['message'];
    final read = data['read'] ?? data['lue'] ?? false;
    final timestamp = data['timestamp'] ?? data['createdAt'];

    return NotificationModel(
      id: doc.id,
      type: _parseType(data['type']),
      priorite: _parsePriorite(data['priorite']),
      titre: title?.toString() ?? '',
      message: body?.toString() ?? '',
      lue: read,
      destinataireId: data['destinataireId']?.toString(),
      entityId: data['entityId']?.toString(),
      entityType: data['entityType']?.toString(),
      lienUrl: data['lienUrl']?.toString() ?? data['linkUrl']?.toString(),
      lienLabel: data['lienLabel']?.toString() ?? data['linkLabel']?.toString(),
      createdAt: _toDateTime(timestamp) ?? DateTime.now(),
      updatedAt: _toDateTime(data['updatedAt']),
    );
  }

  factory NotificationModel.fromMap(Map<String, dynamic> map, {String? id}) {
    final title = map['title'] ?? map['titre'];
    final body = map['body'] ?? map['message'];
    final read = map['read'] ?? map['lue'] ?? false;
    final timestamp = map['timestamp'] ?? map['createdAt'];

    return NotificationModel(
      id: id ?? map['id']?.toString() ?? '',
      type: _parseType(map['type']),
      priorite: _parsePriorite(map['priorite']),
      titre: title?.toString() ?? '',
      message: body?.toString() ?? '',
      lue: read,
      destinataireId: map['destinataireId']?.toString(),
      entityId: map['entityId']?.toString(),
      entityType: map['entityType']?.toString(),
      lienUrl: map['lienUrl']?.toString() ?? map['linkUrl']?.toString(),
      lienLabel: map['lienLabel']?.toString() ?? map['linkLabel']?.toString(),
      createdAt: _toDateTime(timestamp) ?? DateTime.now(),
      updatedAt: _toDateTime(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    // Produce a map compatible with FirestoreService.addNotification
    final map = {
      'type': _typeToString(type),
      'priorite': _prioriteToString(priorite),
      'title': titre,
      'body': message,
      'read': lue,
      if (destinataireId != null) 'destinataireId': destinataireId,
      if (entityId != null) 'entityId': entityId,
      if (entityType != null) 'entityType': entityType,
      if (lienUrl != null) 'lienUrl': lienUrl,
      if (lienLabel != null) 'lienLabel': lienLabel,
      'timestamp': FieldValue.serverTimestamp(),
    };

    if (updatedAt != null) map['updatedAt'] = FieldValue.serverTimestamp();

    return map;
  }

  // ==========================================================================
  // COPY WITH
  // ==========================================================================

  NotificationModel copyWith({
    String? id,
    NotificationType? type,
    NotificationPriorite? priorite,
    String? titre,
    String? message,
    bool? lue,
    String? destinataireId,
    String? entityId,
    String? entityType,
    String? lienUrl,
    String? lienLabel,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      type: type ?? this.type,
      priorite: priorite ?? this.priorite,
      titre: titre ?? this.titre,
      message: message ?? this.message,
      lue: lue ?? this.lue,
      destinataireId: destinataireId ?? this.destinataireId,
      entityId: entityId ?? this.entityId,
      entityType: entityType ?? this.entityType,
      lienUrl: lienUrl ?? this.lienUrl,
      lienLabel: lienLabel ?? this.lienLabel,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // ==========================================================================
  // GETTERS UI
  // ==========================================================================

  String get typeLabel => NOTIFICATION_TYPE_LABELS[type]!;
  IconData get typeIcon => NOTIFICATION_TYPE_ICONS[type]!;
  Color get typeColor => NOTIFICATION_TYPE_COLORS[type]!;

  String get prioriteLabel => NOTIFICATION_PRIORITE_LABELS[priorite]!;
  Color get prioriteColor => NOTIFICATION_PRIORITE_COLORS[priorite]!;

  String get formattedDate => _formatDate(createdAt);
  String get formattedTime => _formatTime(createdAt);
  String get relativeTime => _getRelativeTime(createdAt);

  bool get estLue => lue;
  bool get estNonLue => !lue;
  bool get hasLien => lienUrl != null && lienUrl!.isNotEmpty;

  // ==========================================================================
  // HELPERS STATIQUES
  // ==========================================================================

  static NotificationType _parseType(dynamic value) {
    final str = value?.toString().toLowerCase() ?? '';
    switch (str) {
      case 'impayé':
      case 'impaye':
        return NotificationType.impaye;
      case 'budget':
        return NotificationType.budget;
      case 'maintenance':
        return NotificationType.maintenance;
      case 'reunion':
        return NotificationType.reunion;
      case 'vote':
        return NotificationType.vote;
      case 'finance':
        return NotificationType.finance;
      case 'document':
        return NotificationType.document;
      case 'charge':
        return NotificationType.charge;
      case 'relance':
        return NotificationType.relance;
      case 'bienvenue':
        return NotificationType.bienvenue;
      default:
        return NotificationType.systeme;
    }
  }

  static NotificationPriorite _parsePriorite(dynamic value) {
    final str = value?.toString().toLowerCase() ?? '';
    switch (str) {
      case 'critique':
        return NotificationPriorite.critique;
      case 'haute':
        return NotificationPriorite.haute;
      case 'basse':
        return NotificationPriorite.basse;
      case 'info':
        return NotificationPriorite.info;
      default:
        return NotificationPriorite.normale;
    }
  }

  static String _typeToString(NotificationType type) {
    switch (type) {
      case NotificationType.impaye:
        return 'impaye';
      case NotificationType.budget:
        return 'budget';
      case NotificationType.maintenance:
        return 'maintenance';
      case NotificationType.reunion:
        return 'reunion';
      case NotificationType.vote:
        return 'vote';
      case NotificationType.finance:
        return 'finance';
      case NotificationType.document:
        return 'document';
      case NotificationType.charge:
        return 'charge';
      case NotificationType.relance:
        return 'relance';
      case NotificationType.bienvenue:
        return 'bienvenue';
      case NotificationType.systeme:
        return 'systeme';
    }
  }

  static String _prioriteToString(NotificationPriorite priorite) {
    switch (priorite) {
      case NotificationPriorite.basse:
        return 'basse';
      case NotificationPriorite.normale:
        return 'normale';
      case NotificationPriorite.haute:
        return 'haute';
      case NotificationPriorite.critique:
        return 'critique';
      case NotificationPriorite.info:
        return 'info';
    }
  }

  static DateTime? _toDateTime(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  static String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  static String _formatTime(DateTime date) {
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  static String _getRelativeTime(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inDays > 7) {
      return _formatDate(date);
    } else if (diff.inDays > 0) {
      return 'Il y a ${diff.inDays} jour${diff.inDays > 1 ? 's' : ''}';
    } else if (diff.inHours > 0) {
      return 'Il y a ${diff.inHours} heure${diff.inHours > 1 ? 's' : ''}';
    } else if (diff.inMinutes > 0) {
      return 'Il y a ${diff.inMinutes} minute${diff.inMinutes > 1 ? 's' : ''}';
    } else {
      return 'À l\'instant';
    }
  }
}

// ============================================================================
// STATISTIQUES DES NOTIFICATIONS
// ============================================================================

class NotificationStats {
  final int total;
  final int nonLues;
  final int lues;
  final Map<NotificationType, int> parType;
  final Map<NotificationPriorite, int> parPriorite;

  NotificationStats({
    required this.total,
    required this.nonLues,
    required this.lues,
    required this.parType,
    required this.parPriorite,
  });

  factory NotificationStats.empty() => NotificationStats(
        total: 0,
        nonLues: 0,
        lues: 0,
        parType: {},
        parPriorite: {},
      );
}
