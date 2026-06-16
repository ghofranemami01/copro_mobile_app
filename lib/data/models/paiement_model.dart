// lib/data/models/paiement_model.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

// ==================== ENUMS ====================
enum PaymentStatus {
  pending('pending'),
  partial('partial'),
  paid('paid');

  final String value;
  const PaymentStatus(this.value);

  static PaymentStatus fromString(String value) {
    switch (value.toLowerCase()) {
      case 'paid':
        return paid;
      case 'partial':
        return partial;
      default:
        return pending;
    }
  }

  String get label {
    switch (this) {
      case PaymentStatus.pending:
        return 'En attente';
      case PaymentStatus.partial:
        return 'Partiel';
      case PaymentStatus.paid:
        return 'Payé';
    }
  }

  Color get color {
    switch (this) {
      case PaymentStatus.pending:
        return Colors.orange;
      case PaymentStatus.partial:
        return Colors.blue;
      case PaymentStatus.paid:
        return Colors.green;
    }
  }
}

// ==================== CHECK INFO MODEL ====================
class CheckInfoModel {
  final String numeroCheque;      // N° du chèque
  final String banque;            // Banque émettrice
  final String agence;            // Agence bancaire
  final String titulaireCompte;   // Titulaire du compte
  final String numeroCompte;      // N° de compte (RIB)
  final String dateEmission;      // Date d'émission du chèque
  final String dateExpiration;    // Date d'expiration
  final double? montant;          // Montant du chèque
  final String montantLettres;    // Montant écrit en toutes lettres
  final double? valeurMax;        // Montant maximum
  final String lieuEmission;      // Lieu d'émission du chèque
  final String aLOrdreDe;         // "À l'ordre de" (bénéficiaire)
  final String? imageUrl;         // URL de l'image scannée
  final DateTime? scannedAt;      // Date du scan
  final String? ocrRawText;       // Texte brut extrait par OCR
  final double? ocrConfidence;    // Niveau de confiance OCR

  const CheckInfoModel({
    required this.numeroCheque,
    required this.banque,
    required this.agence,
    required this.titulaireCompte,
    required this.numeroCompte,
    required this.dateEmission,
    required this.dateExpiration,
    required this.montantLettres,
    this.montant,
    this.valeurMax,
    this.lieuEmission = '',
    this.aLOrdreDe = '',
    this.imageUrl,
    this.scannedAt,
    this.ocrRawText,
    this.ocrConfidence,
  });

  factory CheckInfoModel.fromJson(Map<String, dynamic> json) => CheckInfoModel(
    numeroCheque: json['numeroCheque']?.toString() ?? '',
    banque: json['banque']?.toString() ?? '',
    agence: json['agence']?.toString() ?? '',
    titulaireCompte: json['titulaireCompte']?.toString() ?? '',
    numeroCompte: json['numeroCompte']?.toString() ?? '',
    dateEmission: json['dateEmission']?.toString() ?? '',
    dateExpiration: json['dateExpiration']?.toString() ?? '',
    montant: (json['montant'] as num?)?.toDouble(),
    montantLettres: json['montantLettres']?.toString() ?? '',
    valeurMax: (json['valeurMax'] as num?)?.toDouble(),
    lieuEmission: json['lieuEmission']?.toString() ?? '',
    aLOrdreDe: json['aLOrdreDe']?.toString() ?? '',
    imageUrl: json['imageUrl']?.toString(),
    scannedAt: json['scannedAt'] != null
        ? (json['scannedAt'] as Timestamp).toDate()
        : null,
    ocrRawText: json['ocrRawText']?.toString(),
    ocrConfidence: (json['ocrConfidence'] as num?)?.toDouble(),
  );

  Map<String, dynamic> toJson() => {
    'numeroCheque': numeroCheque,
    'banque': banque,
    'agence': agence,
    'titulaireCompte': titulaireCompte,
    'numeroCompte': numeroCompte,
    'dateEmission': dateEmission,
    'dateExpiration': dateExpiration,
    if (montant != null) 'montant': montant,
    'montantLettres': montantLettres,
    if (valeurMax != null) 'valeurMax': valeurMax,
    if (lieuEmission.isNotEmpty) 'lieuEmission': lieuEmission,
    if (aLOrdreDe.isNotEmpty) 'aLOrdreDe': aLOrdreDe,
    if (imageUrl != null) 'imageUrl': imageUrl,
    if (scannedAt != null) 'scannedAt': Timestamp.fromDate(scannedAt!),
    if (ocrRawText != null) 'ocrRawText': ocrRawText,
    if (ocrConfidence != null) 'ocrConfidence': ocrConfidence,
  };

  bool get hasInfo => numeroCheque.isNotEmpty || banque.isNotEmpty;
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
    month: json['month'] as int? ?? 1,
    year: json['year'] as int? ?? DateTime.now().year,
    amountPaid: (json['amountPaid'] as num?)?.toDouble() ?? 0,
    expectedAmount: (json['expectedAmount'] as num?)?.toDouble() ?? 0,
    isFull: json['isFull'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'month': month,
    'year': year,
    'amountPaid': amountPaid,
    'expectedAmount': expectedAmount,
    'isFull': isFull,
  };
}

