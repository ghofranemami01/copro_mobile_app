enum AppartementStatus { occupe, vacant, enRenovation }

enum AppartementType { t1, t2, t3, t4, t5, duplex, studio, maisonette }

class BatimentRefModel {
  const BatimentRefModel({
    required this.docId,
    required this.name,
    this.residenceDocId,
    this.residenceName,
    this.floors,
  });

  final String docId;
  final String name;
  final String? residenceDocId;
  final String? residenceName;
  final int? floors;

  factory BatimentRefModel.fromMap(Map<String, dynamic> map) {
    return BatimentRefModel(
      docId: _asString(map['docId'] ?? map['id']),
      name: _asString(map['name'] ?? map['nom']),
      residenceDocId:
          _asNullableString(map['residenceDocId'] ?? map['residenceId']),
      residenceName:
          _asNullableString(map['residenceName'] ?? map['residenceNom']),
      floors: map['floors'] == null ? null : _asInt(map['floors']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'docId': docId,
      'name': name,
      'residenceDocId': residenceDocId,
      'residenceName': residenceName,
      'floors': floors,
    };
  }
}

class AppartementModel {
  const AppartementModel({
    required this.id,
    required this.numero,
    required this.surface,
    required this.nombrePieces,
    required this.etage,
    this.batimentDocId,
    this.batimentName,
    this.residenceDocId,
    this.residenceName,
    required this.type,
    required this.statut,
    required this.chargesMensuelles,
    required this.quotePart,
    this.proprietaireId,
    this.locataireId,
    this.hasParking = false,
    this.parkingIds = const [],
    this.hasAscenseur = false,
    this.caracteristiques = const [],
    this.createdAt,
    this.createdBy,
  });

  final String id;
  final String numero;
  final double surface;
  final int nombrePieces;
  final int etage;
  final String? batimentDocId;
  final String? batimentName;
  final String? residenceDocId;
  final String? residenceName;
  final AppartementType type;
  final AppartementStatus statut;
  final double chargesMensuelles;
  final double quotePart;
  final String? proprietaireId;
  final String? locataireId;
  final bool hasParking;
  final List<String> parkingIds;
  final bool hasAscenseur;
  final List<String> caracteristiques;
  final DateTime? createdAt;
  final String? createdBy;

