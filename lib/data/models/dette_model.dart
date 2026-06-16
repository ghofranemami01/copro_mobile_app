// lib/data/models/dette_model.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'paiement_model.dart'; // Pour PaymentStatus

// ==================== ENUMS ====================
enum DetteStatut {
  impayee('IMPAYEE'),
  partielle('PARTIELLE'),
  payee('PAYEE');

  final String value;
  const DetteStatut(this.value);

  static DetteStatut fromString(String value) {
    switch (value.toUpperCase()) {
      case 'PAYEE':
        return payee;
      case 'PARTIELLE':
        return partielle;
      default:
        return impayee;
    }
  }

  bool get isPaid => this == DetteStatut.payee;
  bool get isPartial => this == DetteStatut.partielle;
  bool get isUnpaid => this == DetteStatut.impayee;

  String get label {
    switch (this) {
      case DetteStatut.impayee:
        return 'Impayée';
      case DetteStatut.partielle:
        return 'Partielle';
      case DetteStatut.payee:
        return 'Payée';
    }
  }

  Color get color {
    switch (this) {
      case DetteStatut.impayee:
        return Colors.red;
      case DetteStatut.partielle:
        return Colors.orange;
      case DetteStatut.payee:
        return Colors.green;
    }
  }
}

enum DettePriorite {
  NORMALE,
  URGENTE,
  CRITIQUE,
}

// ✅ EXTENSION UNIQUE pour ajouter les propriétés à DettePriorite
extension DettePrioriteExtension on DettePriorite {
  String get label {
    switch (this) {
      case DettePriorite.NORMALE:
        return 'Normale';
      case DettePriorite.URGENTE:
        return 'Urgente';
      case DettePriorite.CRITIQUE:
        return 'Critique';
    }
  }

  Color get color {
    switch (this) {
      case DettePriorite.NORMALE:
        return Colors.blue;
      case DettePriorite.URGENTE:
        return Colors.orange;
      case DettePriorite.CRITIQUE:
        return Colors.red;
    }
  }

  IconData get icon {
    switch (this) {
      case DettePriorite.NORMALE:
        return Icons.flag;
      case DettePriorite.URGENTE:
        return Icons.warning;
      case DettePriorite.CRITIQUE:
        return Icons.error;
    }
  }

  // ✅ Alias pour compatibilité avec DettePriorityBadge
  Color get prioriteColor => color;
  IconData get prioriteIcon => icon;
  String get prioriteLabel => label;
}

// ==================== ALLOCATION DETAIL MODEL ====================
class AllocationDetail {
  final int ordre;
  final double montant;
  final int mois;
  final int annee;
  final String detteId;
  final DateTime dateAllocation;
  final double chargeMensuelle;

  AllocationDetail({
    required this.ordre,
    required this.montant,
    required this.mois,
    required this.annee,
    required this.detteId,
    required this.dateAllocation,
    required this.chargeMensuelle,
  });

  factory AllocationDetail.fromJson(Map<String, dynamic> json) => AllocationDetail(
    ordre: json['ordre'] as int,
    montant: (json['montant'] as num).toDouble(),
    mois: json['mois'] as int,
    annee: json['annee'] as int,
    detteId: json['detteId'] as String,
    dateAllocation: json['dateAllocation'] != null
        ? (json['dateAllocation'] as Timestamp).toDate()
        : DateTime.now(),
    chargeMensuelle: (json['chargeMensuelle'] as num?)?.toDouble() ?? 40.0,
  );

  Map<String, dynamic> toJson() => {
    'ordre': ordre,
    'montant': montant,
    'mois': mois,
    'annee': annee,
    'detteId': detteId,
    'dateAllocation': Timestamp.fromDate(dateAllocation),
    'chargeMensuelle': chargeMensuelle,
  };

  String getMonthName() {
    const months = [
      'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
      'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
    ];
    return months[mois - 1];
  }

  String get formattedMontant => '${montant.toStringAsFixed(2)} DT';
  String get label => '${getMonthName()} $annee: $formattedMontant';
}

// ==================== MONTH COVERED MODEL ====================
class MonthCovered {
  final int month;
  final int year;
  final double amountPaid;
  final double expectedAmount;
  final bool isFull;

  MonthCovered({
    required this.month,
    required this.year,
    required this.amountPaid,
    required this.expectedAmount,
    this.isFull = false,
  });

