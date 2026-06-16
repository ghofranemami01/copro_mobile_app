enum ParkingStatus { libre, occupee, reservee, maintenance, horsService }

enum ParkingType { standard, pmr, electrique, moto, visiteur }

class ParkingOccupantModel {
  const ParkingOccupantModel({
    this.userId,
    required this.userName,
    this.userEmail,
    this.phone,
    this.vehiclePlate,
    this.vehicleModel,
    this.startedAt,
  });

  final String? userId;
  final String userName;
  final String? userEmail;
  final String? phone;
  final String? vehiclePlate;
  final String? vehicleModel;
  final DateTime? startedAt;

  factory ParkingOccupantModel.fromMap(Map<String, dynamic> map) {
    return ParkingOccupantModel(
      userId: _asNullableString(map['userId']),
      userName: _asString(map['userName'] ?? map['name']),
      userEmail: _asNullableString(map['userEmail'] ?? map['email']),
      phone: _asNullableString(map['phone']),
      vehiclePlate: _asNullableString(map['vehiclePlate']),
      vehicleModel: _asNullableString(map['vehicleModel']),
      startedAt: _asDate(map['startedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userName': userName,
      'userEmail': userEmail,
      'phone': phone,
      'vehiclePlate': vehiclePlate,
      'vehicleModel': vehicleModel,
      'startedAt': startedAt?.toIso8601String(),
    };
  }
}

class ParkingModel {
  const ParkingModel({
    required this.id,
    required this.code,
    required this.bloc,
    required this.level,
    required this.spotNumber,
    this.type = ParkingType.standard,
    this.status = ParkingStatus.libre,
    this.residenceId,
    this.residenceName,
    this.batimentId,
    this.batimentName,
    this.assignedToAppartementId,
    this.assignedToAppartementNumero,
    this.notes,
    this.occupant,
    this.createdAt,
    this.updatedAt,
    this.createdBy,
    this.updatedBy,
  });

  final String id;
  final String code;
  final String bloc;
  final int level;
  final int spotNumber;
  final ParkingType type;
  final ParkingStatus status;
  final String? residenceId;
  final String? residenceName;
  final String? batimentId;
  final String? batimentName;
  final String? assignedToAppartementId;
  final String? assignedToAppartementNumero;
  final String? notes;
  final ParkingOccupantModel? occupant;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? createdBy;
  final String? updatedBy;

  factory ParkingModel.fromMap(Map<String, dynamic> map, {String id = ''}) {
    return ParkingModel(
      id: id.isNotEmpty ? id : _asString(map['id'] ?? map['docId']),
      code: _asString(map['code']),
      bloc: _asString(map['bloc']),
      level: _asInt(map['level']),
      spotNumber: _asInt(map['spotNumber']),
      type: _parseType(map['type']),
      status: _parseStatus(map['status']),
      residenceId: _asNullableString(map['residenceId']),
      residenceName: _asNullableString(map['residenceName']),
      batimentId: _asNullableString(map['batimentId']),
      batimentName: _asNullableString(map['batimentName']),
      assignedToAppartementId:
          _asNullableString(map['assignedToAppartementId']),
      assignedToAppartementNumero:
          _asNullableString(map['assignedToAppartementNumero']),
      notes: _asNullableString(map['notes']),
      occupant: _asParkingOccupant(map['occupant']),
      createdAt: _asDate(map['createdAt']),
      updatedAt: _asDate(map['updatedAt']),
      createdBy: _asNullableString(map['createdBy']),
      updatedBy: _asNullableString(map['updatedBy']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'code': code,
      'bloc': bloc,
      'level': level,
      'spotNumber': spotNumber,
      'type': _typeToString(type),
      'status': _statusToString(status),
      'residenceId': residenceId,
      'residenceName': residenceName,
      'batimentId': batimentId,
      'batimentName': batimentName,
      'assignedToAppartementId': assignedToAppartementId,
      'assignedToAppartementNumero': assignedToAppartementNumero,
      'notes': notes,
      'occupant': occupant?.toMap(),
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'createdBy': createdBy,
      'updatedBy': updatedBy,
    };
  }

  ParkingModel copyWith({
    String? id,
    String? code,
    String? bloc,
    int? level,
    int? spotNumber,
    ParkingType? type,
    ParkingStatus? status,
    String? residenceId,
    String? residenceName,
    String? batimentId,
    String? batimentName,
    String? assignedToAppartementId,
    String? assignedToAppartementNumero,
    String? notes,
    ParkingOccupantModel? occupant,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    String? updatedBy,
  }) {
    return ParkingModel(
      id: id ?? this.id,
      code: code ?? this.code,
      bloc: bloc ?? this.bloc,
      level: level ?? this.level,
      spotNumber: spotNumber ?? this.spotNumber,
      type: type ?? this.type,
      status: status ?? this.status,
      residenceId: residenceId ?? this.residenceId,
      residenceName: residenceName ?? this.residenceName,
      batimentId: batimentId ?? this.batimentId,
      batimentName: batimentName ?? this.batimentName,
      assignedToAppartementId:
          assignedToAppartementId ?? this.assignedToAppartementId,
      assignedToAppartementNumero:
          assignedToAppartementNumero ?? this.assignedToAppartementNumero,
      notes: notes ?? this.notes,
      occupant: occupant ?? this.occupant,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }

  static ParkingType _parseType(dynamic value) {
    final raw = _asString(value).toUpperCase();
    switch (raw) {
      case 'PMR':
        return ParkingType.pmr;
      case 'ELECTRIQUE':
        return ParkingType.electrique;
      case 'MOTO':
        return ParkingType.moto;
      case 'VISITEUR':
        return ParkingType.visiteur;
      default:
        return ParkingType.standard;
    }
  }

  static ParkingStatus _parseStatus(dynamic value) {
    final raw = _asString(value).toUpperCase();
    switch (raw) {
      case 'OCCUPEE':
        return ParkingStatus.occupee;
      case 'RESERVEE':
        return ParkingStatus.reservee;
      case 'MAINTENANCE':
        return ParkingStatus.maintenance;
      case 'HORS_SERVICE':
        return ParkingStatus.horsService;
      default:
        return ParkingStatus.libre;
    }
  }

  static String _typeToString(ParkingType type) {
    switch (type) {
      case ParkingType.standard:
        return 'STANDARD';
      case ParkingType.pmr:
        return 'PMR';
      case ParkingType.electrique:
        return 'ELECTRIQUE';
      case ParkingType.moto:
        return 'MOTO';
      case ParkingType.visiteur:
        return 'VISITEUR';
    }
  }

  static String _statusToString(ParkingStatus status) {
    switch (status) {
      case ParkingStatus.libre:
        return 'LIBRE';
      case ParkingStatus.occupee:
        return 'OCCUPEE';
      case ParkingStatus.reservee:
        return 'RESERVEE';
      case ParkingStatus.maintenance:
        return 'MAINTENANCE';
      case ParkingStatus.horsService:
        return 'HORS_SERVICE';
    }
  }
}

const Map<ParkingStatus, String> parkingStatusLabels = {
  ParkingStatus.libre: 'Libre',
  ParkingStatus.occupee: 'Occupee',
  ParkingStatus.reservee: 'Reservee',
  ParkingStatus.maintenance: 'Maintenance',
  ParkingStatus.horsService: 'Hors service',
};

const Map<ParkingType, String> parkingTypeLabels = {
  ParkingType.standard: 'Standard',
  ParkingType.pmr: 'PMR',
  ParkingType.electrique: 'Electrique',
  ParkingType.moto: 'Moto',
  ParkingType.visiteur: 'Visiteur',
};

String _asString(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  return value.toString();
}

String? _asNullableString(dynamic value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

DateTime? _asDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

ParkingOccupantModel? _asParkingOccupant(dynamic value) {
  if (value is Map<String, dynamic>) {
    return ParkingOccupantModel.fromMap(value);
  }
  return null;
}
