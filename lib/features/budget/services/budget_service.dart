import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:copro_mobile_app/data/models/budget_model.dart';
import 'package:copro_mobile_app/data/models/charge_model.dart';
import 'package:copro_mobile_app/data/models/dette_model.dart';
import 'package:copro_mobile_app/data/models/paiement_model.dart';
import 'package:copro_mobile_app/data/models/depense_model.dart';
import 'package:copro_mobile_app/data/models/travail_model.dart';
import 'package:copro_mobile_app/data/repositories/charge_repository.dart';
import 'package:copro_mobile_app/data/repositories/depense_repository.dart';
import 'package:copro_mobile_app/data/repositories/budget_repository.dart';
import 'package:copro_mobile_app/data/repositories/dette_repository.dart';
import 'package:copro_mobile_app/data/repositories/paiement_repository.dart';
import 'package:copro_mobile_app/data/repositories/user_repository.dart';
import 'package:flutter/foundation.dart';

import '../../../data/repositories/appartement_repository.dart';
import '../../../data/repositories/travail_repository.dart';

class BudgetService {
  final BudgetRepository _budgetRepo = BudgetRepository();
  final ChargeRepository _chargeRepo = ChargeRepository();
  final DetteRepository _detteRepo = DetteRepository();
  final PaiementRepository _paiementRepo = PaiementRepository();
  final DepenseRepository _depenseRepo = DepenseRepository();
  final TravailRepository _travailRepo = TravailRepository();
  final UserRepository _userRepo = UserRepository();
  final AppartementRepository _appartementRepo = AppartementRepository();

  // Cache pour les dépenses
  DepenseStats? _depensesCache;
  int _cacheTimestamp = 0;
  final int _cacheDuration = 300000; // 5 minutes

  // Map des dépenses payées par chargeId
  final Map<String, double> _depensesPayeesParCharge = {};
  // Map des dépenses par mois
  final Map<String, double> _depensesParMois = {};

  // ==========================================================================
  // CONSTRUCTEUR & INITIALISATION
  // ==========================================================================

  BudgetService();

  /// Rafraîchit le cache des dépenses pour une année donnée
  Future<void> rafraichirDepensesCache(int annee) async {
    final depenses = await _depenseRepo.getAll(annee: annee);

    double paye = 0;
    double engage = 0;
    double prevu = 0;
    _depensesParMois.clear();
    _depensesPayeesParCharge.clear();

    for (final d in depenses) {
      if (d.statut == DepenseStatut.payee) {
        paye += d.montant;

        if (d.chargeId != null) {
          _depensesPayeesParCharge[d.chargeId!] =
              (_depensesPayeesParCharge[d.chargeId!] ?? 0) + d.montant;
        }

        final date = d.dateReelle ?? d.datePrevue;
        if (date != null) {
          final moisKey = '${date.year}-${date.month.toString().padLeft(2, '0')}';
          _depensesParMois[moisKey] = (_depensesParMois[moisKey] ?? 0) + d.montant;
        }
      } else if (d.statut == DepenseStatut.engagee) {
        engage += d.montant;
      } else if (d.statut == DepenseStatut.prevue) {
        prevu += d.montant;
      }
    }

    _depensesCache = DepenseStats(
      totalPaye: paye,
      totalEngage: engage,
      totalPrevu: prevu,
      total: depenses.length,
    );
    _cacheTimestamp = DateTime.now().millisecondsSinceEpoch;

    debugPrint('💰 Cache dépenses rafraîchi pour $annee: payées=$paye, engagées=$engage, prévues=$prevu');
  }

  /// Soustrait une dépense payée du solde et met à jour les caches
  Future<void> soustraireDepenseDuSolde(double montant, int annee,
      {String? chargeId}) async {
    if (_depensesCache == null || _estCacheExpire()) {
      await rafraichirDepensesCache(annee);
    }

    final ancienMontantPaye = _depensesCache?.totalPaye ?? 0;
    _depensesCache = DepenseStats(
      totalPaye: ancienMontantPaye + montant,
      totalEngage: _depensesCache?.totalEngage ?? 0,
      totalPrevu: _depensesCache?.totalPrevu ?? 0,
      total: _depensesCache?.total ?? 0,
    );

    if (chargeId != null) {
      _depensesPayeesParCharge[chargeId] =
          (_depensesPayeesParCharge[chargeId] ?? 0) + montant;
    }

    final moisActuel = DateTime.now().month;
    final moisKey = '$annee-${moisActuel.toString().padLeft(2, '0')}';
    _depensesParMois[moisKey] = (_depensesParMois[moisKey] ?? 0) + montant;
  }