  factory MonthCovered.fromJson(Map<String, dynamic> json) => MonthCovered(
    month: json['month'] as int,
    year: json['year'] as int,
    amountPaid: (json['amountPaid'] as num).toDouble(),
    expectedAmount: (json['expectedAmount'] as num).toDouble(),
    isFull: json['isFull'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'month': month,
    'year': year,
    'amountPaid': amountPaid,
    'expectedAmount': expectedAmount,
    'isFull': isFull,
  };

  String getMonthName() {
    const months = [
      'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
      'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
    ];
    return months[month - 1];
  }

  String getLabel() {
    if (isFull) {
      return '${getMonthName()} $year (Complet)';
    }
    final percentage = ((amountPaid / expectedAmount) * 100).toStringAsFixed(0);
    return '${getMonthName()} $year (Partiel: $percentage%)';
  }
}

// ==================== DETTE MODEL ====================
class DetteModel {
  final String id;
  final String coproprietaireId;
  final String coproprietaireNom;
  final String appartementId;
  final String residenceId;
  final int annee;
  final int mois;
  final double montantOriginal;
  final double montantPaye;
  final double montantRestant;
  final DateTime dateEcheance;
  final DetteStatut statut;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? dateSolde;
  final int nbRelances;
  final String? notes;
  final Map<String, double>? breakdown;

  DetteModel({
    required this.id,
    required this.coproprietaireId,
    required this.coproprietaireNom,
    required this.appartementId,
    required this.residenceId,
    required this.annee,
    required this.mois,
    required this.montantOriginal,
    required this.montantPaye,
    required this.montantRestant,
    required this.dateEcheance,
    required this.statut,
    required this.createdAt,
    required this.updatedAt,
    this.dateSolde,
    this.nbRelances = 0,
    this.notes,
    this.breakdown,
  });

  factory DetteModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return DetteModel(
      id: doc.id,
      coproprietaireId: data['coproprietaireId']?.toString() ?? '',
      coproprietaireNom: data['coproprietaireNom']?.toString() ?? data['coproprietaire_nom']?.toString() ?? '',
      appartementId: data['appartementId']?.toString() ?? '',
      residenceId: data['residenceId']?.toString() ?? '',
      annee: (data['annee'] as num?)?.toInt() ?? DateTime.now().year,
      mois: (data['mois'] as num?)?.toInt() ?? 1,
      montantOriginal: (data['montantOriginal'] as num? ?? data['montant_original'] as num? ?? 0).toDouble(),
      montantPaye: (data['montantPaye'] as num? ?? data['montant_paye'] as num? ?? 0).toDouble(),
      montantRestant: (data['montantRestant'] as num? ?? data['montant_restant'] as num? ?? 0).toDouble(),
      dateEcheance: data['dateEcheance'] != null
          ? (data['dateEcheance'] as Timestamp).toDate()
          : DateTime((data['annee'] as num?)?.toInt() ?? DateTime.now().year, (data['mois'] as num?)?.toInt() ?? 1, 15),
      statut: DetteStatut.fromString(data['statut']?.toString() ?? 'IMPAYEE'),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? (data['created_at'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? (data['updated_at'] as Timestamp?)?.toDate() ?? DateTime.now(),
      dateSolde: data['dateSolde'] != null
          ? (data['dateSolde'] as Timestamp).toDate()
          : null,
      nbRelances: (data['nbRelances'] as num?)?.toInt() ?? 0,
      notes: data['notes']?.toString(),
      breakdown: (data['breakdown'] as Map<String, dynamic>?)?.map((k, v) => MapEntry(k, (v as num).toDouble())),
    );
  }

  Map<String, dynamic> toMap() => {
    'coproprietaireId': coproprietaireId,
    'coproprietaireNom': coproprietaireNom,
    'appartementId': appartementId,
    'residenceId': residenceId,
    'annee': annee,
    'mois': mois,
    'montantOriginal': montantOriginal,
    'montantPaye': montantPaye,
    'montantRestant': montantRestant,
    'dateEcheance': Timestamp.fromDate(dateEcheance),
    'statut': statut.value,
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
    if (dateSolde != null) 'dateSolde': Timestamp.fromDate(dateSolde!),
    'nbRelances': nbRelances,
    if (notes != null) 'notes': notes,
    if (breakdown != null) 'breakdown': breakdown,
  };

  // Getters
  bool get isPaid => statut == DetteStatut.payee;
  bool get isPartial => statut == DetteStatut.partielle;
  bool get isUnpaid => statut == DetteStatut.impayee;
  bool get estImpayee => isUnpaid;

  String get formattedMontantOriginal => '${montantOriginal.toStringAsFixed(2)} DT';
  String get formattedMontantPaye => '${montantPaye.toStringAsFixed(2)} DT';
  String get formattedMontantRestant => '${montantRestant.toStringAsFixed(2)} DT';

  String get periodeLabel {
    const months = [
      'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
      'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
    ];
    return '${months[mois - 1]} $annee';
  }

  double get tauxPaiement => montantOriginal > 0 ? (montantPaye / montantOriginal) * 100 : 0;

  DettePriorite get priorite {
    if (statut == DetteStatut.payee) return DettePriorite.NORMALE;
    if (montantRestant > 1000) return DettePriorite.CRITIQUE;
    if (dateEcheance.isBefore(DateTime.now())) return DettePriorite.URGENTE;
    return DettePriorite.NORMALE;
  }

  // ✅ Utilisation correcte de l'extension
  Color get prioriteColor => priorite.color;
  IconData get prioriteIcon => priorite.icon;
  String get prioriteLabel => priorite.label;

  String get statutLabel => statut.label;
  Color get statutColor => statut.color;
}

// ==================== VUE COPROPRIETAIRE ====================
class VueCoproprietaire {
  final String coproprietaireId;
  final String appartementId;
  final List<DetteModel> dettes;
  final int currentYear;

