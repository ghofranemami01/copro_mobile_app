import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';

class UserModel {
  final String uid;
  final String email;
  final String? fullName;
  final String? phone;
  final String? photoUrl;
  final List<String> roles;
  final String selectedRole;
  final String residence;
  final String? residenceName;
  final String? building;
  final String? apartmentNumber;
  final int floor;
  final bool hasParking;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? lastLogin;
  final DateTime? passwordChangedAt;
  final DateTime? lastRoleSwitch;
  final bool firstLogin;
  final bool isActive;
  final Map<String, dynamic>? preferences;

  // Liste des rôles valides
  static const List<String> validRoles = [
    'Administrateur',
    'Président',
    'Trésorier',
    'Secrétaire général',
    'Membre du syndicat',
    'Copropriétaire',
    'Locataire',
  ];

  // Mapping des alias vers les rôles standard
  static const Map<String, String> roleAliases = {
    'ADMIN': 'Administrateur',
    'ADMINISTRATEUR': 'Administrateur',
    'PRESIDENT': 'Président',
    'PRÉSIDENT': 'Président',
    'TRESORIER': 'Trésorier',
    'TRÉSORIER': 'Trésorier',
    'SECRETAIRE_GENERAL': 'Secrétaire général',
    'SECRETAIRE GENERAL': 'Secrétaire général',
    'SECRETAIRE': 'Secrétaire général',
    'MEMBRE_SYNDICAT': 'Membre du syndicat',
    'MEMBRE SYNDICAT': 'Membre du syndicat',
    'MEMBRE': 'Membre du syndicat',
    'COPROPRIETAIRE': 'Copropriétaire',
    'COPROPRIÉTAIRE': 'Copropriétaire',
    'PROPRIETAIRE': 'Copropriétaire',
    'PROPRIÉTAIRE': 'Copropriétaire',
    'LOCATAIRE': 'Locataire',
  };

  // Rôles obsolètes à filtrer
  static const List<String> obsoleteRoles = [
    'Gardien',
    'GARDIEN',
    'Syndic',
    'SYNDIC',
    'Gestionnaire',
    'GESTIONNAIRE',
  ];

  UserModel({
    required this.uid,
    required this.email,
    this.fullName,
    this.phone,
    this.photoUrl,
    required this.roles,
    required this.selectedRole,
    required this.residence,
    this.residenceName,
    this.building,
    this.apartmentNumber,
    this.floor = 0,
    this.hasParking = false,
    this.createdAt,
    this.updatedAt,
    this.lastLogin,
    this.passwordChangedAt,
    this.lastRoleSwitch,
    this.firstLogin = true,
    this.isActive = true,
    this.preferences,
  });

  // Getter pour compatibilité avec l'ancien code
  String? get apartment => apartmentNumber;

  // Helper pour normaliser un rôle
  static String normalizeRole(String role) {
    if (role.isEmpty) return 'Membre du syndicat';

    final normalized = role.trim();

    // Vérifier si c'est un rôle obsolète
    if (obsoleteRoles.contains(normalized)) {
      return 'Membre du syndicat';
    }

    // Vérifier dans les alias
    final upperRole = normalized.toUpperCase();
    if (roleAliases.containsKey(upperRole)) {
      return roleAliases[upperRole]!;
    }

    // Vérifier si c'est déjà un rôle valide
    if (validRoles.contains(normalized)) {
      return normalized;
    }

    // Rôle par défaut
    return 'Membre du syndicat';
  }

  // Helper pour normaliser une liste de rôles
  static List<String> normalizeRoles(List<dynamic> rawRoles) {
    final normalized = <String>[];
    for (var role in rawRoles) {
      final normalizedRole = normalizeRole(role.toString());
      if (!normalized.contains(normalizedRole)) {
        normalized.add(normalizedRole);
      }
    }

    // Si aucun rôle valide, ajouter le rôle par défaut
    if (normalized.isEmpty) {
      normalized.add('Membre du syndicat');
    }

    return normalized;
  }

