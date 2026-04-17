import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String email;
  final String? fullName;        // Standardisé (avec N majuscule)
  final String? phone;
  final String? photoUrl;
  final List<String> roles;
  final String selectedRole;
  final String residence;
  final String? residenceName;    // Ajout pour compatibilité
  final String? building;         // Standardisé
  final String? apartmentNumber;  // Standardisé (remplace apartment)
  final int floor;                // Standardisé
  final bool hasParking;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? lastLogin;
  final DateTime? passwordChangedAt;
  final DateTime? lastRoleSwitch;
  final bool firstLogin;
  final bool isActive;
  final Map<String, dynamic>? preferences;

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
    this.apartmentNumber,        // Nouveau nom standardisé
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

  // Fonction utilitaire pour convertir en DateTime
  static DateTime? _toDateTime(dynamic value) {
    if (value == null) return null;

    // Si c'est déjà un Timestamp
    if (value is Timestamp) {
      return value.toDate();
    }

    // Si c'est une String (format ISO)
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (e) {
        print('Erreur parsing date string: $e');
        return null;
      }
    }

    // Si c'est déjà un DateTime
    if (value is DateTime) {
      return value;
    }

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
    print('📦 UserModel.fromFirestore - UID: ${doc.id}');
    print('   Champs disponibles: ${data.keys}');

    return UserModel(
      uid: doc.id,
      email: data['email'] ?? '',

      // Nom standardisé - priorité à fullName
      fullName: _getFirstNonNullString([
        data['fullName'],
        data['fullname'],
        data['name'],
        data['displayName'],
      ]),

      phone: data['phone'],

      // Photo standardisée
      photoUrl: _getFirstNonNullString([
        data['photoUrl'],
        data['photoURL'],
        data['photo_url'],
      ]),

      // Rôles
      roles: List<String>.from(
          data['roles'] ??
              data['availableRoles'] ??
              ['Copropriétaire']
      ),

      // Rôle sélectionné
      selectedRole: _getFirstNonNullString([
        data['selectedRole'],
        data['currentRole'],
        data['activeRole'],
      ]) ?? (data['roles'] != null && (data['roles'] as List).isNotEmpty
          ? (data['roles'] as List).first.toString()
          : 'Copropriétaire'),

      // Résidence
      residence: data['residence'] ?? '',
      residenceName: _getFirstNonNullString([
        data['residenceName'],
        data['residence'],
        data['residence_name'],
      ]),

      // Bâtiment standardisé
      building: _getFirstNonNullString([
        data['building'],
        data['batiment'],
        data['bâtiment'],
        data['bloc'],
      ]),

      // Appartement standardisé - utilise maintenant apartmentNumber
      apartmentNumber: _getFirstNonNullString([
        data['apartmentNumber'],
        data['lot'],
        data['apartment'],
        data['appartement'],
        data['apt'],
      ]),

      // Étage standardisé
      floor: data['floor'] ??
          data['etage'] ??
          data['floorNumber'] ??
          0,

      // Parking
      hasParking: data['hasParking'] ?? data['parking'] ?? false,

      // Dates
      createdAt: _toDateTime(data['createdAt']),
      updatedAt: _toDateTime(data['updatedAt']),
      lastLogin: _toDateTime(data['lastLogin']),
      passwordChangedAt: _toDateTime(data['passwordChangedAt']),
      lastRoleSwitch: _toDateTime(data['lastRoleSwitch']),

      // Statuts
      firstLogin: data['firstLogin'] ?? data['firstTime'] ?? true,
      isActive: data['isActive'] ?? data['status'] == 'active' ?? true,

      // Préférences
      preferences: data['preferences'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'email': email,
      'fullName': fullName,           // Champ standardisé principal
      'phone': phone,
      'photoUrl': photoUrl,
      'roles': roles,
      'selectedRole': selectedRole,
      'residence': residence,
      'residenceName': residenceName ?? residence,
      'building': building,
      'apartmentNumber': apartmentNumber,  // Champ standardisé principal
      'floor': floor,
      'hasParking': hasParking,
      'firstLogin': firstLogin,
      'isActive': isActive,
      'preferences': preferences,
    };

    // Champs de compatibilité (pour ne pas casser l'existant)
    if (fullName != null) {
      map['fullname'] = fullName;      // Compatibilité
      map['name'] = fullName;          // Compatibilité
    }

    if (apartmentNumber != null) {
      map['lot'] = apartmentNumber;     // Compatibilité
      map['apartment'] = apartmentNumber; // Compatibilité
    }

    if (building != null) {
      map['batiment'] = building;       // Compatibilité
    }

    if (floor > 0) {
      map['etage'] = floor;             // Compatibilité
    }

    if (roles.isNotEmpty) {
      map['availableRoles'] = roles;    // Compatibilité
    }

    // Ajouter les dates (toujours en Timestamp pour Firestore)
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
    String? apartmentNumber,  // Nouveau paramètre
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
      apartmentNumber: apartmentNumber ?? this.apartmentNumber,  // Nouveau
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

  // Pour faciliter le debug
  @override
  String toString() {
    return 'UserModel(uid: $uid, fullName: $fullName, email: $email, '
        'building: $building, apartmentNumber: $apartmentNumber, floor: $floor)';
  }
}