// ==================== ALLOCATION DETAIL MODEL ====================
class AllocationDetail {
  final int ordre;
  final double montant;
  final int mois;
  final int annee;
  final String detteId;

  AllocationDetail({
    required this.ordre,
    required this.montant,
    required this.mois,
    required this.annee,
    required this.detteId,
  });

  factory AllocationDetail.fromJson(Map<String, dynamic> json) => AllocationDetail(
    ordre: json['ordre'] as int? ?? 0,
    montant: (json['montant'] as num?)?.toDouble() ?? 0,
    mois: json['mois'] as int? ?? 1,
    annee: json['annee'] as int? ?? DateTime.now().year,
    detteId: json['detteId'] as String? ?? '',
  );

  Map<String, dynamic> toJson() => {
    'ordre': ordre,
    'montant': montant,
    'mois': mois,
    'annee': annee,
    'detteId': detteId,
  };
}

// ==================== PAYMENT MODEL ====================
class PaymentModel {
  final String id;
  final String reference;
  final double montant;
  final String modePaiement;
  final String appartementId;
  final String coproprietaireId;
  final String coproprietaireNom;
  final DateTime datePaiement;
  final PaymentStatus status;
  final String? description;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<MonthCovered> monthsCovered;
  final List<AllocationDetail>? allocationDetails;
  final double resteCredit;
  final CheckInfoModel? checkInfo;

  const PaymentModel({
    required this.id,
    required this.reference,
    required this.montant,
    required this.modePaiement,
    required this.appartementId,
    required this.coproprietaireId,
    required this.coproprietaireNom,
    required this.datePaiement,
    required this.status,
    this.description,
    required this.createdAt,
    required this.updatedAt,
    this.monthsCovered = const [],
    this.allocationDetails,
    this.resteCredit = 0.0,
    this.checkInfo,
  });

  factory PaymentModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    List<MonthCovered> months = [];
    if (data['monthsCovered'] != null) {
      months = (data['monthsCovered'] as List)
          .map((m) => MonthCovered.fromJson(m as Map<String, dynamic>))
          .toList();
    }

    List<AllocationDetail>? allocationDetails;
    if (data['allocationDetails'] != null) {
      allocationDetails = (data['allocationDetails'] as List)
          .map((a) => AllocationDetail.fromJson(a as Map<String, dynamic>))
          .toList();
    }

    CheckInfoModel? checkInfo;
    if (data['checkInfo'] != null && data['checkInfo'] is Map<String, dynamic>) {
      checkInfo = CheckInfoModel.fromJson(data['checkInfo'] as Map<String, dynamic>);
    }

    DateTime datePaiement;
    if (data['datePaiement'] is Timestamp) {
      datePaiement = (data['datePaiement'] as Timestamp).toDate();
    } else if (data['datePaiement'] is DateTime) {
      datePaiement = data['datePaiement'] as DateTime;
    } else {
      datePaiement = DateTime.now();
    }

    DateTime createdAt;
    if (data['createdAt'] is Timestamp) {
      createdAt = (data['createdAt'] as Timestamp).toDate();
    } else {
      createdAt = datePaiement;
    }

    DateTime updatedAt;
    if (data['updatedAt'] is Timestamp) {
      updatedAt = (data['updatedAt'] as Timestamp).toDate();
    } else {
      updatedAt = datePaiement;
    }