  // Helper pour convertir en DateTime
  static DateTime? _toDateTime(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (e) {
        debugPrint('Erreur parsing date string: $e');
        return null;
      }
    }
    if (value is DateTime) return value;
    return null;
  }

  // Helper pour obtenir la première valeur non nulle
  static String? _getFirstNonNullString(List<dynamic> values) {
    for (var value in values) {
      if (value != null && value.toString().isNotEmpty) {
        return value.toString();
      }
    }
    return null;
  }

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    // Log pour debug (à retirer en production)
    debugPrint('📦 UserModel.fromFirestore - UID: ${doc.id}');
    debugPrint('   Champs disponibles: ${data.keys}');

    // Extraction des rôles bruts
    List<dynamic> rawRoles = [];
    if (data['roles'] != null && data['roles'] is List) {
      rawRoles = data['roles'] as List<dynamic>;
    } else if (data['availableRoles'] != null && data['availableRoles'] is List) {
      rawRoles = data['availableRoles'] as List<dynamic>;
    } else {
      // Ancien format avec booléens
      if (data['isAdmin'] == true) rawRoles.add('Administrateur');
      if (data['isPresident'] == true) rawRoles.add('Président');
      if (data['isTresorier'] == true) rawRoles.add('Trésorier');
      if (data['isSecretaireGeneral'] == true) rawRoles.add('Secrétaire général');
      if (data['isMembreSyndicat'] == true) rawRoles.add('Membre du syndicat');
      if (data['isCoproprietaire'] == true) rawRoles.add('Copropriétaire');
      if (data['isLocataire'] == true) rawRoles.add('Locataire');
      // ❌ Ne pas inclure isGardien, isSyndic, isGestionnaire
    }

    // Normaliser les rôles
    final normalizedRoles = normalizeRoles(rawRoles);

    // Normaliser le rôle sélectionné
    String rawSelectedRole = _getFirstNonNullString([
      data['selectedRole'],
      data['currentRole'],
      data['activeRole'],
    ]) ?? (normalizedRoles.isNotEmpty ? normalizedRoles.first : 'Membre du syndicat');

    final normalizedSelectedRole = normalizeRole(rawSelectedRole);

    // Vérifier que le rôle sélectionné est dans la liste des rôles
    final finalSelectedRole = normalizedRoles.contains(normalizedSelectedRole)
        ? normalizedSelectedRole
        : normalizedRoles.first;

    return UserModel(
      uid: doc.id,
      email: data['email'] ?? '',
      fullName: _getFirstNonNullString([
        data['fullName'],
        data['fullname'],
        data['name'],
        data['displayName'],
      ]),
      phone: data['phone'],
      photoUrl: _getFirstNonNullString([
        data['photoUrl'],
        data['photoURL'],
        data['photo_url'],
      ]),
      roles: normalizedRoles,
      selectedRole: finalSelectedRole,
      residence: data['residence'] ?? '',
      residenceName: _getFirstNonNullString([
        data['residenceName'],
        data['residence'],
        data['residence_name'],
      ]),
      building: _getFirstNonNullString([
        data['building'],
        data['batiment'],
        data['bâtiment'],
        data['bloc'],
      ]),
      apartmentNumber: _getFirstNonNullString([
        data['apartmentNumber'],
        data['lot'],
        data['apartment'],
        data['appartement'],
        data['apt'],
      ]),
      floor: data['floor'] ?? data['etage'] ?? data['floorNumber'] ?? 0,
      hasParking: data['hasParking'] ?? data['parking'] ?? false,
      createdAt: _toDateTime(data['createdAt']),
      updatedAt: _toDateTime(data['updatedAt']),
      lastLogin: _toDateTime(data['lastLogin']),
      passwordChangedAt: _toDateTime(data['passwordChangedAt']),
      lastRoleSwitch: _toDateTime(data['lastRoleSwitch']),
      firstLogin: data['firstLogin'] ?? data['firstTime'] ?? true,
      isActive: data['isActive'] ?? data['status'] == 'active' ?? true,
      preferences: data['preferences'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'email': email,
      'fullName': fullName,
      'phone': phone,
      'photoUrl': photoUrl,
      'roles': roles,
      'selectedRole': selectedRole,
      'residence': residence,
      'residenceName': residenceName ?? residence,
      'building': building,
      'apartmentNumber': apartmentNumber,
      'floor': floor,
      'hasParking': hasParking,
      'firstLogin': firstLogin,
      'isActive': isActive,
      'preferences': preferences,
    };

    // Champs de compatibilité
    if (fullName != null) {
      map['fullname'] = fullName;
      map['name'] = fullName;
    }
    if (apartmentNumber != null) {
      map['lot'] = apartmentNumber;
      map['apartment'] = apartmentNumber;
    }
    if (building != null) {
      map['batiment'] = building;
    }
    if (floor > 0) {
      map['etage'] = floor;
    }
    if (roles.isNotEmpty) {
      map['availableRoles'] = roles;
    }

    // Dates
    if (createdAt != null) {
      map['createdAt'] = Timestamp.fromDate(createdAt!);
    } else {
      map['createdAt'] = FieldValue.serverTimestamp();
    }
    map['updatedAt'] = FieldValue.serverTimestamp();
    if (lastLogin != null) {
      map['lastLogin'] = Timestamp.fromDate(lastLogin!);
    }
    if (passwordChangedAt != null) {
      map['passwordChangedAt'] = Timestamp.fromDate(passwordChangedAt!);
    }
    if (lastRoleSwitch != null) {
      map['lastRoleSwitch'] = Timestamp.fromDate(lastRoleSwitch!);
    }

    return map;
  }

  UserModel copyWith({
    String? fullName,
    String? phone,
    String? photoUrl,
    List<String>? roles,
    String? selectedRole,
    String? residence,
    String? residenceName,
    String? building,
    String? apartmentNumber,
    int? floor,
    bool? hasParking,
    DateTime? lastLogin,
    DateTime? passwordChangedAt,
    DateTime? lastRoleSwitch,
    bool? firstLogin,
    bool? isActive,
    Map<String, dynamic>? preferences,
  }) {
    return UserModel(
      uid: uid,
      email: email,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      photoUrl: photoUrl ?? this.photoUrl,
      roles: roles ?? this.roles,
      selectedRole: selectedRole ?? this.selectedRole,
      residence: residence ?? this.residence,
      residenceName: residenceName ?? this.residenceName,
      building: building ?? this.building,
      apartmentNumber: apartmentNumber ?? this.apartmentNumber,
      floor: floor ?? this.floor,
      hasParking: hasParking ?? this.hasParking,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
      lastLogin: lastLogin ?? this.lastLogin,
      passwordChangedAt: passwordChangedAt ?? this.passwordChangedAt,
      lastRoleSwitch: lastRoleSwitch ?? this.lastRoleSwitch,
      firstLogin: firstLogin ?? this.firstLogin,
      isActive: isActive ?? this.isActive,
      preferences: preferences ?? this.preferences,
    );
  }

  // Vérifier si l'utilisateur a un rôle spécifique
  bool hasRole(String role) {
    return roles.contains(normalizeRole(role));
  }

  // Vérifier si l'utilisateur est admin (inclut Président, Trésorier, Secrétaire général)
  bool get isAdmin {
    const adminRoles = ['Administrateur', 'Président', 'Trésorier', 'Secrétaire général'];
    return adminRoles.contains(selectedRole);
  }

  // Vérifier si l'utilisateur est copropriétaire ou membre du syndicat
  bool get isCoproOrMember {
    const coproRoles = ['Copropriétaire', 'Membre du syndicat'];
    return coproRoles.contains(selectedRole);
  }

  // Vérifier si l'utilisateur est locataire
  bool get isLocataire => selectedRole == 'Locataire';

  @override
  String toString() {
    return 'UserModel(uid: $uid, fullName: $fullName, email: $email, '
        'selectedRole: $selectedRole, roles: $roles, '
        'building: $building, apartmentNumber: $apartmentNumber, floor: $floor)';
  }
}