  bool _estCacheExpire() {
    final now = DateTime.now().millisecondsSinceEpoch;
    return (now - _cacheTimestamp) > _cacheDuration;
  }

  // ==========================================================================
  // RÉSUMÉ FINANCIER PRINCIPAL
  // ==========================================================================

  /// Calcule le résumé financier complet de l'année N
  Future<FinancialSummary> calculerResumeFinancier(
      int annee, {
        String? residenceId,
        String? coproprietaireId,
      }) async {
    debugPrint('=' * 80);
    debugPrint('📊 [BudgetService] Calcul du Résumé Financier - Année $annee');
    debugPrint('=' * 80);

    final List<DetteModel> toutesLesDettes = await _detteRepo.getAll(
      residenceId: residenceId,
    );
    final List<PaymentModel> tousLesPaiements = await _paiementRepo.getAll();

    await rafraichirDepensesCache(annee);

    // ── 1. MONTANT PRÉVU (depuis les CHARGES actives) ─────────────────────────
    final montantPrevu =
    await calculerBudgetPrevu(annee, residenceId: residenceId);
    debugPrint('   📋 MONTANT PRÉVU: ${montantPrevu.toStringAsFixed(2)} DT');

    // ── 2. MONTANT ENCAISSÉ (paiements status='paid') ────────────────────────
    final paiementsAnnee =
    tousLesPaiements.where((p) => p.datePaiement.year == annee).toList();
    final paiementsPaid =
    paiementsAnnee.where((p) => p.isPaid).toList();
    final montantEncaisse = paiementsPaid.fold(0.0, (s, p) => s + p.montant);
    debugPrint('   💵 MONTANT ENCAISSÉ: ${montantEncaisse.toStringAsFixed(2)} DT');

    // 🆕 Montant encaissé CUMULÉ (toutes années)
    final tousPaiementsPaid =
    tousLesPaiements.where((p) => p.isPaid).toList();
    final montantEncaisseCumule =
    tousPaiementsPaid.fold(0.0, (s, p) => s + p.montant);

    // ── 3. RESTE À ENCAISSER (dettes non soldées) ────────────────────────────
    final dettesN = toutesLesDettes
        .where((d) => d.annee == annee && d.statut != DetteStatut.payee)
        .toList();
    final resteAEncaisserN = _sommeDettesNonSoldees(dettesN);

    final dettesAvantN = toutesLesDettes
        .where((d) => d.annee < annee && d.statut != DetteStatut.payee)
        .toList();
    final resteAEncaisserAvantN = _sommeDettesNonSoldees(dettesAvantN);
    final resteAEncaisserTotal = resteAEncaisserN + resteAEncaisserAvantN;

    debugPrint('   ⏳ RESTE À ENCAISSER (année): ${resteAEncaisserN.toStringAsFixed(2)} DT');
    debugPrint('   ⏳ RESTE À ENCAISSER (avant): ${resteAEncaisserAvantN.toStringAsFixed(2)} DT');

    // ── 4. DÉPENSES RÉELLES (depuis cache) ─────────────────────────────────
    final depensesReelles = _depensesCache?.totalPaye ?? 0;
    final depensesEngagees = _depensesCache?.totalEngage ?? 0;
    debugPrint('   💸 DÉPENSES RÉELLES: ${depensesReelles.toStringAsFixed(2)} DT');

    // ── 5. REPORT DE L'ANNÉE PRÉCÉDENTE ────────────────────────────────────
    final soldeN_1 =
    await calculerSoldeAnnee(annee - 1, residenceId: residenceId);
    final excedentReporte = soldeN_1 > 0 ? soldeN_1 : 0.0;
    final deficitReporte = soldeN_1 < 0 ? (-soldeN_1) : 0.0;
    debugPrint('   📈 EXCÉDENT REPORTÉ: ${excedentReporte.toStringAsFixed(2)} DT');
    debugPrint('   📉 DÉFICIT REPORTÉ: ${deficitReporte.toStringAsFixed(2)} DT');

    // ── 6. SOLDES ──────────────────────────────────────────────────────────
    final soldeActuel = montantEncaisse - depensesReelles;
    final soldeAvecReport = soldeActuel + excedentReporte - deficitReporte;

    // ── 7. TAUX ────────────────────────────────────────────────────────────
    final totalAttendu = montantPrevu + resteAEncaisserAvantN;
    final tauxEncaissement =
    totalAttendu > 0 ? (montantEncaisse / totalAttendu) * 100.0 : 0.0;
    final tauxConsommation =
    montantPrevu > 0 ? (depensesReelles / montantPrevu) * 100.0 : 0.0;
    final ecartBudgetaire = montantPrevu - depensesReelles;

    debugPrint('=' * 80);

    return FinancialSummary(
      montantPrevu: montantPrevu,
      recettesAttendues: totalAttendu,
      excedentReporte: excedentReporte,
      deficitReporte: deficitReporte,
      resteAEncaisserN_1: resteAEncaisserAvantN,
      montantEncaisse: montantEncaisse,
      montantEncaisseCumule: montantEncaisseCumule,
      resteAEncaisser: resteAEncaisserTotal,
      depensesReelles: depensesReelles,
      depensesEngagees: depensesEngagees,
      soldeActuel: soldeActuel,
      soldeAvecReport: soldeAvecReport,
      ecartBudgetaire: ecartBudgetaire,
      tauxEncaissement: tauxEncaissement,
      tauxConsommation: tauxConsommation,
      resteAReporter: resteAEncaisserTotal,
    );
  }

