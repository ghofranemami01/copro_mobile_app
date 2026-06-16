import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:copro_mobile_app/data/models/budget_model.dart';
import 'package:copro_mobile_app/data/models/charge_model.dart';
import 'package:copro_mobile_app/data/models/depense_model.dart';
import 'package:copro_mobile_app/data/models/dette_model.dart';
import 'package:copro_mobile_app/data/models/paiement_model.dart';
import 'package:copro_mobile_app/data/repositories/dette_repository.dart';
import 'package:copro_mobile_app/data/repositories/charge_repository.dart';
import 'package:copro_mobile_app/data/repositories/depense_repository.dart';
import 'package:copro_mobile_app/data/repositories/paiement_repository.dart';

class BudgetRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'budget_lignes';
  final String _reportsCol = 'budget_reports';

  final ChargeRepository _chargeRepo = ChargeRepository();
  final DepenseRepository _depenseRepo = DepenseRepository();
  final DetteRepository _detteRepo = DetteRepository();
  final PaiementRepository _paiementRepo = PaiementRepository();

  // ==========================================================================
  // LIGNES BUDGÉTAIRES
  // ==========================================================================

  Future<List<LigneBudgetModel>> getByAnnee(
      int annee, {
        String? residenceId,
      }) async {
    try {
      print('🔍 getByAnnee: annee=$annee');

      Query query =
      _firestore.collection(_collection).where('annee', isEqualTo: annee);

      final snapshot = await query.get();
      print('📄 Documents trouvés: ${snapshot.docs.length}');

      if (snapshot.docs.isNotEmpty) {
        print('📄 Premier document: ${snapshot.docs.first.data()}');
      }

      var lignes = snapshot.docs
          .map((doc) => LigneBudgetModel.fromFirestore(doc))
          .toList();

      if (residenceId != null && residenceId.isNotEmpty) {
        lignes = await _filterByResidence(lignes, residenceId);
      }

      return lignes
        ..sort((a, b) => a.categorieLabel.compareTo(b.categorieLabel));
    } catch (e) {
      print('❌ BudgetRepository.getByAnnee: $e');
      return [];
    }
  }

  Future<List<LigneBudgetModel>> getByAnneeEnrichi(
      int annee, {
        String? residenceId,
      }) async {
    print('🔍 getByAnneeEnrichi: annee=$annee, residenceId=$residenceId');

    final lignes = await getByAnnee(annee, residenceId: residenceId);
    print('📊 Lignes brutes: ${lignes.length}');

    if (lignes.isEmpty) {
      print('⚠️ Aucune ligne budgétaire trouvée pour $annee');
      return [];
    }

    final depensesPayeesParCharge = <String, double>{};
    final depenses =
    await _depenseRepo.getAll(annee: annee, residenceId: residenceId);
    print('💸 Dépenses trouvées: ${depenses.length}');

    // ✅ CORRIGÉ: Utiliser DepenseStatut.payee
    for (final d in depenses) {
      if (d.statut == DepenseStatut.payee && d.chargeId != null) {
        depensesPayeesParCharge[d.chargeId!] =
            (depensesPayeesParCharge[d.chargeId!] ?? 0) + d.montant;
      }
    }

    final result = lignes.map((ligne) {
      if (ligne.type == LigneType.depense) {
        final reel = ligne.chargeId != null
            ? (depensesPayeesParCharge[ligne.chargeId!] ??
            ligne.montantReel ??
            0)
            : (ligne.montantReel ?? 0);

        return LigneBudgetModel(
          id: ligne.id,
          annee: ligne.annee,
          mois: ligne.mois,
          categorie: ligne.categorie,
          type: ligne.type,
          libelle: ligne.libelle,
          description: ligne.description,
          montantPrevu: ligne.montantPrevu,
          montantReel: reel,
          statut: reel >= ligne.montantPrevu ? LigneStatut.paye : ligne.statut,
          fournisseur: ligne.fournisseur,
          reference: ligne.reference,
          chargeId: ligne.chargeId,
          chargeCategorieRaw: ligne.chargeCategorieRaw,
          chargeLibelle: ligne.chargeLibelle,
          dateEcheance: ligne.dateEcheance,
          datePaiement: ligne.datePaiement,
          createdAt: ligne.createdAt,
          updatedAt: ligne.updatedAt,
        );
      }
      return ligne;
    }).toList();

    print('📊 Lignes enrichies: ${result.length}');
    return result;
  }

  Future<LigneBudgetModel?> getById(String id) async {
    try {
      final doc = await _firestore.collection(_collection).doc(id).get();
      if (!doc.exists) return null;
      return LigneBudgetModel.fromFirestore(doc);
    } catch (e) {
      print('❌ BudgetRepository.getById: $e');
      return null;
    }
  }

  Future<LigneBudgetModel> create(LigneBudgetModel ligne) async {
    final docRef = await _firestore.collection(_collection).add(ligne.toMap());
    final created = await getById(docRef.id);
    return created!;
  }

  Future<void> update(String id, Map<String, dynamic> data) async {
    await _firestore.collection(_collection).doc(id).update(data);
  }

  Future<void> delete(String id) async {
    await _firestore.collection(_collection).doc(id).delete();
  }

  // ==========================================================================
  // GÉNÉRATION DEPUIS CHARGES
  // ==========================================================================

  Future<List<LigneBudgetModel>> genererDepuisCharges(
      int annee,
      List<ChargeModel> charges, {
        String? residenceId,
      }) async {
    final existantes = await getByAnnee(annee, residenceId: residenceId);
    final creees = <LigneBudgetModel>[];

    for (final charge in charges) {
      if (charge.type == ChargeType.travaux) continue;

      final moisActifs = _resolveChargeMonths(
          annee, charge.dateDebut, charge.dateFin, charge.dureeMois);
      if (moisActifs.isEmpty) continue;

      final montantAnnuelTotal =
      await _calculerMontantAnnuelCotisation(charge, annee);
      if (montantAnnuelTotal <= 0) continue;

      final categorie =
      _mapChargeToBudgetCategorie(charge.categorie, charge.type);
      final ligneExistante = existantes.cast<LigneBudgetModel?>().firstWhere(
            (l) => l?.chargeId == charge.id && l?.mois == null,
        orElse: () => null,
      );

      if (ligneExistante != null) {
        if ((ligneExistante.montantPrevu - montantAnnuelTotal).abs() > 0.01) {
          await update(ligneExistante.id!, {
            'categorie': _categorieToString(categorie),
            'libelle': charge.libelle,
            'montantPrevu': montantAnnuelTotal,
            'statut': 'PREVU',
            'chargeCategorieRaw': charge.categorie,
            'chargeLibelle': charge.libelle,
          });
          creees.add(ligneExistante);
        }
      } else {
        final nouvelleLigne = LigneBudgetModel(
          annee: annee,
          categorie: categorie,
          type: LigneType.depense,
          libelle: charge.libelle,
          montantPrevu: montantAnnuelTotal,
          statut: LigneStatut.prevu,
          chargeId: charge.id,
          chargeCategorieRaw: charge.categorie,
          chargeLibelle: charge.libelle,
        );
        final created = await create(nouvelleLigne);
        creees.add(created);
      }
    }

    return creees;
  }

  // ==========================================================================
  // RÉSUMÉ FINANCIER - CORRIGÉ
  // ==========================================================================

  Future<FinancialSummary> calculerResumeFinancier(
      int annee, {
        String? residenceId,
        String? coproprietaireId,
      }) async {
    final lignes = await getByAnneeEnrichi(annee, residenceId: residenceId);

    final depenses = await _depenseRepo.getAll(
      annee: annee,
      residenceId: residenceId,
    );

    final paiements = await _paiementRepo.getAll();

    print('\n========== CALCUL RÉSUMÉ FINANCIER $annee ==========');
    print('📊 Total paiements dans Firestore: ${paiements.length}');

    // ✅ CORRIGÉ: Utiliser PaymentStatus.paid et p.montant (pas p.amount)
    final paiementsPaid = paiements.where((p) {
      if (p.status != PaymentStatus.paid) return false;
      final anneeP = p.datePaiement.year;
      return anneeP == annee;
    }).toList();

    final montantEncaisse = paiementsPaid.fold(0.0, (s, p) => s + p.montant);

    print('\n💰 Paiements PAID $annee: ${paiementsPaid.length}');
    for (final p in paiementsPaid) {
      print(
          '   - ${p.reference}: ${p.montant} DT | date=${p.datePaiement}');
    }
    print('   TOTAL ENCAISSÉ $annee: $montantEncaisse DT');

    final montantPrevu = lignes
        .where((l) => l.type == LigneType.depense)
        .fold(0.0, (s, l) => s + l.montantPrevu);

    // ✅ CORRIGÉ: Utiliser DepenseStatut.payee
    final depensesReelles = depenses
        .where((d) => d.statut == DepenseStatut.payee)
        .fold(0.0, (s, d) => s + d.montant);

    final dettes = await _detteRepo.getAll(residenceId: residenceId);
    // ✅ CORRIGÉ: Utiliser DetteStatut.payee (pas DetteStatus)
    final dettesN = dettes
        .where((d) => d.annee == annee && d.statut != DetteStatut.payee);
    final resteAEncaisserN = dettesN.fold(0.0, (s, d) => s + d.montantRestant);

    final dettesAvantN = dettes
        .where((d) => d.annee < annee && d.statut != DetteStatut.payee);
    final resteAEncaisserAvantN =
    dettesAvantN.fold(0.0, (s, d) => s + d.montantRestant);

    final soldeN_1 =
    await calculerSoldeAnnee(annee - 1, residenceId: residenceId);
    final excedentReporte = soldeN_1 > 0 ? soldeN_1 : 0.0;
    final deficitReporte = soldeN_1 < 0 ? -soldeN_1 : 0.0;

    final soldeActuel = montantEncaisse - depensesReelles;
    final soldeAvecReport = soldeActuel + excedentReporte - deficitReporte;

    print('\n📊 RÉSULTAT FINAL $annee:');
    print('   Encaissé: $montantEncaisse DT');
    print('   Dépenses: $depensesReelles DT');
    print('   Solde actuel: $soldeActuel DT');
    print(
        '   Report N-1: ${excedentReporte > 0 ? "+$excedentReporte" : "-$deficitReporte"} DT');
    print('   RESTE EN CAISSE: $soldeAvecReport DT');
    print('==========================================\n');

    return FinancialSummary(
      montantPrevu: montantPrevu,
      recettesAttendues: montantPrevu + resteAEncaisserAvantN,
      excedentReporte: excedentReporte,
      deficitReporte: deficitReporte,
      resteAEncaisserN_1: resteAEncaisserAvantN,
      montantEncaisse: montantEncaisse,
      montantEncaisseCumule: 0,
      resteAEncaisser: resteAEncaisserN + resteAEncaisserAvantN,
      depensesReelles: depensesReelles,
      depensesEngagees: 0,
      soldeActuel: soldeActuel,
      soldeAvecReport: soldeAvecReport,
      ecartBudgetaire: montantPrevu - depensesReelles,
      tauxEncaissement: 0,
      tauxConsommation: 0,
      resteAReporter: 0,
    );
  }

  Future<double> calculerSoldeAnnee(int annee, {String? residenceId}) async {
    if (annee < 2020) return 0;

    final paiements = await _paiementRepo.getAll();
    // ✅ CORRIGÉ: Utiliser p.montant et p.datePaiement
    final montantEncaisse = paiements
        .where((p) =>
    p.status == PaymentStatus.paid &&
        p.datePaiement.year == annee)
        .fold(0.0, (s, p) => s + p.montant);

    final depenses = await _depenseRepo.getAll(annee: annee);
    // ✅ CORRIGÉ: Utiliser DepenseStatut.payee
    final montantDepenses = depenses
        .where((d) => d.statut == DepenseStatut.payee)
        .fold(0.0, (s, d) => s + d.montant);

    return montantEncaisse - montantDepenses;
  }

  // ==========================================================================
  // VENTILATION MENSUELLE - CORRIGÉE
  // ==========================================================================

  Future<List<BudgetMensuel>> calculerVentilationMensuelle(
      int annee, {
        String? residenceId,
      }) async {
    print('📅 calculerVentilationMensuelle: annee=$annee');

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

    final dettes = await _detteRepo.getAll(residenceId: residenceId);
    final paiements = await _paiementRepo.getAll();
    final depenses =
    await _depenseRepo.getAll(annee: annee, residenceId: residenceId);

    print('📋 Dettes totales: ${dettes.length}');
    print('💳 Paiements totaux: ${paiements.length}');
    print('💸 Dépenses pour $annee: ${depenses.length}');

    // Grouper les dépenses par mois
    final depensesParMois = <int, double>{};
    for (final d in depenses) {
      // ✅ CORRIGÉ: Utiliser DepenseStatut.payee
      if (d.statut != DepenseStatut.payee) continue;
      final date = d.dateReelle ?? d.datePrevue;
      if (date != null && date.year == annee) {
        depensesParMois[date.month] =
            (depensesParMois[date.month] ?? 0) + d.montant;
      }
    }

    var soldeCumule = 0.0;
    final result = <BudgetMensuel>[];

    for (var mois = 1; mois <= 12; mois++) {
      // ✅ CORRIGÉ: Utiliser DetteStatut.payee
      final dettesMois = dettes.where((d) =>
      d.annee == annee &&
          d.mois == mois &&
          d.statut != DetteStatut.payee);

      final cotisationsAttendues =
      dettesMois.fold(0.0, (s, d) => s + d.montantOriginal);

      // Paiements du mois
      final encaisse = paiements.where((p) {
        if (p.status != PaymentStatus.paid) return false;
        final date = p.datePaiement;
        return date.year == annee && date.month == mois;
      }).fold(0.0, (s, p) => s + p.montant);

      // Dépenses du mois
      final depensesMois = depensesParMois[mois] ?? 0;

      // Reste à encaisser
      final resteAEncaisser = dettesMois
          .where((d) => d.statut != DetteStatut.payee)
          .fold(0.0, (s, d) => s + d.montantRestant);

      soldeCumule = soldeCumule + encaisse - depensesMois;

      result.add(BudgetMensuel(
        mois: mois,
        label: moisLabels[mois],
        montantPrevu: cotisationsAttendues,
        cotisationsAttendues: cotisationsAttendues,
        encaisse: encaisse,
        depenses: depensesMois,
        solde: soldeCumule,
        resteAEncaisser: resteAEncaisser,
      ));

      print(
          '📊 Mois $mois: cotisations=$cotisationsAttendues, encaisse=$encaisse, depenses=$depensesMois');
    }

    return result;
  }

  // ==========================================================================
  // REPORTS D'EXERCICE
  // ==========================================================================

  Future<List<ReportExercice>> getReportsParAnnee(int annee) async {
    try {
      final query = await _firestore
          .collection(_reportsCol)
          .where('anneeSource', isEqualTo: annee)
          .get();
      return query.docs
          .map((doc) => ReportExercice.fromFirestore(doc))
          .toList();
    } catch (e) {
      print('❌ BudgetRepository.getReportsParAnnee: $e');
      return [];
    }
  }

  Future<ReportExercice> creerReportExercice(
      int anneeSource,
      int anneeCible,
      double montant,
      ReportType type, {
        String? notes,
        String? createdBy,
      }) async {
    final report = ReportExercice(
      anneeSource: anneeSource,
      anneeCible: anneeCible,
      type: type,
      montant: montant.abs(),
      statut: ReportStatut.EN_ATTENTE,
      dateCreation: DateTime.now(),
      notes: notes,
      createdBy: createdBy,
    );
    await _firestore.collection(_reportsCol).add(report.toMap());
    return report;
  }

  Future<void> validerReport(String reportId) async {
    await _firestore.collection(_reportsCol).doc(reportId).update({
      'statut': 'TRANSFERE',
      'dateTransfert': FieldValue.serverTimestamp(),
    });
  }

  Future<ReportExercice?> cloturerExercice(int annee, {String? userId}) async {
    final existants = await getReportsParAnnee(annee);
    if (existants.any((r) => r.statut == ReportStatut.TRANSFERE)) {
      print('⚠️ Exercice $annee déjà clôturé');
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
  // STATISTIQUES PAR CATÉGORIE
  // ==========================================================================

  Future<Map<BudgetCategorie, Map<String, double>>> getStatsByCategorie(
      int annee, {
        String? residenceId,
      }) async {
    final lignes = await getByAnneeEnrichi(annee, residenceId: residenceId);
    final stats = <BudgetCategorie, Map<String, double>>{};

    for (final ligne in lignes.where((l) => l.type == LigneType.depense)) {
      if (!stats.containsKey(ligne.categorie)) {
        stats[ligne.categorie] = {'prevu': 0.0, 'reel': 0.0};
      }
      stats[ligne.categorie]!['prevu'] =
          (stats[ligne.categorie]!['prevu'] ?? 0) + ligne.montantPrevu;
      stats[ligne.categorie]!['reel'] =
          (stats[ligne.categorie]!['reel'] ?? 0) + (ligne.montantReel ?? 0);
    }

    return stats;
  }

  // ==========================================================================
  // MÉTHODES PRIVÉES
  // ==========================================================================

  Future<List<LigneBudgetModel>> _filterByResidence(
      List<LigneBudgetModel> lignes, String residenceId) async {
    final List<LigneBudgetModel> filtered = [];
    for (final ligne in lignes) {
      if (ligne.chargeId != null) {
        final charge = await _chargeRepo.getById(ligne.chargeId!);
        if (charge?.residenceId == residenceId) {
          filtered.add(ligne);
        }
      } else {
        filtered.add(ligne);
      }
    }
    return filtered;
  }

  Future<double> _calculerMontantAnnuelCotisation(
      ChargeModel charge, int annee) async {
    if (charge.type == ChargeType.travaux) return 0;

    final moisActifs = _resolveChargeMonths(
        annee, charge.dateDebut, charge.dateFin, charge.dureeMois);
    if (moisActifs.isEmpty) return 0;

    double total = 0;
    for (final _ in moisActifs) {
      final montantMensuel = _resolveMontantMensuel(charge.montant, charge);
      if (montantMensuel <= 0) continue;

      if (charge.modeRepartition == 'INDIVIDUEL' ||
          charge.modeRepartition == 'EGALITAIRE') {
        total += montantMensuel;
      } else {
        total += montantMensuel;
      }
    }
    return total;
  }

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

  List<int> _resolveChargeMonths(
      int annee, DateTime dateDebut, DateTime? dateFin, int? dureeMois) {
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

  BudgetCategorie _mapChargeToBudgetCategorie(
      String categorie, ChargeType type) {
    if (type == ChargeType.travaux) return BudgetCategorie.travaux;
    switch (categorie) {
      case 'ENTRETIEN':
        return BudgetCategorie.entretien;
      case 'COURANTE':
        return BudgetCategorie.chargesCommunes;
      case 'ASSURANCE':
        return BudgetCategorie.assurance;
      default:
        return BudgetCategorie.autre;
    }
  }

  String _categorieToString(BudgetCategorie cat) {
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
}