  VueCoproprietaire({
    required this.coproprietaireId,
    required this.appartementId,
    required this.dettes,
    required this.currentYear,
  });

  factory VueCoproprietaire.fromDettes(
      List<DetteModel> dettes,
      String coproprietaireId,
      String appartementId,
      int currentYear,
      ) {
    return VueCoproprietaire(
      coproprietaireId: coproprietaireId,
      appartementId: appartementId,
      dettes: dettes,
      currentYear: currentYear,
    );
  }

  double get totalDu => dettes.fold(0.0, (sum, d) => sum + d.montantRestant);

  double get arrieresAnneePrec => dettes
      .where((d) => d.annee < currentYear)
      .fold(0.0, (sum, d) => sum + d.montantRestant);

  double get courantAnneeCourante => dettes
      .where((d) => d.annee == currentYear)
      .fold(0.0, (sum, d) => sum + d.montantRestant);

  DetteStatut get statut {
    if (arrieresAnneePrec > 0) return DetteStatut.impayee;
    if (courantAnneeCourante > 0) return DetteStatut.partielle;
    return DetteStatut.payee;
  }

  String get statutLabel => statut.label;
  Color get statutColor => statut.color;

  bool get isCritical => arrieresAnneePrec > 0;
  bool get isHighArrears => arrieresAnneePrec > 500;
}

// ==================== DETTE STATS ====================
class DetteStats {
  final double totalOriginal;
  final double totalPaye;
  final double totalRestant;
  final int nbDettes;
  final int nbImpayees;
  final int nbPartielles;
  final int nbPayees;
  final double tauxRecouvrement;
  final Map<int, double> arrieresParAnnee;

  DetteStats({
    required this.totalOriginal,
    required this.totalPaye,
    required this.totalRestant,
    required this.nbDettes,
    required this.nbImpayees,
    required this.nbPartielles,
    required this.nbPayees,
    required this.tauxRecouvrement,
    required this.arrieresParAnnee,
  });
}

// ==================== ALLOCATION MODEL ====================
class PaiementAllocationModel {
  final String id;
  final String paiementId;
  final String detteId;
  final double montantAlloue;
  final int ordrePriorite;
  final DateTime dateAllocation;

  PaiementAllocationModel({
    required this.id,
    required this.paiementId,
    required this.detteId,
    required this.montantAlloue,
    required this.ordrePriorite,
    required this.dateAllocation,
  });

  factory PaiementAllocationModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return PaiementAllocationModel(
      id: doc.id,
      paiementId: data['paiementId']?.toString() ?? '',
      detteId: data['detteId']?.toString() ?? '',
      montantAlloue: (data['montant_alloue'] as num? ?? data['montantAlloue'] as num? ?? 0).toDouble(),
      ordrePriorite: (data['ordre_priorite'] as num? ?? data['ordrePriorite'] as num? ?? 0).toInt(),
      dateAllocation: (data['date_allocation'] as Timestamp?)?.toDate() ??
          (data['dateAllocation'] as Timestamp?)?.toDate() ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'paiementId': paiementId,
    'detteId': detteId,
    'montant_alloue': montantAlloue,
    'ordre_priorite': ordrePriorite,
    'date_allocation': Timestamp.fromDate(dateAllocation),
  };
}