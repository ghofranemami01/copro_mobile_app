import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

// ============================================================================
// ENUMS
// ============================================================================

enum DepenseStatut {
  prevue, // PREVUE - Planifiée mais non encore engagée
  engagee, // ENGAGEE - Validée, va être payée
  payee, // PAYEE - Payée
  annulee, // ANNULEE - Annulée
}

enum DepenseCategorie {
  chargesCommunes, // Gardien, entretien, ascenseur...
  travaux, // Travaux ponctuels
  fournitures, // Achats divers
  assurance, // Primes d'assurance
  administration, // Frais de gestion, honoraires
  autre,
}

enum DepenseModePaiement {
  virement,
  cheque,
  especes,
  prelevement,
}

// ============================================================================
// CONSTANTES POUR L'UI
// ============================================================================

const Map<DepenseStatut, String> DEPENSE_STATUT_LABELS = {
  DepenseStatut.prevue: 'Prévue',
  DepenseStatut.engagee: 'Engagée',
  DepenseStatut.payee: 'Payée',
  DepenseStatut.annulee: 'Annulée',
};

const Map<DepenseStatut, Color> DEPENSE_STATUT_COLORS = {
  DepenseStatut.prevue: Colors.blue,
  DepenseStatut.engagee: Colors.orange,
  DepenseStatut.payee: Colors.green,
  DepenseStatut.annulee: Colors.grey,
};

const Map<DepenseCategorie, String> DEPENSE_CATEGORIE_LABELS = {
  DepenseCategorie.chargesCommunes: 'Charges communes',
  DepenseCategorie.travaux: 'Travaux',
  DepenseCategorie.fournitures: 'Fournitures',
  DepenseCategorie.assurance: 'Assurance',
  DepenseCategorie.administration: 'Administration',
  DepenseCategorie.autre: 'Autre',
};

const Map<DepenseCategorie, IconData> DEPENSE_CATEGORIE_ICONS = {
  DepenseCategorie.chargesCommunes: Icons.apartment,
  DepenseCategorie.travaux: Icons.construction,
  DepenseCategorie.fournitures: Icons.inventory,
  DepenseCategorie.assurance: Icons.security,
  DepenseCategorie.administration: Icons.admin_panel_settings,
  DepenseCategorie.autre: Icons.category,
};

const Map<DepenseModePaiement, String> DEPENSE_MODE_PAIEMENT_LABELS = {
  DepenseModePaiement.virement: 'Virement',
  DepenseModePaiement.cheque: 'Chèque',
  DepenseModePaiement.especes: 'Espèces',
  DepenseModePaiement.prelevement: 'Prélèvement',
};

// ============================================================================
// MODÈLE PRINCIPAL
// ============================================================================

class DepenseModel {
  final String? id;

  // Informations de base
  final String libelle;
  final String? description;
  final DepenseCategorie categorie;
  final double montant;
  final DepenseStatut statut;

  // Dates
  final DateTime? datePrevue;
  final DateTime? dateReelle;
  final DateTime dateCreation;

  // Paiement
  final DepenseModePaiement? modePaiement;
  final String? reference;
  final String? beneficiaire;

  // Documents
  final String? factureUrl;
  final String? factureNumero;
  final String? cloudinaryId;

  // Liens
  final String? budgetLigneId;
  final String? travailId;
  final String? chargeId;

  // Approbation
  final String? validePar;
  final String? valideParNom;
  final DateTime? dateValidation;
  final String? motifRejet;

  // Métadonnées
  final String? createdBy;
  final DateTime? updatedAt;

  // Résidence (pour filtrage)
  final String? residenceId;

  DepenseModel({
    this.id,
    required this.libelle,
    this.description,
    required this.categorie,
    required this.montant,
    required this.statut,
    this.datePrevue,
    this.dateReelle,
    required this.dateCreation,
    this.modePaiement,
    this.reference,
    this.beneficiaire,
    this.factureUrl,
    this.factureNumero,
    this.cloudinaryId,
    this.budgetLigneId,
    this.travailId,
    this.chargeId,
    this.validePar,
    this.valideParNom,
    this.dateValidation,
    this.motifRejet,
    this.createdBy,
    this.updatedAt,
    this.residenceId,
  });

  // ==========================================================================
  // FACTORY METHODS
  // ==========================================================================

