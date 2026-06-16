import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

// ============================================================================
// ENUMS
// ============================================================================

enum ChargeType { fixe, travaux, variable }

enum ChargeScope { all, building, apartment, parking, ascenseur }

enum ChargeStatus { active, terminee, suspendue, planifiee }

// ============================================================================
// CONSTANTES UI
// ============================================================================

const Map<ChargeType, String> CHARGE_TYPE_LABELS = {
  ChargeType.fixe: 'Fixe',
  ChargeType.travaux: 'Travaux',
  ChargeType.variable: 'Variable',
};

const Map<ChargeType, IconData> CHARGE_TYPE_ICONS = {
  ChargeType.fixe: Icons.receipt,
  ChargeType.travaux: Icons.construction,
  ChargeType.variable: Icons.water_drop,
};

const Map<ChargeType, Color> CHARGE_TYPE_COLORS = {
  ChargeType.fixe: Colors.green,
  ChargeType.travaux: Colors.orange,
  ChargeType.variable: Colors.blue,
};

const Map<ChargeStatus, String> CHARGE_STATUS_LABELS = {
  ChargeStatus.active: 'Active',
  ChargeStatus.terminee: 'Terminée',
  ChargeStatus.suspendue: 'Suspendue',
  ChargeStatus.planifiee: 'Planifiée',
};

const Map<ChargeStatus, Color> CHARGE_STATUS_COLORS = {
  ChargeStatus.active: Colors.green,
  ChargeStatus.terminee: Colors.blue,
  ChargeStatus.suspendue: Colors.orange,
  ChargeStatus.planifiee: Colors.purple,
};

// ============================================================================
// MODÈLE PRINCIPAL
// ============================================================================

class ChargeModel {
  final String id;
  final String libelle;
  final String? description;
  final ChargeType type;
  final String categorie;
  final double montant;
  final String uniteMontant;
  final DateTime dateDebut;
  final DateTime? dateFin;
  final int? dureeMois;
  final String frequence;
  final String modeRepartition;
  final ChargeStatus statut;
  final ChargeScope scope;
  final List<String> buildingIds;
  final List<String> apartmentIds;
  final List<int> floors;
  final bool applicableParking;
  final List<String> parkingIds;
  final String? notes;
  final String? residenceId;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const ChargeModel({
    required this.id,
    required this.libelle,
    this.description,
    required this.type,
    required this.categorie,
    required this.montant,
    required this.uniteMontant,
    required this.dateDebut,
    this.dateFin,
    this.dureeMois,
    required this.frequence,
    required this.modeRepartition,
    required this.statut,
    required this.scope,
    this.buildingIds = const [],
    this.apartmentIds = const [],
    this.floors = const [],
    this.applicableParking = false,
    this.parkingIds = const [],
    this.notes,
    this.residenceId,
    required this.createdAt,
    this.updatedAt,
  });

  // ==========================================================================
  // FACTORY METHODS
  // ==========================================================================

  factory ChargeModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    // Parsing sécurisé avec fallbacks
    final typeRaw = data['type_charge'] ?? data['type'];
    final statutRaw = data['statut'] ?? data['status'];
    final scopeRaw = data['scope'];

