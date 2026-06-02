import 'package:cloud_firestore/cloud_firestore.dart';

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
}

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
}

// ==================== CHECK INFO MODEL ====================
class CheckInfoModel {
  final String numCheque;
  final String banqueEmettrice;
  final String dateCheque;
  final String? imageUrl;
  final DateTime? scannedAt;

  const CheckInfoModel({
    required this.numCheque,
    required this.banqueEmettrice,
    required this.dateCheque,
    this.imageUrl,
    this.scannedAt,
  });

  factory CheckInfoModel.fromJson(Map<String, dynamic> json) => CheckInfoModel(
    numCheque: json['numCheque']?.toString() ?? '',
    banqueEmettrice: json['banqueEmettrice']?.toString() ?? '',
    dateCheque: json['dateCheque']?.toString() ?? '',
    imageUrl: json['imageUrl']?.toString(),
    scannedAt: json['scannedAt'] != null
        ? (json['scannedAt'] as Timestamp).toDate()
        : null,
  );

  Map<String, dynamic> toJson() => {
    'numCheque': numCheque,
    'banqueEmettrice': banqueEmettrice,
    'dateCheque': dateCheque,
    if (imageUrl != null) 'imageUrl': imageUrl,
    if (scannedAt != null) 'scannedAt': Timestamp.fromDate(scannedAt!),
  };

  bool get hasInfo => numCheque.isNotEmpty || banqueEmettrice.isNotEmpty;

  @override
  String toString() => 'CheckInfoModel(numCheque: $numCheque, banqueEmettrice: $banqueEmettrice, dateCheque: $dateCheque)';
}

// ==================== ALLOCATION DETAIL MODEL ====================
class AllocationDetail {
  final int ordre;
  final double montant;
  final int mois;
  final int annee;
  final String detteId;
  final DateTime dateAllocation;

  AllocationDetail({
    required this.ordre,
    required this.montant,
    required this.mois,
    required this.annee,
    required this.detteId,
    required this.dateAllocation,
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
  );

  Map<String, dynamic> toJson() => {
    'ordre': ordre,
    'montant': montant,
    'mois': mois,
    'annee': annee,
    'detteId': detteId,
    'dateAllocation': Timestamp.fromDate(dateAllocation),
  };

  String getMonthName() {
    const months = [
      'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
      'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
    ];
    return months[mois - 1];
  }

  String get formattedMontant => '${montant.toStringAsFixed(3)} DT';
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
  };

  bool get isPaid => statut == DetteStatut.payee;
  bool get isPartial => statut == DetteStatut.partielle;
  bool get isUnpaid => statut == DetteStatut.impayee;
  String get formattedMontant => '${montantRestant.toStringAsFixed(3)} DT';
  double get expectedAmount => montantOriginal;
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

  // Nouveaux champs pour le chèque
  final CheckInfoModel? checkInfo;
  final String? numCheque;
  final String? banqueEmettrice;
  final String? dateCheque;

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
    this.numCheque,
    this.banqueEmettrice,
    this.dateCheque,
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

    // Lecture des informations du chèque
    CheckInfoModel? checkInfo;
    if (data['checkInfo'] != null && data['checkInfo'] is Map<String, dynamic>) {
      checkInfo = CheckInfoModel.fromJson(data['checkInfo'] as Map<String, dynamic>);
    }

    // Récupérer le numéro de chèque depuis checkInfo ou depuis le champ racine
    final String? numChequeValue = checkInfo?.numCheque ?? data['numCheque']?.toString();
    final String? banqueValue = checkInfo?.banqueEmettrice ?? data['banqueEmettrice']?.toString();
    final String? dateChequeValue = checkInfo?.dateCheque ?? data['dateCheque']?.toString();

    // DEBUG - Afficher les valeurs lues
    print('=== PAYMENT MODEL fromFirestore ===');
    print('id: ${doc.id}');
    print('reference: ${data['reference']}');
    print('modePaiement: ${data['modePaiement']}');
    print('numCheque brut: ${data['numCheque']}');
    print('banqueEmettrice brut: ${data['banqueEmettrice']}');
    print('numChequeValue: $numChequeValue');
    print('banqueValue: $banqueValue');
    print('checkInfo: $checkInfo');
    print('===================================');