  factory DepenseModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return DepenseModel(
      id: doc.id,
      libelle: data['libelle'] ?? '',
      description: data['description'],
      categorie: _parseCategorie(data['categorie']),
      montant: (data['montant'] ?? 0).toDouble(),
      statut: _parseStatut(data['statut']),
      datePrevue: _toDateTime(data['datePrevue']),
      dateReelle: _toDateTime(data['dateReelle']),
      dateCreation: _toDateTime(data['dateCreation'] ?? data['createdAt']) ??
          DateTime.now(),
      modePaiement: _parseModePaiement(data['modePaiement']),
      reference: data['reference'],
      beneficiaire: data['beneficiaire'],
      factureUrl: data['factureUrl'],
      factureNumero: data['factureNumero'],
      cloudinaryId: data['cloudinaryId'],
      budgetLigneId: data['budgetLigneId'],
      travailId: data['travailId'],
      chargeId: data['chargeId'],
      validePar: data['validePar'],
      valideParNom: data['valideParNom'],
      dateValidation: _toDateTime(data['dateValidation']),
      motifRejet: data['motifRejet'],
      createdBy: data['createdBy'],
      updatedAt: _toDateTime(data['updatedAt']),
      residenceId: data['residenceId'],
    );
  }

  Map<String, dynamic> toMap({bool isUpdate = false}) {
    final map = <String, dynamic>{
      'libelle': libelle,
      'description': description,
      'categorie': _categorieToString(categorie),
      'montant': montant,
      'statut': _statutToString(statut),
      'datePrevue': datePrevue != null ? Timestamp.fromDate(datePrevue!) : null,
      'dateReelle': dateReelle != null ? Timestamp.fromDate(dateReelle!) : null,
      'modePaiement':
          modePaiement != null ? _modePaiementToString(modePaiement!) : null,
      'reference': reference,
      'beneficiaire': beneficiaire,
      'factureUrl': factureUrl,
      'factureNumero': factureNumero,
      'cloudinaryId': cloudinaryId,
      'budgetLigneId': budgetLigneId,
      'travailId': travailId,
      'chargeId': chargeId,
      'validePar': validePar,
      'valideParNom': valideParNom,
      'dateValidation':
          dateValidation != null ? Timestamp.fromDate(dateValidation!) : null,
      'motifRejet': motifRejet,
      'createdBy': createdBy,
      'residenceId': residenceId,
    };

    if (!isUpdate) {
      map['dateCreation'] = FieldValue.serverTimestamp();
      map['createdAt'] = FieldValue.serverTimestamp();
    }
    map['updatedAt'] = FieldValue.serverTimestamp();

    return map;
  }

  // ==========================================================================
  // COPY WITH (pour les mises à jour)
  // ==========================================================================

  DepenseModel copyWith({
    String? id,
    String? libelle,
    String? description,
    DepenseCategorie? categorie,
    double? montant,
    DepenseStatut? statut,
    DateTime? datePrevue,
    DateTime? dateReelle,
    DateTime? dateCreation,
    DepenseModePaiement? modePaiement,
    String? reference,
    String? beneficiaire,
    String? factureUrl,
    String? factureNumero,
    String? cloudinaryId,
    String? budgetLigneId,
    String? travailId,
    String? chargeId,
    String? validePar,
    String? valideParNom,
    DateTime? dateValidation,
    String? motifRejet,
    String? createdBy,
    DateTime? updatedAt,
    String? residenceId,
  }) {
    return DepenseModel(
      id: id ?? this.id,
      libelle: libelle ?? this.libelle,
      description: description ?? this.description,
      categorie: categorie ?? this.categorie,
      montant: montant ?? this.montant,
      statut: statut ?? this.statut,
      datePrevue: datePrevue ?? this.datePrevue,
      dateReelle: dateReelle ?? this.dateReelle,
      dateCreation: dateCreation ?? this.dateCreation,
      modePaiement: modePaiement ?? this.modePaiement,
      reference: reference ?? this.reference,
      beneficiaire: beneficiaire ?? this.beneficiaire,
      factureUrl: factureUrl ?? this.factureUrl,
      factureNumero: factureNumero ?? this.factureNumero,
      cloudinaryId: cloudinaryId ?? this.cloudinaryId,
      budgetLigneId: budgetLigneId ?? this.budgetLigneId,
      travailId: travailId ?? this.travailId,
      chargeId: chargeId ?? this.chargeId,
      validePar: validePar ?? this.validePar,
      valideParNom: valideParNom ?? this.valideParNom,
      dateValidation: dateValidation ?? this.dateValidation,
      motifRejet: motifRejet ?? this.motifRejet,
      createdBy: createdBy ?? this.createdBy,
      updatedAt: updatedAt ?? this.updatedAt,
      residenceId: residenceId ?? this.residenceId,
    );
  }

  // ==========================================================================
  // GETTERS UI
  // ==========================================================================

  String get statutLabel => DEPENSE_STATUT_LABELS[statut]!;
  Color get statutColor => DEPENSE_STATUT_COLORS[statut]!;
  String get categorieLabel => DEPENSE_CATEGORIE_LABELS[categorie]!;
  IconData get categorieIcon => DEPENSE_CATEGORIE_ICONS[categorie]!;
  String get modePaiementLabel =>
      modePaiement != null ? DEPENSE_MODE_PAIEMENT_LABELS[modePaiement]! : '—';
  String get formattedMontant => '${montant.toStringAsFixed(2)} DT';
  String get formattedDateReelle =>
      dateReelle != null ? _formatDate(dateReelle!) : '—';
  String get formattedDatePrevue =>
      datePrevue != null ? _formatDate(datePrevue!) : '—';
  String get formattedDateCreation => _formatDateTime(dateCreation);
  DateTime get createdAt => dateCreation;

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _formatDateTime(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  // ==========================================================================
  // HELPERS STATIQUES
  // ==========================================================================

  static DepenseCategorie _parseCategorie(String? value) {
    switch (value) {
      case 'CHARGES_COMMUNES':
        return DepenseCategorie.chargesCommunes;
      case 'TRAVAUX':
        return DepenseCategorie.travaux;
      case 'FOURNITURES':
        return DepenseCategorie.fournitures;
      case 'ASSURANCE':
        return DepenseCategorie.assurance;
      case 'ADMINISTRATION':
        return DepenseCategorie.administration;
      default:
        return DepenseCategorie.autre;
    }
  }

  static DepenseStatut _parseStatut(String? value) {
    switch (value) {
      case 'PREVUE':
        return DepenseStatut.prevue;
      case 'ENGAGEE':
        return DepenseStatut.engagee;
      case 'PAYEE':
        return DepenseStatut.payee;
      case 'ANNULEE':
        return DepenseStatut.annulee;
      default:
        return DepenseStatut.prevue;
    }
  }

  static DepenseModePaiement? _parseModePaiement(String? value) {
    switch (value) {
      case 'VIREMENT':
        return DepenseModePaiement.virement;
      case 'CHEQUE':
        return DepenseModePaiement.cheque;
      case 'ESPECES':
        return DepenseModePaiement.especes;
      case 'PRELEVEMENT':
        return DepenseModePaiement.prelevement;
      default:
        return null;
    }
  }

  static String _categorieToString(DepenseCategorie cat) {
    switch (cat) {
      case DepenseCategorie.chargesCommunes:
        return 'CHARGES_COMMUNES';
      case DepenseCategorie.travaux:
        return 'TRAVAUX';
      case DepenseCategorie.fournitures:
        return 'FOURNITURES';
      case DepenseCategorie.assurance:
        return 'ASSURANCE';
      case DepenseCategorie.administration:
        return 'ADMINISTRATION';
      case DepenseCategorie.autre:
        return 'AUTRE';
    }
  }

  static String _statutToString(DepenseStatut statut) {
    switch (statut) {
      case DepenseStatut.prevue:
        return 'PREVUE';
      case DepenseStatut.engagee:
        return 'ENGAGEE';
      case DepenseStatut.payee:
        return 'PAYEE';
      case DepenseStatut.annulee:
        return 'ANNULEE';
    }
  }

  static String _modePaiementToString(DepenseModePaiement mode) {
    switch (mode) {
      case DepenseModePaiement.virement:
        return 'VIREMENT';
      case DepenseModePaiement.cheque:
        return 'CHEQUE';
      case DepenseModePaiement.especes:
        return 'ESPECES';
      case DepenseModePaiement.prelevement:
        return 'PRELEVEMENT';
    }
  }

  static DateTime? _toDateTime(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}

// ============================================================================
// STATISTIQUES
// ============================================================================

class DepenseStats {
  final double totalPaye; // Total des dépenses PAYEES
  final double totalEngage; // Total des dépenses ENGAGEES
  final double totalPrevu; // Total des dépenses PREVUES
  final int total; // Nombre total de dépenses

  DepenseStats({
    required this.totalPaye,
    required this.totalEngage,
    required this.totalPrevu,
    required this.total,
  });

  double get totalGeneral => totalPaye + totalEngage + totalPrevu;

  factory DepenseStats.empty() => DepenseStats(
        totalPaye: 0,
        totalEngage: 0,
        totalPrevu: 0,
        total: 0,
      );
}
