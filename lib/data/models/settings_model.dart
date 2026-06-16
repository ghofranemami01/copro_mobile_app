import 'package:cloud_firestore/cloud_firestore.dart';

class SettingsModel {
  final String userId;
  final bool notificationsEnabled;
  final bool emailNotifications;
  final bool pushNotifications;
  final String language;
  final String theme;
  final bool darkMode;
  final bool biometricAuth;
  final bool autoLock;
  final int autoLockTimeout;
  final Map<String, dynamic>? notificationPreferences;
  final DateTime? updatedAt;

  SettingsModel({
    required this.userId,
    this.notificationsEnabled = true,
    this.emailNotifications = true,
    this.pushNotifications = true,
    this.language = 'fr',
    this.theme = 'system',
    this.darkMode = false,
    this.biometricAuth = false,
    this.autoLock = true,
    this.autoLockTimeout = 5,
    this.notificationPreferences,
    this.updatedAt,
  });

  // Fonction utilitaire pour convertir en DateTime
  static DateTime? _toDateTime(dynamic value) {
    if (value == null) return null;

    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (e) {
        return null;
      }
    }

    if (value is DateTime) {
      return value;
    }

    return null;
  }

  factory SettingsModel.fromFirestore(
      String userId, Map<String, dynamic> data) {
    return SettingsModel(
      userId: userId,
      notificationsEnabled: data['notificationsEnabled'] ?? true,
      emailNotifications: data['emailNotifications'] ?? true,
      pushNotifications: data['pushNotifications'] ?? true,
      language: data['language'] ?? 'fr',
      theme: data['theme'] ?? 'system',
      darkMode: data['darkMode'] ?? false,
      biometricAuth: data['biometricAuth'] ?? false,
      autoLock: data['autoLock'] ?? true,
      autoLockTimeout: data['autoLockTimeout'] ?? 5,
      notificationPreferences:
          data['notificationPreferences'] as Map<String, dynamic>?,
      updatedAt: _toDateTime(data['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'notificationsEnabled': notificationsEnabled,
      'emailNotifications': emailNotifications,
      'pushNotifications': pushNotifications,
      'language': language,
      'theme': theme,
      'darkMode': darkMode,
      'biometricAuth': biometricAuth,
      'autoLock': autoLock,
      'autoLockTimeout': autoLockTimeout,
      'notificationPreferences': notificationPreferences ??
          {
            'payment': true,
            'work': true,
            'message': true,
            'alert': true,
          },
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  SettingsModel copyWith({
    bool? notificationsEnabled,
    bool? emailNotifications,
    bool? pushNotifications,
    String? language,
    String? theme,
    bool? darkMode,
    bool? biometricAuth,
    bool? autoLock,
    int? autoLockTimeout,
    Map<String, dynamic>? notificationPreferences,
  }) {
    return SettingsModel(
      userId: userId,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      emailNotifications: emailNotifications ?? this.emailNotifications,
      pushNotifications: pushNotifications ?? this.pushNotifications,
      language: language ?? this.language,
      theme: theme ?? this.theme,
      darkMode: darkMode ?? this.darkMode,
      biometricAuth: biometricAuth ?? this.biometricAuth,
      autoLock: autoLock ?? this.autoLock,
      autoLockTimeout: autoLockTimeout ?? this.autoLockTimeout,
      notificationPreferences:
          notificationPreferences ?? this.notificationPreferences,
      updatedAt: DateTime.now(),
    );
  }
}