  // ==========================================================================
  // CALCUL BUDGET PRÉVU (depuis CHARGES)
  // ==========================================================================

  /// Calcule le budget prévu annuel à partir des charges actives
  Future<double> calculerBudgetPrevu(
      int annee, {
        String? residenceId,
      }) async {
    final charges = await _chargeRepo.getAll(residenceId: residenceId);
    final chargesActives =
    charges.where((c) => c.estActive).toList();
    final appartements = await _appartementRepo.getAll(residenceId: residenceId);

    double budgetPrevuAnnuel = 0;

    for (final charge in chargesActives) {
      // Ignorer les travaux (budget travaux séparé)
      if (charge.type == ChargeType.travaux) continue;

      final appartementsConcernes =
      _getAppartementsConcernes(appartements, charge);
      final nbAppartements = appartementsConcernes.length;
      if (nbAppartements == 0) continue;

      budgetPrevuAnnuel +=
      await _calculerMontantAnnuelCotisation(charge, annee, nbAppartements);
    }

    return budgetPrevuAnnuel;
  }

  /// Calcule le montant annuel d'une cotisation
  Future<double> _calculerMontantAnnuelCotisation(
      ChargeModel charge,
      int annee,
      int nbAppartements,
      ) async {
    if (charge.type == ChargeType.travaux) return 0;

    final moisActifs = _resolveChargeMonths(
        annee, charge.dateDebut, charge.dateFin, charge.dureeMois);
    if (moisActifs.isEmpty) return 0;

    if (nbAppartements <= 0) return 0;

    double total = 0;

    for (final _ in moisActifs) {
      final montantMensuel = _resolveMontantMensuel(charge.montant, charge);
      if (montantMensuel <= 0) continue;

      if (charge.modeRepartition == 'INDIVIDUEL' ||
          charge.modeRepartition == 'EGALITAIRE') {
        total += montantMensuel * nbAppartements;
      } else {
        total += montantMensuel;
      }
    }

    return total;
  }

  /// Résout le montant mensuel selon l'unité de la charge
  double _resolveMontantMensuel(double montantBrut, ChargeModel charge) {
    switch (charge.uniteMontant) {
      case 'ANNUELLE':
        return montantBrut / 12;
      case 'TOTAL':
        return (charge.dureeMois != null && charge.dureeMois! > 0)
            ? montantBrut / charge.dureeMois!
            : montantBrut;
      default:
        return montantBrut;
    }
  }

  /// Détermine les mois actifs d'une charge
  List<int> _resolveChargeMonths(
      int annee,
      DateTime dateDebut,
      DateTime? dateFin,
      int? dureeMois,
      ) {
    final mois = <int>[];

    for (var m = 1; m <= 12; m++) {
      final dateTest = DateTime(annee, m, 15);
      if (dateTest.isAfter(dateDebut)) {
        if (dateFin == null || dateTest.isBefore(dateFin)) {
          mois.add(m);
        }
      }
    }

    return mois;
  }