    return PaymentModel(
      id: doc.id,
      reference: data['reference']?.toString() ?? '',
      montant: (data['montant'] as num? ?? data['amount'] as num? ?? 0).toDouble(),
      modePaiement: data['modePaiement']?.toString() ?? 'especes',
      appartementId: data['appartementId']?.toString() ?? '',
      coproprietaireId: data['coproprietaireId']?.toString() ?? '',
      coproprietaireNom: data['coproprietaireNom']?.toString() ?? data['payer']?.toString() ?? '',
      datePaiement: (data['datePaiement'] as Timestamp).toDate(),
      status: PaymentStatus.fromString(data['status']?.toString() ?? 'pending'),
      description: data['description']?.toString(),
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
      monthsCovered: months,
      allocationDetails: allocationDetails,
      resteCredit: (data['resteCredit'] as num?)?.toDouble() ?? 0.0,
      checkInfo: checkInfo,
      numCheque: numChequeValue,
      banqueEmettrice: banqueValue,
      dateCheque: dateChequeValue,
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
    'description': description,
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
    'monthsCovered': monthsCovered.map((m) => m.toJson()).toList(),
    if (allocationDetails != null)
      'allocationDetails': allocationDetails!.map((a) => a.toJson()).toList(),
    'resteCredit': resteCredit,
    if (checkInfo != null) 'checkInfo': checkInfo!.toJson(),
    if (numCheque != null && numCheque!.isNotEmpty) 'numCheque': numCheque,
    if (banqueEmettrice != null && banqueEmettrice!.isNotEmpty) 'banqueEmettrice': banqueEmettrice,
    if (dateCheque != null && dateCheque!.isNotEmpty) 'dateCheque': dateCheque,
  };

  bool get isPaid => status == PaymentStatus.paid;
  bool get isPartial => status == PaymentStatus.partial;
  bool get isPending => status == PaymentStatus.pending;
  String get formattedMontant => '${montant.toStringAsFixed(3)} DT';
  bool get hasMonthsCovered => monthsCovered.isNotEmpty;
  bool get hasAllocationDetails => allocationDetails != null && allocationDetails!.isNotEmpty;

  // Méthodes utilitaires pour le chèque
  bool get isCheckPayment => modePaiement == 'cheque';

  bool get hasCheckInfo => (checkInfo != null && checkInfo!.hasInfo) ||
      (numCheque != null && numCheque!.isNotEmpty) ||
      (banqueEmettrice != null && banqueEmettrice!.isNotEmpty);

  String get displayCheckNumber {
    // Priorité à checkInfo
    if (checkInfo != null && checkInfo!.numCheque.isNotEmpty) {
      return checkInfo!.numCheque;
    }
    // Sinon utiliser le champ racine
    if (numCheque != null && numCheque!.isNotEmpty) {
      return numCheque!;
    }
    return '';
  }

  String get displayCheckBank {
    // Priorité à checkInfo
    if (checkInfo != null && checkInfo!.banqueEmettrice.isNotEmpty) {
      return checkInfo!.banqueEmettrice;
    }
    // Sinon utiliser le champ racine
    if (banqueEmettrice != null && banqueEmettrice!.isNotEmpty) {
      return banqueEmettrice!;
    }
    return '';
  }

  String get displayCheckDate {
    // Priorité à checkInfo
    if (checkInfo != null && checkInfo!.dateCheque.isNotEmpty) {
      return checkInfo!.dateCheque;
    }
    // Sinon utiliser le champ racine
    if (dateCheque != null && dateCheque!.isNotEmpty) {
      return dateCheque!;
    }
    return '';
  }

  String get displayCheckFullInfo {
    if (!isCheckPayment) return '';
    final number = displayCheckNumber;
    final bank = displayCheckBank;
    if (number.isEmpty && bank.isEmpty) return '';
    if (bank.isEmpty) return 'Chèque: $number';
    return 'Chèque: $number • $bank';
  }

  @override
  String toString() {
    return 'PaymentModel(id: $id, reference: $reference, modePaiement: $modePaiement, numCheque: $numCheque, banqueEmettrice: $banqueEmettrice, checkInfo: $checkInfo)';
  }
}