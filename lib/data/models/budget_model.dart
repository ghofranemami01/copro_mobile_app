import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

// ============================================================================
// ENUMS
// ============================================================================

enum BudgetCategorie {
  entretien,
  chargesCommunes,
  travaux,
  assurance,
  administration,
  reserve,
  autre,
}

enum LigneType { depense, recette }

enum LigneStatut { prevu, engage, paye, annule }

enum ReportType { EXCEDENT, DEFICIT, RESTE_ENCAISSER }

enum ReportStatut { EN_ATTENTE, TRANSFERE, ANNULE }

// ============================================================================
// CONSTANTES UI
// ============================================================================

const Map<BudgetCategorie, String> BUDGET_CATEGORIE_LABELS = {
  BudgetCategorie.entretien: 'Entretien',
  BudgetCategorie.chargesCommunes: 'Charges communes',
  BudgetCategorie.travaux: 'Travaux',
  BudgetCategorie.assurance: 'Assurance',
  BudgetCategorie.administration: 'Administration',
  BudgetCategorie.reserve: 'Réserve',
  BudgetCategorie.autre: 'Autre',
};

const Map<BudgetCategorie, IconData> BUDGET_CATEGORIE_ICONS = {
  BudgetCategorie.entretien: Icons.build,
  BudgetCategorie.chargesCommunes: Icons.apartment,
  BudgetCategorie.travaux: Icons.construction,
  BudgetCategorie.assurance: Icons.security,
  BudgetCategorie.administration: Icons.admin_panel_settings,
  BudgetCategorie.reserve: Icons.savings,
  BudgetCategorie.autre: Icons.category,
};

const Map<BudgetCategorie, Color> BUDGET_CATEGORIE_COLORS = {
  BudgetCategorie.entretien: Colors.blue,
  BudgetCategorie.chargesCommunes: Colors.teal,
  BudgetCategorie.travaux: Colors.orange,
  BudgetCategorie.assurance: Colors.purple,
  BudgetCategorie.administration: Colors.indigo,
  BudgetCategorie.reserve: Colors.green,
  BudgetCategorie.autre: Colors.grey,
};

const Map<LigneType, String> LIGNE_TYPE_LABELS = {
  LigneType.depense: 'Dépense',
  LigneType.recette: 'Recette',
};

const Map<LigneStatut, String> LIGNE_STATUT_LABELS = {
  LigneStatut.prevu: 'Prévu',
  LigneStatut.engage: 'Engagé',
  LigneStatut.paye: 'Payé',
  LigneStatut.annule: 'Annulé',
};

const Map<LigneStatut, Color> LIGNE_STATUT_COLORS = {
  LigneStatut.prevu: Colors.blue,
  LigneStatut.engage: Colors.orange,
  LigneStatut.paye: Colors.green,
  LigneStatut.annule: Colors.red,
};

// ============================================================================
// LIGNE BUDGÉTAIRE
// ============================================================================

class LigneBudgetModel {
  final String? id;
  final int annee;
  final int? mois;
  final BudgetCategorie categorie;
  final LigneType type;
  final String libelle;
  final String? description;
  final double montantPrevu;
  final double? montantReel;
  final LigneStatut statut;
  final String? fournisseur;
  final String? reference;
  final String? chargeId;
  final String? chargeCategorieRaw;
  final String? chargeLibelle;
  final DateTime? dateEcheance;
  final DateTime? datePaiement;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const LigneBudgetModel({
    this.id,
    required this.annee,
    this.mois,
    required this.categorie,
    required this.type,
    required this.libelle,
    this.description,
    required this.montantPrevu,
    this.montantReel,
    required this.statut,
    this.fournisseur,
    this.reference,
    this.chargeId,
    this.chargeCategorieRaw,
    this.chargeLibelle,
    this.dateEcheance,
    this.datePaiement,
    this.createdAt,
    this.updatedAt,
  });