  /// Filtre les appartements concernés par une charge
  List<Map<String, dynamic>> _getAppartementsConcernes(
      List<Map<String, dynamic>> appartements,
      ChargeModel charge,
      ) {
    final List<Map<String, dynamic>> scoped =
    List<Map<String, dynamic>>.from(appartements);

    switch (charge.scope) {
      case ChargeScope.all:
        return scoped;
      case ChargeScope.building:
        if (charge.buildingIds.isEmpty) return scoped;
        return scoped
            .where((a) => charge.buildingIds.contains(a['batimentDocId']))
            .toList();
      case ChargeScope.apartment:
        if (charge.apartmentIds.isEmpty) return [];
        return scoped
            .where((a) => charge.apartmentIds.contains(a['docId']))
            .toList();
      case ChargeScope.parking:
        return scoped
            .where((a) =>
        (a['hasParking'] == true) ||
            (a['caracteristiques'] as List?)?.contains('Parking') == true)
            .toList();
      case ChargeScope.ascenseur:
        return scoped
            .where((a) =>
        (a['hasAscenseur'] == true) ||
            (a['caracteristiques'] as List?)?.contains('Ascenseur') == true)
            .toList();
    }
  }

  // ==========================================================================
  // VENTILATION MENSUELLE
  // ==========================================================================