  factory AppartementModel.fromMap(Map<String, dynamic> map, {String id = ''}) {
    return AppartementModel(
      id: id.isNotEmpty ? id : _asString(map['docId'] ?? map['id']),
      numero: _asString(map['numero']),
      surface: _asDouble(map['surface']),
      nombrePieces: _asInt(map['nombrePieces'] ?? map['nombre_pieces']),
      etage: _asInt(map['etage']),
      batimentDocId:
          _asNullableString(map['batimentDocId'] ?? map['batimentId']),
      batimentName:
          _asNullableString(map['batimentName'] ?? map['batimentNom']),
      residenceDocId:
          _asNullableString(map['residenceDocId'] ?? map['residenceId']),
      residenceName:
          _asNullableString(map['residenceName'] ?? map['residenceNom']),
      type: _parseType(map['type']),
      statut: _parseStatus(map['statut']),
      chargesMensuelles:
          _asDouble(map['chargesMensuelles'] ?? map['charges_mensuelles']),
      quotePart: _asDouble(map['quotePart'] ?? map['quote_part']),
      proprietaireId: _asNullableString(map['proprietaireId']),
      locataireId: _asNullableString(map['locataireId']),
      hasParking: _asBool(map['hasParking']),
      parkingIds: _asStringList(map['parkingIds']),
      hasAscenseur: _asBool(map['hasAscenseur']),
      caracteristiques: _asStringList(map['caracteristiques']),
      createdAt: _asDate(map['createdAt']),
      createdBy: _asNullableString(map['createdBy']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'docId': id,
      'numero': numero,
      'surface': surface,
      'nombrePieces': nombrePieces,
      'etage': etage,
      'batimentDocId': batimentDocId,
      'batimentName': batimentName,
      'residenceDocId': residenceDocId,
      'residenceName': residenceName,
      'type': _typeToString(type),
      'statut': _statusToString(statut),
      'chargesMensuelles': chargesMensuelles,
      'quotePart': quotePart,
      'proprietaireId': proprietaireId,
      'locataireId': locataireId,
      'hasParking': hasParking,
      'parkingIds': parkingIds,
      'hasAscenseur': hasAscenseur,
      'caracteristiques': caracteristiques,
      'createdAt': createdAt?.toIso8601String(),
      'createdBy': createdBy,
    };
  }

  AppartementModel copyWith({
    String? id,
    String? numero,
    double? surface,
    int? nombrePieces,
    int? etage,
    String? batimentDocId,
    String? batimentName,
    String? residenceDocId,
    String? residenceName,
    AppartementType? type,
    AppartementStatus? statut,
    double? chargesMensuelles,
    double? quotePart,
    String? proprietaireId,
    String? locataireId,
    bool? hasParking,
    List<String>? parkingIds,
    bool? hasAscenseur,
    List<String>? caracteristiques,
    DateTime? createdAt,
    String? createdBy,
  }) {
    return AppartementModel(
      id: id ?? this.id,
      numero: numero ?? this.numero,
      surface: surface ?? this.surface,
      nombrePieces: nombrePieces ?? this.nombrePieces,
      etage: etage ?? this.etage,
      batimentDocId: batimentDocId ?? this.batimentDocId,
      batimentName: batimentName ?? this.batimentName,
      residenceDocId: residenceDocId ?? this.residenceDocId,
      residenceName: residenceName ?? this.residenceName,
      type: type ?? this.type,
      statut: statut ?? this.statut,
      chargesMensuelles: chargesMensuelles ?? this.chargesMensuelles,
      quotePart: quotePart ?? this.quotePart,
      proprietaireId: proprietaireId ?? this.proprietaireId,
      locataireId: locataireId ?? this.locataireId,
      hasParking: hasParking ?? this.hasParking,
      parkingIds: parkingIds ?? this.parkingIds,
      hasAscenseur: hasAscenseur ?? this.hasAscenseur,
      caracteristiques: caracteristiques ?? this.caracteristiques,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
    );
  }

  static AppartementType _parseType(dynamic value) {
    final raw = _asString(value).toUpperCase();
    switch (raw) {
      case 'T1':
        return AppartementType.t1;
      case 'T2':
        return AppartementType.t2;
      case 'T3':
        return AppartementType.t3;
      case 'T4':
        return AppartementType.t4;
      case 'T5':
        return AppartementType.t5;
      case 'DUPLEX':
        return AppartementType.duplex;
      case 'STUDIO':
        return AppartementType.studio;
      case 'MAISONETTE':
        return AppartementType.maisonette;
      default:
        return AppartementType.t2;
    }
  }

  static AppartementStatus _parseStatus(dynamic value) {
    final raw = _normalize(_asString(value));
    if (raw == 'vacant') return AppartementStatus.vacant;
    if (raw == 'enrenovation') return AppartementStatus.enRenovation;
    return AppartementStatus.occupe;
  }

  static String _typeToString(AppartementType type) {
    switch (type) {
      case AppartementType.t1:
        return 'T1';
      case AppartementType.t2:
        return 'T2';
      case AppartementType.t3:
        return 'T3';
      case AppartementType.t4:
        return 'T4';
      case AppartementType.t5:
        return 'T5';
      case AppartementType.duplex:
        return 'Duplex';
      case AppartementType.studio:
        return 'Studio';
      case AppartementType.maisonette:
        return 'Maisonette';
    }
  }

  static String _statusToString(AppartementStatus status) {
    switch (status) {
      case AppartementStatus.occupe:
        return 'occupé';
      case AppartementStatus.vacant:
        return 'vacant';
      case AppartementStatus.enRenovation:
        return 'en_renovation';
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

String _normalize(String value) {
  return value
      .toLowerCase()
      .replaceAll('é', 'e')
      .replaceAll('è', 'e')
      .replaceAll('_', '')
      .replaceAll(' ', '');
}