    return PaymentModel(
      id: doc.id,
      reference: data['reference']?.toString() ?? '',
      montant: (data['montant'] as num? ?? 0).toDouble(),
      modePaiement: data['modePaiement']?.toString() ?? 'especes',
      appartementId: data['appartementId']?.toString() ?? '',
      coproprietaireId: data['coproprietaireId']?.toString() ?? '',
      coproprietaireNom: data['coproprietaireNom']?.toString() ?? '',
      datePaiement: datePaiement,
      status: PaymentStatus.fromString(data['status']?.toString() ?? 'pending'),
      description: data['description']?.toString(),
      createdAt: createdAt,
      updatedAt: updatedAt,
      monthsCovered: months,
      allocationDetails: allocationDetails,
      resteCredit: (data['resteCredit'] as num?)?.toDouble() ?? 0.0,
      checkInfo: checkInfo,
    );
  }

  Map<String, dynamic> toMap() => {
    'reference': reference,
    'montant': montant,
    'modePaiement': modePaiement,
    'appartementId': appartementId,
    'coproprietaireId': coproprietaireId,
    'coproprietaireNom': coproprietaireNom,
    'datePaiement': Timestamp.fromDate(datePaiement),
    'status': status.value,
    if (description != null) 'description': description,
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
    'monthsCovered': monthsCovered.map((m) => m.toJson()).toList(),
    if (allocationDetails != null)
      'allocationDetails': allocationDetails!.map((a) => a.toJson()).toList(),
    'resteCredit': resteCredit,
    if (checkInfo != null) 'checkInfo': checkInfo!.toJson(),
  };

  // ==================== GETTERS ====================

  bool get isPaid => status == PaymentStatus.paid;
  bool get isPartial => status == PaymentStatus.partial;
  bool get isPending => status == PaymentStatus.pending;

  String get formattedMontant => '${montant.toStringAsFixed(3)} DT';
  String get formattedDatePaiement => '${datePaiement.day}/${datePaiement.month}/${datePaiement.year}';

  String get modePaiementLabel {
    switch (modePaiement) {
      case 'carte': return 'Carte bancaire';
      case 'cheque': return 'Chèque';
      case 'especes': return 'Espèces';
      case 'virement': return 'Virement';
      default: return modePaiement;
    }
  }

  IconData get modePaiementIcon {
    switch (modePaiement) {
      case 'carte': return Icons.credit_card;
      case 'cheque': return Icons.receipt;
      case 'especes': return Icons.money;
      case 'virement': return Icons.account_balance;
      default: return Icons.payment;
    }
  }

  String get statusLabel => status.label;
  Color get statusColor => status.color;

  // ✅ GETTERS POUR LES CHÈQUES
  bool get isCheckPayment => modePaiement == 'cheque';
  bool get hasCheckInfo => checkInfo != null && checkInfo!.hasInfo;

  String get displayCheckNumber => checkInfo?.numeroCheque ?? '';
  String get displayCheckBank => checkInfo?.banque ?? '';
  String get displayCheckDate => checkInfo?.dateEmission ?? '';
  String get displayCheckAgence => checkInfo?.agence ?? '';
  String get displayCheckTitulaire => checkInfo?.titulaireCompte ?? '';
  String get displayCheckNumeroCompte => checkInfo?.numeroCompte ?? '';
  String get displayCheckMontantLettres => checkInfo?.montantLettres ?? '';
  String get displayCheckLieuEmission => checkInfo?.lieuEmission ?? '';
  String get displayCheckBeneficiaire => checkInfo?.aLOrdreDe ?? '';
  double? get displayCheckMontant => checkInfo?.montant;
  double? get displayCheckValeurMax => checkInfo?.valeurMax;
  DateTime? get displayCheckScannedAt => checkInfo?.scannedAt;
  double? get displayOcrConfidence => checkInfo?.ocrConfidence;

  String get displayCheckFullInfo {
    if (!isCheckPayment) return '';
    final number = displayCheckNumber;
    final bank = displayCheckBank;
    final agence = displayCheckAgence;
    if (number.isEmpty && bank.isEmpty) return '';
    if (agence.isNotEmpty) {
      return 'Chèque: $number • $bank ($agence)';
    }
    if (bank.isEmpty) return 'Chèque: $number';
    return 'Chèque: $number • $bank';
  }
}

// ==================== APPARTEMENT WITH DEBT MODEL ====================
class AppartementWithDebt {
  final String id;
  final String numero;
  final String coproprietaireNom;
  final String coproprietaireId;
  final double chargeMensuelle;
  final DateTime? dateDebutCharges;
  final double totalPaye;
  final double totalDu;
  final double avance;
  final double totalRestant;
  final bool estAJour;
  final double tauxRecouvrement;
  final List<PaymentModel> payments;

  const AppartementWithDebt({
    required this.id,
    required this.numero,
    required this.coproprietaireNom,
    required this.coproprietaireId,
    required this.chargeMensuelle,
    this.dateDebutCharges,
    this.totalPaye = 0,
    this.totalDu = 0,
    this.avance = 0,
    this.totalRestant = 0,
    this.estAJour = false,
    this.tauxRecouvrement = 0,
    this.payments = const [],
  });

  AppartementWithDebt copyWith({
    String? id,
    String? numero,
    String? coproprietaireNom,
    String? coproprietaireId,
    double? chargeMensuelle,
    DateTime? dateDebutCharges,
    double? totalPaye,
    double? totalDu,
    double? avance,
    double? totalRestant,
    bool? estAJour,
    double? tauxRecouvrement,
    List<PaymentModel>? payments,
  }) {
    return AppartementWithDebt(
      id: id ?? this.id,
      numero: numero ?? this.numero,
      coproprietaireNom: coproprietaireNom ?? this.coproprietaireNom,
      coproprietaireId: coproprietaireId ?? this.coproprietaireId,
      chargeMensuelle: chargeMensuelle ?? this.chargeMensuelle,
      dateDebutCharges: dateDebutCharges ?? this.dateDebutCharges,
      totalPaye: totalPaye ?? this.totalPaye,
      totalDu: totalDu ?? this.totalDu,
      avance: avance ?? this.avance,
      totalRestant: totalRestant ?? this.totalRestant,
      estAJour: estAJour ?? this.estAJour,
      tauxRecouvrement: tauxRecouvrement ?? this.tauxRecouvrement,
      payments: payments ?? this.payments,
    );
  }
}