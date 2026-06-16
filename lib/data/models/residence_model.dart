class ResidenceRefModel {
  const ResidenceRefModel({
    required this.docId,
    required this.name,
    this.city,
    this.address,
  });

  final String docId;
  final String name;
  final String? city;
  final String? address;

  factory ResidenceRefModel.fromMap(Map<String, dynamic> map) {
    return ResidenceRefModel(
      docId: _asString(map['docId'] ?? map['id']),
      name: _asString(map['name'] ?? map['nom']),
      city: _asNullableString(map['city'] ?? map['ville']),
      address: _asNullableString(map['address'] ?? map['adresse']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'docId': docId,
      'name': name,
      'city': city,
      'address': address,
    };
  }
}

class ResidenceModel extends ResidenceRefModel {
  const ResidenceModel({
    required super.docId,
    required super.name,
    super.city,
    super.address,
    this.description,
    this.nbBatiments,
    this.nbAppartements,
    this.createdAt,
    this.createdBy,
    this.updatedAt,
  });

  final String? description;
  final int? nbBatiments;
  final int? nbAppartements;
  final DateTime? createdAt;
  final String? createdBy;
  final DateTime? updatedAt;

  String get id => docId;

  factory ResidenceModel.fromMap(Map<String, dynamic> map, {String id = ''}) {
    return ResidenceModel(
      docId: id.isNotEmpty ? id : _asString(map['docId'] ?? map['id']),
      name: _asString(map['name'] ?? map['nom']),
      city: _asNullableString(map['city'] ?? map['ville']),
      address: _asNullableString(map['address'] ?? map['adresse']),
      description: _asNullableString(map['description']),
      nbBatiments:
          map['nbBatiments'] == null ? null : _asInt(map['nbBatiments']),
      nbAppartements:
          map['nbAppartements'] == null ? null : _asInt(map['nbAppartements']),
      createdAt: _asDate(map['createdAt']),
      createdBy: _asNullableString(map['createdBy']),
      updatedAt: _asDate(map['updatedAt']),
    );
  }

  @override
  Map<String, dynamic> toMap() {
    return {
      'docId': docId,
      'name': name,
      'city': city,
      'address': address,
      'description': description,
      'nbBatiments': nbBatiments,
      'nbAppartements': nbAppartements,
      'createdAt': createdAt?.toIso8601String(),
      'createdBy': createdBy,
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  ResidenceModel copyWith({
    String? docId,
    String? name,
    String? city,
    String? address,
    String? description,
    int? nbBatiments,
    int? nbAppartements,
    DateTime? createdAt,
    String? createdBy,
    DateTime? updatedAt,
  }) {
    return ResidenceModel(
      docId: docId ?? this.docId,
      name: name ?? this.name,
      city: city ?? this.city,
      address: address ?? this.address,
      description: description ?? this.description,
      nbBatiments: nbBatiments ?? this.nbBatiments,
      nbAppartements: nbAppartements ?? this.nbAppartements,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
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
