import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:copro_mobile_app/data/models/charge_model.dart';
import 'package:copro_mobile_app/data/models/depense_model.dart';
import 'package:copro_mobile_app/data/models/dette_model.dart';
import 'package:copro_mobile_app/data/models/paiement_model.dart';
import 'package:flutter/foundation.dart';

/// Script de diagnostic pour vérifier les données du budget en Firestore
Future<void> debugBudgetData() async {
  debugPrint('\n');
  debugPrint('=' * 80);
  debugPrint('🔍 DIAGNOSTIC BUDGET - Vérification des données Firestore');
  debugPrint('=' * 80);

  final firestore = FirebaseFirestore.instance;
  final currentYear = DateTime.now().year;

  try {
    // ========================================================================
    // 1. CHARGES
    // ========================================================================
    debugPrint('\n📋 CHARGES');
    debugPrint('-' * 80);
    final chargesSnap = await firestore.collection('charges').get();
    debugPrint('Total charges: ${chargesSnap.docs.length}');

    final chargesActives = chargesSnap.docs.where((doc) {
      final charge = ChargeModel.fromFirestore(doc);
      return charge.statut == ChargeStatus.active;
    }).toList();
    debugPrint('Charges ACTIVES: ${chargesActives.length}');

    for (final doc in chargesActives.take(3)) {
      final charge = ChargeModel.fromFirestore(doc);
      debugPrint(
          '  • ${charge.libelle} (${charge.categorie}) - ${charge.montant} DT');
    }

    if (chargesActives.isEmpty) {
      debugPrint('  ❌ PROBLÈME: Pas de charges actives! Le budget prévu sera 0');
    }

    // ========================================================================
    // 2. DÉPENSES
    // ========================================================================
    debugPrint('\n💸 DÉPENSES');
    debugPrint('-' * 80);
    final depensesSnap = await firestore.collection('depenses').get();
    final allDepenses = depensesSnap.docs
        .map((doc) => DepenseModel.fromFirestore(doc))
        .toList();

    debugPrint('Total dépenses: ${allDepenses.length}');

    // Par année
    final depensesByYear = <int, List<DepenseModel>>{};
    for (final d in allDepenses) {
      final year = d.dateReelle?.year ?? d.datePrevue?.year ?? 0;
      if (year > 0) {
        depensesByYear.putIfAbsent(year, () => []).add(d);
      }
    }

    for (final year in depensesByYear.keys.toList()..sort()) {
      final depenses = depensesByYear[year]!;
      debugPrint('  Année $year: ${depenses.length} dépenses');

      final byStatus = <String, List<DepenseModel>>{};
      for (final d in depenses) {
        final status = d.statut.toString().split('.').last;
        byStatus.putIfAbsent(status, () => []).add(d);
      }

      for (final status in byStatus.keys) {
        final count = byStatus[status]!.length;
        final total = byStatus[status]!.fold(0.0, (s, d) => s + d.montant);
        debugPrint('    ├─ $status: $count dépenses (Total: $total DT)');
      }
    }

    // Pour l'année courante
    final depensesN = allDepenses.where((d) {
      final year = d.dateReelle?.year ?? d.datePrevue?.year ?? 0;
      return year == currentYear;
    }).toList();

    if (depensesN.isEmpty) {
      debugPrint('  ⚠️  ALERTE: Pas de dépenses pour l\'année $currentYear');
    }

    // ========================================================================
    // 3. PAIEMENTS
    // ========================================================================
    debugPrint('\n💵 PAIEMENTS');
    debugPrint('-' * 80);
    final paiementsSnap = await firestore.collection('paiements').get();
    final allPaiements = paiementsSnap.docs
        .map((doc) => PaymentModel.fromFirestore(doc))
        .toList();

    debugPrint('Total paiements: ${allPaiements.length}');

    // ✅ CORRIGÉ: Utiliser datePaiement.year au lieu de annee
    // ✅ CORRIGÉ: Utiliser montant au lieu de amount
    final paiementsPaid = allPaiements
        .where((p) => p.isPaid && p.datePaiement.year == currentYear)
        .toList();
    final totalEncaisse = paiementsPaid.fold(0.0, (s, p) => s + p.montant);

    debugPrint('Paiements PAYÉS année $currentYear: ${paiementsPaid.length}');
    debugPrint('Montant encaissé: ${totalEncaisse.toStringAsFixed(2)} DT');

    if (paiementsPaid.isEmpty) {
      debugPrint('  ⚠️  ALERTE: Pas de paiements pour l\'année $currentYear');
    }

    // ========================================================================
    // 4. DETTES
    // ========================================================================
    debugPrint('\n📊 DETTES');
    debugPrint('-' * 80);
    final dettesSnap = await firestore.collection('dettes').get();
    final allDettes =
    dettesSnap.docs.map((doc) => DetteModel.fromFirestore(doc)).toList();

    debugPrint('Total dettes: ${allDettes.length}');

    final dettesN = allDettes.where((d) => d.annee == currentYear).toList();
    final resteAEncaisser = dettesN.fold(0.0, (s, d) => s + d.montantRestant);

    debugPrint('Dettes année $currentYear: ${dettesN.length}');
    debugPrint('Reste à encaisser: ${resteAEncaisser.toStringAsFixed(2)} DT');

    // ========================================================================
    // 5. LIGNES BUDGÉTAIRES
    // ========================================================================
    debugPrint('\n📈 LIGNES BUDGÉTAIRES');
    debugPrint('-' * 80);
    final lignesSnap = await firestore
        .collection('budget_lignes')
        .where('annee', isEqualTo: currentYear)
        .get();
    debugPrint('Lignes budgétaires année $currentYear: ${lignesSnap.docs.length}');

    if (lignesSnap.docs.isEmpty) {
      debugPrint('  ❌ PROBLÈME: Pas de lignes budgétaires pour $currentYear');
      debugPrint('     → Les lignes doivent être générées depuis les charges');
    }

    // ========================================================================
    // RÉSUMÉ
    // ========================================================================
    debugPrint('\n${'=' * 80}');
    debugPrint('📊 RÉSUMÉ POUR L\'ANNÉE $currentYear');
    debugPrint('=' * 80);

    debugPrint('✓ Charges actives: ${chargesActives.length}');
    debugPrint('✓ Dépenses: ${depensesN.length}');
    debugPrint('✓ Paiements payés: ${paiementsPaid.length}');
    debugPrint('✓ Dettes: ${dettesN.length}');
    debugPrint('✓ Lignes budgétaires: ${lignesSnap.docs.length}');

    debugPrint('\n💡 SOLUTIONS SI VALEURS = 0:');
    if (chargesActives.isEmpty) {
      debugPrint('   1️⃣  Créer des CHARGES actives (catégorie, montant, dates)');
    }
    if (lignesSnap.docs.isEmpty) {
      debugPrint('   2️⃣  Générer LIGNES BUDGÉTAIRES depuis les charges');
    }
    if (depensesN.isEmpty) {
      debugPrint('   3️⃣  Créer des DÉPENSES (statut: payee/engagee/prevue)');
    }
    if (paiementsPaid.isEmpty) {
      debugPrint('   4️⃣  Enregistrer des PAIEMENTS (status: paid)');
    }

    debugPrint('\n${'=' * 80}');
  } catch (e) {
    debugPrint('❌ ERREUR: $e');
  }
}