  // Firestore → Model
  factory LigneBudgetModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return LigneBudgetModel(
      id: doc.id,
      annee: data['annee'] ?? DateTime.now().year,
      mois: data['mois'],
      categorie: _parseCategorie(data['categorie']),
      type: data['type'] == 'RECETTE' ? LigneType.recette : LigneType.depense,
      libelle: data['libelle'] ?? '',
      description: data['description'],
      montantPrevu: (data['montantPrevu'] ?? 0).toDouble(),
      montantReel: data['montantReel']?.toDouble(),
      statut: _parseStatut(data['statut']),
      fournisseur: data['fournisseur'],
      reference: data['reference'],
      chargeId: data['chargeId'],
      chargeCategorieRaw: data['chargeCategorieRaw'],
      chargeLibelle: data['chargeLibelle'],
      dateEcheance: _toDateTime(data['dateEcheance']),
      datePaiement: _toDateTime(data['datePaiement']),
      createdAt: _toDateTime(data['createdAt']),
      updatedAt: _toDateTime(data['updatedAt']),
    );
  }

  // Model → Map pour Firestore
  Map<String, dynamic> toMap({bool isUpdate = false}) {
    final map = <String, dynamic>{
      'annee': annee,
      'mois': mois,
      'categorie': _categorieToString(categorie),
      'type': type == LigneType.depense ? 'DEPENSE' : 'RECETTE',
      'libelle': libelle,
      'description': description,
      'montantPrevu': montantPrevu,
      'montantReel': montantReel,
      'statut': _statutToString(statut),
      'fournisseur': fournisseur,
      'reference': reference,
      'chargeId': chargeId,
      'chargeCategorieRaw': chargeCategorieRaw,
      'chargeLibelle': chargeLibelle,
      'dateEcheance':
          dateEcheance != null ? Timestamp.fromDate(dateEcheance!) : null,
      'datePaiement':
          datePaiement != null ? Timestamp.fromDate(datePaiement!) : null,
    };

    if (!isUpdate) {
      map['createdAt'] = FieldValue.serverTimestamp();
    }
    map['updatedAt'] = FieldValue.serverTimestamp();

    return map;
  }

  // Getters pour l'UI
  String get categorieLabel => BUDGET_CATEGORIE_LABELS[categorie]!;
  IconData get categorieIcon => BUDGET_CATEGORIE_ICONS[categorie]!;
  Color get categorieColor => BUDGET_CATEGORIE_COLORS[categorie]!;
  String get typeLabel => LIGNE_TYPE_LABELS[type]!;
  String get statutLabel => LIGNE_STATUT_LABELS[statut]!;
  Color get statutColor => LIGNE_STATUT_COLORS[statut]!;
  String get formattedMontantPrevu => '${montantPrevu.toStringAsFixed(2)} DT';
  String get formattedMontantReel =>
      montantReel != null ? '${montantReel!.toStringAsFixed(2)} DT' : '—';

  double get ecart => montantPrevu - (montantReel ?? 0);
  String get formattedEcart =>
      '${ecart >= 0 ? '+' : ''}${ecart.toStringAsFixed(2)} DT';
  Color get ecartColor => ecart >= 0 ? Colors.green : Colors.red;

  String get periodeLabel {
    if (mois == null) return 'Annuel';
    const moisNames = [
      'Jan',
      'Fév',
      'Mar',
      'Avr',
      'Mai',
      'Juin',
      'Juil',
      'Août',
      'Sep',
      'Oct',
      'Nov',
      'Déc'
    ];
    return '${moisNames[mois! - 1]} $annee';
  }

  // Helpers statiques
  static BudgetCategorie _parseCategorie(String? value) {
    switch (value) {
      case 'ENTRETIEN':
        return BudgetCategorie.entretien;
      case 'CHARGES_COMMUNES':
        return BudgetCategorie.chargesCommunes;
      case 'TRAVAUX':
        return BudgetCategorie.travaux;
      case 'ASSURANCE':
        return BudgetCategorie.assurance;
      case 'ADMINISTRATION':
        return BudgetCategorie.administration;
      case 'RESERVE':
        return BudgetCategorie.reserve;
      default:
        return BudgetCategorie.autre;
    }
  }

  static LigneStatut _parseStatut(String? value) {
    switch (value) {
      case 'PREVU':
        return LigneStatut.prevu;
      case 'ENGAGE':
        return LigneStatut.engage;
      case 'PAYE':
        return LigneStatut.paye;
      case 'ANNULE':
        return LigneStatut.annule;
      default:
        return LigneStatut.prevu;
    }
  }

  static String _categorieToString(BudgetCategorie cat) {
    switch (cat) {
      case BudgetCategorie.entretien:
        return 'ENTRETIEN';
      case BudgetCategorie.chargesCommunes:
        return 'CHARGES_COMMUNES';
      case BudgetCategorie.travaux:
        return 'TRAVAUX';
      case BudgetCategorie.assurance:
        return 'ASSURANCE';
      case BudgetCategorie.administration:
        return 'ADMINISTRATION';
      case BudgetCategorie.reserve:
        return 'RESERVE';
      case BudgetCategorie.autre:
        return 'AUTRE';
    }
  }

  static String _statutToString(LigneStatut statut) {
    switch (statut) {
      case LigneStatut.prevu:
        return 'PREVU';
      case LigneStatut.engage:
        return 'ENGAGE';
      case LigneStatut.paye:
        return 'PAYE';
      case LigneStatut.annule:
        return 'ANNULE';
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
// BUDGET ANNUEL
// ============================================================================

class BudgetAnnuelModel {
  final int annee;
  final double totalPrevu;
  final double totalReel;
  final double totalRecettes;
  final double totalDepenses;
  final double ecart;
  final double tauxConsommation;
  final List<LigneBudgetModel> lignes;

  const BudgetAnnuelModel({
    required this.annee,
    required this.totalPrevu,
    required this.totalReel,
    required this.totalRecettes,
    required this.totalDepenses,
    required this.ecart,
    required this.tauxConsommation,
    required this.lignes,
  });
}

// ============================================================================
// RÉSUMÉ FINANCIER (avec reports d'exercice)
// ============================================================================

class FinancialSummary {
  final double montantPrevu;
  final double recettesAttendues;
  final double excedentReporte;
  final double deficitReporte;
  final double resteAEncaisserN_1;
  final double montantEncaisse;
  final double montantEncaisseCumule;
  final double resteAEncaisser;
  final double depensesReelles;
  final double depensesEngagees;
  final double soldeActuel;
  final double soldeAvecReport;
  final double ecartBudgetaire;
  final double tauxEncaissement;
  final double tauxConsommation;
  final double resteAReporter;

  const FinancialSummary({
    required this.montantPrevu,
    required this.recettesAttendues,
    required this.excedentReporte,
    required this.deficitReporte,
    required this.resteAEncaisserN_1,
    required this.montantEncaisse,
    required this.montantEncaisseCumule,
    required this.resteAEncaisser,
    required this.depensesReelles,
    required this.depensesEngagees,
    required this.soldeActuel,
    required this.soldeAvecReport,
    required this.ecartBudgetaire,
    required this.tauxEncaissement,
    required this.tauxConsommation,
    required this.resteAReporter,
  });

  factory FinancialSummary.empty() => const FinancialSummary(
        montantPrevu: 0,
        recettesAttendues: 0,
        excedentReporte: 0,
        deficitReporte: 0,
        resteAEncaisserN_1: 0,
        montantEncaisse: 0,
        montantEncaisseCumule: 0,
        resteAEncaisser: 0,
        depensesReelles: 0,
        depensesEngagees: 0,
        soldeActuel: 0,
        soldeAvecReport: 0,
        ecartBudgetaire: 0,
        tauxEncaissement: 0,
        tauxConsommation: 0,
        resteAReporter: 0,
      );
}

// ============================================================================
// BUDGET MENSUEL (ventilation)
// ============================================================================

class BudgetMensuel {
  final int mois;
  final String label;
  final double montantPrevu;
  final double cotisationsAttendues;
  final double encaisse;
  final double depenses;
  final double solde;
  final double resteAEncaisser;

  const BudgetMensuel({
    required this.mois,
    required this.label,
    required this.montantPrevu,
    required this.cotisationsAttendues,
    required this.encaisse,
    required this.depenses,
    required this.solde,
    required this.resteAEncaisser,
  });
}

// ============================================================================
// RAPPORT D'EXERCICE
// ============================================================================

class ReportExercice {
  final String? id;
  final int anneeSource;
  final int anneeCible;
  final ReportType type;
  final double montant;
  final ReportStatut statut;
  final DateTime? dateCreation;
  final DateTime? dateTransfert;
  final String? notes;
  final String? createdBy;

  const ReportExercice({
    this.id,
    required this.anneeSource,
    required this.anneeCible,
    required this.type,
    required this.montant,
    required this.statut,
    this.dateCreation,
    this.dateTransfert,
    this.notes,
    this.createdBy,
  });

  factory ReportExercice.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ReportExercice(
      id: doc.id,
      anneeSource: data['anneeSource'] ?? 0,
      anneeCible: data['anneeCible'] ?? 0,
      type: _parseReportType(data['type']),
      montant: (data['montant'] ?? 0).toDouble(),
      statut: _parseReportStatut(data['statut']),
      dateCreation: _toDateTime(data['dateCreation']),
      dateTransfert: _toDateTime(data['dateTransfert']),
      notes: data['notes'],
      createdBy: data['createdBy'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'anneeSource': anneeSource,
      'anneeCible': anneeCible,
      'type': _reportTypeToString(type),
      'montant': montant,
      'statut': _reportStatutToString(statut),
      'notes': notes,
      'createdBy': createdBy,
      'dateCreation':
          dateCreation != null ? Timestamp.fromDate(dateCreation!) : null,
      'dateTransfert':
          dateTransfert != null ? Timestamp.fromDate(dateTransfert!) : null,
    };
  }

  static ReportType _parseReportType(String? value) {
    switch (value) {
      case 'EXCEDENT':
        return ReportType.EXCEDENT;
      case 'DEFICIT':
        return ReportType.DEFICIT;
      default:
        return ReportType.RESTE_ENCAISSER;
    }
  }

  static ReportStatut _parseReportStatut(String? value) {
    switch (value) {
      case 'EN_ATTENTE':
        return ReportStatut.EN_ATTENTE;
      case 'TRANSFERE':
        return ReportStatut.TRANSFERE;
      default:
        return ReportStatut.ANNULE;
    }
  }

  static String _reportTypeToString(ReportType type) {
    switch (type) {
      case ReportType.EXCEDENT:
        return 'EXCEDENT';
      case ReportType.DEFICIT:
        return 'DEFICIT';
      case ReportType.RESTE_ENCAISSER:
        return 'RESTE_ENCAISSER';
    }
  }

  static String _reportStatutToString(ReportStatut statut) {
    switch (statut) {
      case ReportStatut.EN_ATTENTE:
        return 'EN_ATTENTE';
      case ReportStatut.TRANSFERE:
        return 'TRANSFERE';
      case ReportStatut.ANNULE:
        return 'ANNULE';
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
// RÉSUMÉ PAR ANNÉE (pour le tableau de bord)
// ============================================================================

class ResumeAnnee {
  final int annee;
  final List<LigneBudgetModel> lignes;
  final double totalPrevu;
  final double totalReel;
  final int count;

  const ResumeAnnee({
    required this.annee,
    required this.lignes,
    required this.totalPrevu,
    required this.totalReel,
    required this.count,
  });
}