  /// Calcule la ventilation mensuelle du budget
  Future<List<BudgetMensuel>> calculerVentilationMensuelle(
      int annee, {
        String? residenceId,
      }) async {
    const moisLabels = [
      '',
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

    final List<DetteModel> toutesLesDettes = await _detteRepo.getAll(
      residenceId: residenceId,
    );
    final List<PaymentModel> tousLesPaiements = await _paiementRepo.getAll();

    await rafraichirDepensesCache(annee);

    var soldeCumule = 0.0;
    final result = <BudgetMensuel>[];

    for (var mois = 1; mois <= 12; mois++) {
      // Cotisations attendues = dettes générées pour ce mois
      final dettesMois = toutesLesDettes
          .where((d) =>
      d.annee == annee &&
          d.mois == mois &&
          d.statut != DetteStatut.payee)
          .toList();
      final cotisationsAttendues =
      dettesMois.fold(0.0, (s, d) => s + d.montantOriginal);

      // Encaissements reçus ce mois
      final encaisse = tousLesPaiements.where((p) {
        if (!p.isPaid) return false;
        return p.datePaiement.year == annee && p.datePaiement.month == mois;
      }).fold(0.0, (s, p) => s + p.montant);

      // Dépenses réelles ce mois (depuis cache)
      final moisKey = '$annee-${mois.toString().padLeft(2, '0')}';
      final depenses = _depensesParMois[moisKey] ?? 0;

      // Reste à encaisser = dettes non soldées de ce mois
      final dettesNonSoldees = dettesMois
          .where((d) => !d.isPaid)
          .toList();
      final resteAEncaisser =
      dettesNonSoldees.fold(0.0, (s, d) => s + d.montantRestant);

      soldeCumule = soldeCumule + encaisse - depenses;

      result.add(BudgetMensuel(
        mois: mois,
        label: moisLabels[mois],
        montantPrevu: cotisationsAttendues,
        cotisationsAttendues: cotisationsAttendues,
        encaisse: encaisse,
        depenses: depenses,
        solde: soldeCumule,
        resteAEncaisser: resteAEncaisser,
      ));
    }

    return result;
  }

  // ==========================================================================
  // SOLDE / CAISSE
  // ==========================================================================

  /// Calcule le solde de caisse actuel
  Future<double> calculerSoldeCaisse(int annee, {String? residenceId}) async {
    final resume =
    await calculerResumeFinancier(annee, residenceId: residenceId);
    return resume.soldeAvecReport;
  }

  /// Calcule la caisse actuelle (sans report)
  Future<double> calculerCaisseActuelle(int annee,
      {String? residenceId}) async {
    final resume =
    await calculerResumeFinancier(annee, residenceId: residenceId);
    return resume.montantEncaisse - resume.depensesReelles;
  }

  /// Vérifie si le solde est suffisant pour un montant donné
  Future<bool> verifierSoldeSuffisant(double montant, int annee,
      {String? residenceId}) async {
    final solde = await calculerSoldeCaisse(annee, residenceId: residenceId);
    return solde >= montant;
  }

  /// Calcule le solde d'une année spécifique
  Future<double> calculerSoldeAnnee(int annee, {String? residenceId}) async {
    if (annee < 2020) return 0;

    final List<PaymentModel> paiements = await _paiementRepo.getAll();
    final List<DepenseModel> depenses = await _depenseRepo.getAll(
      annee: annee,
      residenceId: residenceId,
    );

    final totalEncaisse = paiements.where((p) {
      if (!p.isPaid) return false;
      return p.datePaiement.year == annee;
    }).fold(0.0, (s, p) => s + p.montant);

    final totalDepenses = depenses
        .where((d) => d.statut == DepenseStatut.payee)
        .fold(0.0, (s, d) => s + d.montant);

    return totalEncaisse - totalDepenses;
  }

  // ==========================================================================
  // REPORTS D'EXERCICE
  // ==========================================================================

  /// Crée un report d'exercice
  Future<ReportExercice> creerReportExercice(
      int anneeSource,
      int anneeCible,
      double montant,
      ReportType type, {
        String? notes,
        String? createdBy,
      }) async {
    return await _budgetRepo.creerReportExercice(
      anneeSource,
      anneeCible,
      montant,
      type,
      notes: notes,
      createdBy: createdBy,
    );
  }

  /// Valide un report (marque comme transféré)
  Future<void> validerReport(String reportId) async {
    await _budgetRepo.validerReport(reportId);
  }

  /// Récupère les reports par année
  Future<List<ReportExercice>> getReportsParAnnee(int annee) async {
    return await _budgetRepo.getReportsParAnnee(annee);
  }

  /// Clôture un exercice (crée un report si nécessaire)
  Future<ReportExercice?> cloturerExercice(int annee, {String? userId}) async {
    final existants = await getReportsParAnnee(annee);
    if (existants.any((r) => r.statut == ReportStatut.TRANSFERE)) {
      return null;
    }

    final solde = await calculerSoldeAnnee(annee);
    if (solde == 0) return null;

    final type = solde > 0 ? ReportType.EXCEDENT : ReportType.DEFICIT;
    final report = await creerReportExercice(
      annee,
      annee + 1,
      solde.abs(),
      type,
      notes: 'Clôture automatique de l\'exercice $annee',
      createdBy: userId,
    );

    await validerReport(report.id!);
    return report;
  }

  // ==========================================================================
  // TRAVAUX & FINANCEMENT
  // ==========================================================================

  /// Approuve un travail avec vérification du financement
  Future<TravailModel> approuverTravailAvecFinancement({
    required String travailId,
    required String approbateurId,
    required String approbateurNom,
    required bool approuve,
    String? motifRejet,
    DateTime? dateInterventionPrevue,
    String? prestataire,
    double? coutEstime,
    DateTime? dateEcheanceCotisation,
    String? userId,
  }) async {
    // Récupérer le travail
    final travail = await _travailRepo.getById(travailId);
    if (travail == null) throw Exception('Travail introuvable');

    if (!approuve) {
      // Rejeter le travail
      final travailRejete = travail.copyWith(
        statut: TravailStatut.rejete,
        approbateurId: approbateurId,
        dateApprobation: DateTime.now(),
        motifRejet: motifRejet ?? 'Non spécifié',
        notesInternes: 'Rejeté par $approbateurNom. Motif: ${motifRejet ?? 'Non spécifié'}',
      );
      await _travailRepo.update(travailId, travailRejete);
      return travailRejete;
    }

    final cout = coutEstime ?? travail.coutEstime ?? 0;
    final anneeBudget = travail.dateDemande.year;
    final soldeDisponible = await calculerSoldeCaisse(anneeBudget);

    TravailStatut statutCible;
    String noteFinancement = '';

    if (cout > 0) {
      if (soldeDisponible >= cout) {
        statutCible = TravailStatut.finance;
        noteFinancement = 'Financé par la caisse.';
      } else {
        statutCible = TravailStatut.enAttenteFinancement;
        noteFinancement = 'Financement en cours via cotisation exceptionnelle.';
      }
    } else {
      statutCible = TravailStatut.approuve;
    }

    final baseNotes = 'Approuvé par $approbateurNom.';
    final notesInternes =
    noteFinancement.isNotEmpty ? '$baseNotes $noteFinancement' : baseNotes;

    var travailMisAJour = travail.copyWith(
      statut: statutCible,
      dateDebut: dateInterventionPrevue,
      coutEstime: cout,
      approbateurId: approbateurId,
      dateApprobation: DateTime.now(),
      notesInternes: notesInternes,
    );

    if (prestataire != null && travail.intervention != null) {
      final nouvelleIntervention = TravailInterventionModel(
        id: travail.intervention!.id,
        datePrevue: travail.intervention!.datePrevue,
        dateReelle: travail.intervention!.dateReelle,
        duree: travail.intervention!.duree,
        prestataire: prestataire,
        technicien: travail.intervention!.technicien,
        notes: travail.intervention!.notes,
        cout: travail.intervention!.cout,
      );
      travailMisAJour = travailMisAJour.copyWith(
        intervention: nouvelleIntervention,
      );
    } else if (prestataire != null) {
      final nouvelleIntervention = TravailInterventionModel(
        prestataire: prestataire,
      );
      travailMisAJour = travailMisAJour.copyWith(
        intervention: nouvelleIntervention,
      );
    }

    await _travailRepo.update(travailId, travailMisAJour);

    if (statutCible == TravailStatut.enAttenteFinancement && cout > 0) {
      final echeance =
          dateEcheanceCotisation ?? dateInterventionPrevue ?? DateTime.now();
      await _creerCotisationExceptionnelle(
        travailId,
        cout,
        echeance,
        userId: userId,
      );
    }

    final travailFinal = await _travailRepo.getById(travailId);
    if (travailFinal == null) {
      throw Exception('Travail introuvable après approbation');
    }
    return travailFinal;
  }

  /// Crée une cotisation exceptionnelle pour financer un travail
  Future<CotisationExceptionnelle> _creerCotisationExceptionnelle(
      String travailId,
      double montant,
      DateTime dateEcheance, {
        String? description,
        String? userId,
      }) async {
    // Récupérer les copropriétaires
    final users = await _userRepo.getAll();
    final coproprietaires = users.where((u) =>
    u.selectedRole.toLowerCase().contains('copro') ||
        u.roles.any((r) => r.toLowerCase().contains('copro'))
    ).toList();

    if (coproprietaires.isEmpty) {
      throw Exception('Aucun copropriétaire trouvé');
    }

    final montantParCoproprietaire = (montant / coproprietaires.length);

    final cotisation = CotisationExceptionnelle(
      travailId: travailId,
      montantTotal: montant,
      montantCollecte: 0,
      statut: CotisationExceptionnelleStatut.EN_ATTENTE,
      dateCreation: DateTime.now(),
      dateEcheance: dateEcheance,
      description: description ?? 'Cotisation exceptionnelle pour travaux',
      repartition: coproprietaires
          .map(
            (c) => RepartitionCotisation(
          userId: c.uid,
          montant: montantParCoproprietaire,
          paye: false,
        ),
      )
          .toList(),
      createdBy: userId,
    );

    final id = await _saveCotisationExceptionnelle(cotisation);

    final travail = await _travailRepo.getById(travailId);
    if (travail != null) {
      final travailMisAJour = travail.copyWith(
        cotisationExceptionnelleId: id,
        statut: TravailStatut.enAttenteFinancement,
      );
      await _travailRepo.update(travailId, travailMisAJour);
    }

    return cotisation.copyWith(id: id);
  }

  /// Enregistre un paiement de cotisation exceptionnelle
  Future<CotisationExceptionnelle> enregistrerPaiementCotisationExceptionnelle(
      String cotisationId,
      String userId,
      double montant,
      ) async {
    final cotisation = await _getCotisationExceptionnelle(cotisationId);
    if (cotisation == null) throw Exception('Cotisation introuvable');

    final repartition = cotisation.repartition.map((r) {
      if (r.userId == userId && !r.paye) {
        return r.copyWith(paye: true, datePaiement: DateTime.now());
      }
      return r;
    }).toList();

    final montantCollecte =
    repartition.where((r) => r.paye).fold(0.0, (s, r) => s + r.montant);

    final nouveauStatut = montantCollecte >= cotisation.montantTotal
        ? CotisationExceptionnelleStatut.FINANCE
        : CotisationExceptionnelleStatut.EN_COURS;

    await _updateCotisationExceptionnelle(cotisationId, {
      'repartition': repartition.map((r) => r.toMap()).toList(),
      'montantCollecte': montantCollecte,
      'statut': nouveauStatut.toString(),
    });

    if (nouveauStatut == CotisationExceptionnelleStatut.FINANCE) {
      final travail = await _travailRepo.getById(cotisation.travailId);
      if (travail != null) {
        final travailMisAJour = travail.copyWith(
          statut: TravailStatut.finance,
          coutReel: cotisation.montantTotal,
          notesInternes: 'Financé par cotisation exceptionnelle $cotisationId',
        );
        await _travailRepo.update(cotisation.travailId, travailMisAJour);
      }
    }

    return cotisation.copyWith(
      repartition: repartition,
      montantCollecte: montantCollecte,
      statut: nouveauStatut,
    );
  }

  // ==========================================================================
  // LIGNES BUDGÉTAIRES
  // ==========================================================================

  /// Récupère les lignes budgétaires par année
  Future<List<LigneBudgetModel>> getLignesBudget(
      int annee, {
        String? residenceId,
      }) async {
    return await _budgetRepo.getByAnneeEnrichi(annee, residenceId: residenceId);
  }

  /// Crée une ligne budgétaire
  Future<LigneBudgetModel> createLigneBudget(LigneBudgetModel ligne) async {
    return await _budgetRepo.create(ligne);
  }

  /// Met à jour une ligne budgétaire
  Future<void> updateLigneBudget(String id, Map<String, dynamic> data) async {
    await _budgetRepo.update(id, data);
  }

  /// Supprime une ligne budgétaire
  Future<void> deleteLigneBudget(String id) async {
    await _budgetRepo.delete(id);
  }

  /// Génère des lignes budgétaires depuis les charges
  Future<List<LigneBudgetModel>> genererLignesDepuisCharges(
      int annee, {
        String? residenceId,
      }) async {
    final List<ChargeModel> charges =
    await _chargeRepo.getAll(residenceId: residenceId);
    final List<ChargeModel> actives =
    charges.where((c) => c.estActive).toList();
    return await _budgetRepo.genererDepuisCharges(annee, actives,
        residenceId: residenceId);
  }

  // ==========================================================================
  // STATISTIQUES PAR CATÉGORIE
  // ==========================================================================

  /// Calcule les statistiques de consommation par catégorie
  Future<Map<BudgetCategorie, Map<String, double>>> getStatsByCategorie(
      int annee, {
        String? residenceId,
      }) async {
    return await _budgetRepo.getStatsByCategorie(annee,
        residenceId: residenceId);
  }

  /// Calcule le budget annuel à partir des lignes
  BudgetAnnuelModel calculerBudgetAnnuel(
      List<LigneBudgetModel> lignes,
      int annee,
      ) {
    final depenses = lignes.where((l) => l.type == LigneType.depense).toList();
    final recettes = lignes.where((l) => l.type == LigneType.recette).toList();

    final totalPrevu = depenses.fold(0.0, (s, l) => s + l.montantPrevu);
    final totalReel = depenses.fold(0.0, (s, l) => s + (l.montantReel ?? 0));
    final totalRecettes =
    recettes.fold(0.0, (s, l) => s + (l.montantReel ?? l.montantPrevu));
    final totalDepenses = totalReel;
    final ecart = totalPrevu - totalReel;
    final tauxConsommation =
    totalPrevu > 0 ? (totalReel / totalPrevu) * 100.0 : 0.0;

    return BudgetAnnuelModel(
      annee: annee,
      totalPrevu: totalPrevu,
      totalReel: totalReel,
      totalRecettes: totalRecettes,
      totalDepenses: totalDepenses,
      ecart: ecart,
      tauxConsommation: tauxConsommation,
      lignes: lignes,
    );
  }

  // ==========================================================================
  // MÉTHODES PRIVÉES (Helpers)
  // ==========================================================================

  double _sommeDettesNonSoldees(List<DetteModel> dettes) {
    return dettes
        .where((d) => !d.isPaid)
        .fold(0.0, (s, d) => s + d.montantRestant);
  }

  // ── Récupération des données (implémentations) ─────────────────────────────

  Future<String> _saveCotisationExceptionnelle(
      CotisationExceptionnelle cotisation) async {
    // À implémenter avec Firestore
    final docRef = await FirebaseFirestore.instance
        .collection('cotisations_exceptionnelles')
        .add({
      'travailId': cotisation.travailId,
      'montantTotal': cotisation.montantTotal,
      'montantCollecte': cotisation.montantCollecte,
      'statut': cotisation.statut.toString(),
      'dateCreation': Timestamp.fromDate(cotisation.dateCreation),
      'dateEcheance': Timestamp.fromDate(cotisation.dateEcheance),
      'description': cotisation.description,
      'repartition': cotisation.repartition.map((r) => r.toMap()).toList(),
      'createdBy': cotisation.createdBy,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return docRef.id;
  }

  Future<CotisationExceptionnelle?> _getCotisationExceptionnelle(
      String id) async {
    final doc = await FirebaseFirestore.instance
        .collection('cotisations_exceptionnelles')
        .doc(id)
        .get();

    if (!doc.exists) return null;

    final data = doc.data()!;
    return CotisationExceptionnelle(
      id: doc.id,
      travailId: data['travailId'],
      montantTotal: (data['montantTotal'] as num).toDouble(),
      montantCollecte: (data['montantCollecte'] as num).toDouble(),
      statut: CotisationExceptionnelleStatut.values.firstWhere(
            (s) => s.toString() == data['statut'],
        orElse: () => CotisationExceptionnelleStatut.EN_ATTENTE,
      ),
      dateCreation: (data['dateCreation'] as Timestamp).toDate(),
      dateEcheance: (data['dateEcheance'] as Timestamp).toDate(),
      description: data['description'],
      repartition: (data['repartition'] as List)
          .map((r) => RepartitionCotisation(
        userId: r['userId'],
        montant: (r['montant'] as num).toDouble(),
        paye: r['paye'] ?? false,
        datePaiement: r['datePaiement'] != null
            ? DateTime.parse(r['datePaiement'])
            : null,
      ))
          .toList(),
      createdBy: data['createdBy'],
      updatedAt: data['updatedAt'] != null
          ? (data['updatedAt'] as Timestamp).toDate()
          : null,
    );
  }

  Future<void> _updateCotisationExceptionnelle(
      String id, Map<String, dynamic> data) async {
    await FirebaseFirestore.instance
        .collection('cotisations_exceptionnelles')
        .doc(id)
        .update({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}

// ==========================================================================
// MODÈLES ADDITIONNELS POUR COTISATIONS EXCEPTIONNELLES
// ==========================================================================

enum CotisationExceptionnelleStatut {
  EN_ATTENTE,
  EN_COURS,
  FINANCE,
  ANNULE,
}

class RepartitionCotisation {
  final String userId;
  final double montant;
  final bool paye;
  final DateTime? datePaiement;

  RepartitionCotisation({
    required this.userId,
    required this.montant,
    required this.paye,
    this.datePaiement,
  });

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'montant': montant,
      'paye': paye,
      'datePaiement': datePaiement?.toIso8601String(),
    };
  }

  RepartitionCotisation copyWith({
    String? userId,
    double? montant,
    bool? paye,
    DateTime? datePaiement,
  }) {
    return RepartitionCotisation(
      userId: userId ?? this.userId,
      montant: montant ?? this.montant,
      paye: paye ?? this.paye,
      datePaiement: datePaiement ?? this.datePaiement,
    );
  }
}

class CotisationExceptionnelle {
  final String? id;
  final String travailId;
  final double montantTotal;
  final double montantCollecte;
  final CotisationExceptionnelleStatut statut;
  final DateTime dateCreation;
  final DateTime dateEcheance;
  final String? description;
  final List<RepartitionCotisation> repartition;
  final String? createdBy;
  final DateTime? updatedAt;

  CotisationExceptionnelle({
    this.id,
    required this.travailId,
    required this.montantTotal,
    required this.montantCollecte,
    required this.statut,
    required this.dateCreation,
    required this.dateEcheance,
    this.description,
    required this.repartition,
    this.createdBy,
    this.updatedAt,
  });

  CotisationExceptionnelle copyWith({
    String? id,
    String? travailId,
    double? montantTotal,
    double? montantCollecte,
    CotisationExceptionnelleStatut? statut,
    DateTime? dateCreation,
    DateTime? dateEcheance,
    String? description,
    List<RepartitionCotisation>? repartition,
    String? createdBy,
    DateTime? updatedAt,
  }) {
    return CotisationExceptionnelle(
      id: id ?? this.id,
      travailId: travailId ?? this.travailId,
      montantTotal: montantTotal ?? this.montantTotal,
      montantCollecte: montantCollecte ?? this.montantCollecte,
      statut: statut ?? this.statut,
      dateCreation: dateCreation ?? this.dateCreation,
      dateEcheance: dateEcheance ?? this.dateEcheance,
      description: description ?? this.description,
      repartition: repartition ?? this.repartition,
      createdBy: createdBy ?? this.createdBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}