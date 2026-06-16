enum BatimentType { appartement, bureau, mixte }

enum BatimentStatut { actif, maintenance, inactif }

class BatimentModel {
  const BatimentModel({
    required this.id,
    required this.nom,
    this.residenceId,
    this.residenceNom,
    this.adresse = '',
    this.nombreEtages = 0,
    this.nombreAppartements = 0,
    this.anneeConstruction,
    this.type = BatimentType.appartement,
    this.ascenseur = false,
    this.parking = false,
    this.dateMiseEnService,
    this.statut = BatimentStatut.actif,
    this.caracteristiques = const [],
    this.chargesMensuelles,
    this.fondsTravaux,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String nom;
  final String? residenceId;
  final String? residenceNom;
  final String adresse;
  final int nombreEtages;
  final int nombreAppartements;
  final int? anneeConstruction;
  final BatimentType type;
  final bool ascenseur;
  final bool parking;
  final String? dateMiseEnService;
  final BatimentStatut statut;
  final List<String> caracteristiques;
  final double? chargesMensuelles;
  final double? fondsTravaux;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory BatimentModel.fromMap(Map<String, dynamic> map, {String id = ''}) {
    return BatimentModel(
      id: id.isNotEmpty ? id : _asString(map['docId'] ?? map['id']),
      nom: _asString(map['nom'] ?? map['name']),
      residenceId:
          _asNullableString(map['residenceId'] ?? map['residenceDocId']),
      residenceNom:
          _asNullableString(map['residenceNom'] ?? map['residenceName']),
      adresse: _asString(map['adresse']),
      nombreEtages: _asInt(map['nombreEtages'] ?? map['floors']),
      nombreAppartements:
          _asInt(map['nombreAppartements'] ?? map['nbAppartements']),
      anneeConstruction: map['anneeConstruction'] == null
          ? null
          : _asInt(map['anneeConstruction']),
      type: _parseType(map['type']),
      ascenseur: _asBool(map['ascenseur'] ?? map['hasElevator']),
      parking: _asBool(map['parking']),
      dateMiseEnService: _asNullableString(map['dateMiseEnService']),
      statut: _parseStatut(map['statut']),
      caracteristiques: _asStringList(map['caracteristiques']),
      chargesMensuelles: map['chargesMensuelles'] == null
          ? null
          : _asDouble(map['chargesMensuelles']),
      fondsTravaux:
          map['fondsTravaux'] == null ? null : _asDouble(map['fondsTravaux']),
      createdAt: _asDate(map['createdAt']),
      updatedAt: _asDate(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nom': nom,
      'residenceId': residenceId,
      'residenceNom': residenceNom,
      'adresse': adresse,
      'nombreEtages': nombreEtages,
      'nombreAppartements': nombreAppartements,
      'anneeConstruction': anneeConstruction,
      'type': _typeToString(type),
      'ascenseur': ascenseur,
      'parking': parking,
      'dateMiseEnService': dateMiseEnService,
      'statut': _statutToString(statut),
      'caracteristiques': caracteristiques,
      'chargesMensuelles': chargesMensuelles,
      'fondsTravaux': fondsTravaux,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  BatimentModel copyWith({
    String? id,
    String? nom,
    String? residenceId,
    String? residenceNom,
    String? adresse,
    int? nombreEtages,
    int? nombreAppartements,
    int? anneeConstruction,
    BatimentType? type,
    bool? ascenseur,
    bool? parking,
    String? dateMiseEnService,
    BatimentStatut? statut,
    List<String>? caracteristiques,
    double? chargesMensuelles,
    double? fondsTravaux,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return BatimentModel(
      id: id ?? this.id,
      nom: nom ?? this.nom,
      residenceId: residenceId ?? this.residenceId,
      residenceNom: residenceNom ?? this.residenceNom,
      adresse: adresse ?? this.adresse,
      nombreEtages: nombreEtages ?? this.nombreEtages,
      nombreAppartements: nombreAppartements ?? this.nombreAppartements,
      anneeConstruction: anneeConstruction ?? this.anneeConstruction,
      type: type ?? this.type,
      ascenseur: ascenseur ?? this.ascenseur,
      parking: parking ?? this.parking,
      dateMiseEnService: dateMiseEnService ?? this.dateMiseEnService,
      statut: statut ?? this.statut,
      caracteristiques: caracteristiques ?? this.caracteristiques,
      chargesMensuelles: chargesMensuelles ?? this.chargesMensuelles,
      fondsTravaux: fondsTravaux ?? this.fondsTravaux,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static BatimentType _parseType(dynamic value) {
    final raw = _asString(value).toLowerCase();
    if (raw == 'bureau') return BatimentType.bureau;
    if (raw == 'mixte') return BatimentType.mixte;
    return BatimentType.appartement;
  }

  static BatimentStatut _parseStatut(dynamic value) {
    final raw = _asString(value).toLowerCase();
    if (raw == 'maintenance') return BatimentStatut.maintenance;
    if (raw == 'inactif') return BatimentStatut.inactif;
    return BatimentStatut.actif;
  }

  static String _typeToString(BatimentType type) {
    switch (type) {
      case BatimentType.appartement:
        return 'Appartement';
      case BatimentType.bureau:
        return 'Bureau';
      case BatimentType.mixte:
        return 'Mixte';
    }
  }

  static String _statutToString(BatimentStatut statut) {
    switch (statut) {
      case BatimentStatut.actif:
        return 'actif';
      case BatimentStatut.maintenance:
        return 'maintenance';
      case BatimentStatut.inactif:
        return 'inactif';
    }
  }
}

String _asString(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  return value.toString();
}

String? _asNullableString(dynamic value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

double _asDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  if (value is String) {
    return double.tryParse(value.replaceAll(',', '.')) ?? fallback;
  }
  return fallback;
}

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

bool _asBool(dynamic value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value is String) return value.toLowerCase() == 'true';
  return fallback;
}

DateTime? _asDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

List<String> _asStringList(dynamic value) {
  if (value is List) {
    return value.map((item) => item.toString()).toList();
  }
  return const [];
}