    return ChargeModel(
      id: doc.id,
      libelle: data['libelle'] ?? '',
      description: data['description'],
      type: _parseType(typeRaw?.toString().toUpperCase() ?? 'FIXE'),
      categorie: data['categorie'] ?? 'COURANTE',
      montant: (data['montant'] ?? 0).toDouble(),
      uniteMontant: data['unite_montant'] ?? 'MENSUEL',
      dateDebut: _toDateTime(data['date_debut']) ?? DateTime.now(),
      dateFin: _toDateTime(data['date_fin']),
      dureeMois: data['duree_mois'],
      frequence: data['frequence'] ?? 'MENSUELLE',
      modeRepartition: data['mode_repartition'] ?? 'TANTIEMES',
      statut: _parseStatus(statutRaw?.toString().toUpperCase() ?? 'ACTIVE'),
      scope: _parseScope(scopeRaw?.toString().toLowerCase() ?? 'all'),
      buildingIds: _toStringList(data['buildingIds']),
      apartmentIds: _toStringList(data['apartmentIds']),
      floors: _toIntList(data['floors']),
      applicableParking: data['applicable_parking'] ?? false,
      parkingIds: _toStringList(data['parkingIds']),
      notes: data['notes'],
      residenceId: data['residenceId'],
      createdAt: _toDateTime(data['createdAt']) ?? DateTime.now(),
      updatedAt: _toDateTime(data['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'libelle': libelle,
      'description': description,
      'type_charge': _typeToString(type),
      'categorie': categorie,
      'montant': montant,
      'unite_montant': uniteMontant,
      'date_debut': Timestamp.fromDate(dateDebut),
      'date_fin': dateFin != null ? Timestamp.fromDate(dateFin!) : null,
      'duree_mois': dureeMois,
      'frequence': frequence,
      'mode_repartition': modeRepartition,
      'statut': _statusToString(statut),
      'scope': _scopeToString(scope),
      'buildingIds': buildingIds,
      'apartmentIds': apartmentIds,
      'floors': floors,
      'applicable_parking': applicableParking,
      'parkingIds': parkingIds,
      'notes': notes,
      'residenceId': residenceId,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  // ==========================================================================
  // COPY WITH
  // ==========================================================================

  ChargeModel copyWith({
    String? id,
    String? libelle,
    String? description,
    ChargeType? type,
    String? categorie,
    double? montant,
    String? uniteMontant,
    DateTime? dateDebut,
    DateTime? dateFin,
    int? dureeMois,
    String? frequence,
    String? modeRepartition,
    ChargeStatus? statut,
    ChargeScope? scope,
    List<String>? buildingIds,
    List<String>? apartmentIds,
    List<int>? floors,
    bool? applicableParking,
    List<String>? parkingIds,
    String? notes,
    String? residenceId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ChargeModel(
      id: id ?? this.id,
      libelle: libelle ?? this.libelle,
      description: description ?? this.description,
      type: type ?? this.type,
      categorie: categorie ?? this.categorie,
      montant: montant ?? this.montant,
      uniteMontant: uniteMontant ?? this.uniteMontant,
      dateDebut: dateDebut ?? this.dateDebut,
      dateFin: dateFin ?? this.dateFin,
      dureeMois: dureeMois ?? this.dureeMois,
      frequence: frequence ?? this.frequence,
      modeRepartition: modeRepartition ?? this.modeRepartition,
      statut: statut ?? this.statut,
      scope: scope ?? this.scope,
      buildingIds: buildingIds ?? this.buildingIds,
      apartmentIds: apartmentIds ?? this.apartmentIds,
      floors: floors ?? this.floors,
      applicableParking: applicableParking ?? this.applicableParking,
      parkingIds: parkingIds ?? this.parkingIds,
      notes: notes ?? this.notes,
      residenceId: residenceId ?? this.residenceId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // ==========================================================================
  // GETTERS UI
  // ==========================================================================

  String get typeLabel => CHARGE_TYPE_LABELS[type]!;
  IconData get typeIcon => CHARGE_TYPE_ICONS[type]!;
  Color get typeColor => CHARGE_TYPE_COLORS[type]!;

  String get statutLabel => CHARGE_STATUS_LABELS[statut]!;
  Color get statutColor => CHARGE_STATUS_COLORS[statut]!;

  String get formattedMontant => '${montant.toStringAsFixed(2)} DT';
  String get formattedDateDebut => _formatDate(dateDebut);
  String get formattedDateFin => dateFin != null ? _formatDate(dateFin!) : '—';
  String get formattedDuree => dureeMois != null ? '$dureeMois mois' : '—';

  String get periodeLabel {
    if (dateFin == null) return 'Depuis le ${_formatDate(dateDebut)}';
    return '${_formatDate(dateDebut)} → ${_formatDate(dateFin!)}';
  }

  String get scopeLabel {
    switch (scope) {
      case ChargeScope.all:
        return 'Toute la résidence';
      case ChargeScope.building:
        return 'Bâtiment(s) sélectionné(s)';
      case ChargeScope.apartment:
        return 'Appartement(s) sélectionné(s)';
      case ChargeScope.parking:
        return 'Uniquement parkings';
      case ChargeScope.ascenseur:
        return 'Uniquement ascenseur';
    }
  }

  bool get estActive => statut == ChargeStatus.active;
  bool get estTerminee => statut == ChargeStatus.terminee;
  bool get estSuspendue => statut == ChargeStatus.suspendue;
  bool get estPlanifiee => statut == ChargeStatus.planifiee;

  // ==========================================================================
  // HELPERS STATIQUES
  // ==========================================================================

  static ChargeType _parseType(String value) {
    switch (value) {
      case 'FIXE':
        return ChargeType.fixe;
      case 'TRAVAUX':
        return ChargeType.travaux;
      case 'VARIABLE':
        return ChargeType.variable;
      default:
        return ChargeType.fixe;
    }
  }

  static ChargeStatus _parseStatus(String value) {
    switch (value) {
      case 'ACTIVE':
        return ChargeStatus.active;
      case 'TERMINE':
      case 'TERMINEE':
        return ChargeStatus.terminee;
      case 'SUSPENDUE':
        return ChargeStatus.suspendue;
      case 'PLANIFIEE':
        return ChargeStatus.planifiee;
      default:
        return ChargeStatus.active;
    }
  }

  static ChargeScope _parseScope(String value) {
    switch (value.toLowerCase()) {
      case 'building':
        return ChargeScope.building;
      case 'apartment':
        return ChargeScope.apartment;
      case 'parking':
        return ChargeScope.parking;
      case 'ascenseur':
        return ChargeScope.ascenseur;
      default:
        return ChargeScope.all;
    }
  }

  static String _typeToString(ChargeType type) {
    switch (type) {
      case ChargeType.fixe:
        return 'FIXE';
      case ChargeType.travaux:
        return 'TRAVAUX';
      case ChargeType.variable:
        return 'VARIABLE';
    }
  }

  static String _statusToString(ChargeStatus status) {
    switch (status) {
      case ChargeStatus.active:
        return 'ACTIVE';
      case ChargeStatus.terminee:
        return 'TERMINEE';
      case ChargeStatus.suspendue:
        return 'SUSPENDUE';
      case ChargeStatus.planifiee:
        return 'PLANIFIEE';
    }
  }

  static String _scopeToString(ChargeScope scope) {
    switch (scope) {
      case ChargeScope.all:
        return 'all';
      case ChargeScope.building:
        return 'building';
      case ChargeScope.apartment:
        return 'apartment';
      case ChargeScope.parking:
        return 'parking';
      case ChargeScope.ascenseur:
        return 'ascenseur';
    }
  }

  static List<String> _toStringList(dynamic value) {
    if (value is List) {
      return value.map((e) => e.toString()).toList();
    }
    return [];
  }

  static List<int> _toIntList(dynamic value) {
    if (value is List) {
      return value.map((e) => (e as num).toInt()).toList();
    }
    return [];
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
}
