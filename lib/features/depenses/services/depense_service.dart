import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:copro_mobile_app/data/models/depense_model.dart';
import 'package:copro_mobile_app/data/repositories/budget_repository.dart';
import 'package:copro_mobile_app/features/budget/services/budget_service.dart'
    hide DepenseStats;
import 'package:copro_mobile_app/core/services/cloudinary_service.dart';

class DepenseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'depenses';

  final BudgetService _budgetService = BudgetService();
  final BudgetRepository _budgetRepository = BudgetRepository();
  final CloudinaryService _cloudinaryService = CloudinaryService();

  // ── Lecture ───────────────────────────────────────────────────────────────

  Future<DepenseModel?> getById(String id) async {
    final doc = await _firestore.collection(_collection).doc(id).get();
    if (!doc.exists) return null;
    return DepenseModel.fromFirestore(doc);
  }

  Future<List<DepenseModel>> getAll({
    DepenseStatut? statut,
    DepenseCategorie? categorie,
    int? annee,
    String? search,
    String? residenceId,
    int limit = 100,
  }) async {
    try {
      Query query = _firestore
          .collection(_collection)
          .orderBy('dateCreation', descending: true);

      if (statut != null) {
        query = query.where('statut', isEqualTo: _statutToString(statut));
      }
      if (categorie != null) {
        query =
            query.where('categorie', isEqualTo: _categorieToString(categorie));
      }
      if (residenceId != null && residenceId.isNotEmpty) {
        query = query.where('residenceId', isEqualTo: residenceId);
      }

      final snapshot = await query.limit(limit).get();
      var depenses =
          snapshot.docs.map((doc) => DepenseModel.fromFirestore(doc)).toList();

      if (annee != null) {
        depenses = depenses.where((d) {
          final date = d.dateReelle;
          return date != null && date.year == annee;
        }).toList();
      }

      if (search != null && search.isNotEmpty) {
        final term = search.toLowerCase();
        depenses = depenses
            .where((d) =>
                d.libelle.toLowerCase().contains(term) ||
                (d.description?.toLowerCase().contains(term) ?? false) ||
                (d.beneficiaire?.toLowerCase().contains(term) ?? false))
            .toList();
      }

      return depenses;
    } catch (e) {
      print('❌ Erreur getAllDepenses: $e');
      return [];
    }
  }

  Future<List<DepenseModel>> getByTravailId(String travailId) async {
    final snapshot = await _firestore
        .collection(_collection)
        .where('travailId', isEqualTo: travailId)
        .get();
    return snapshot.docs.map((doc) => DepenseModel.fromFirestore(doc)).toList();
  }

  // ── Statistiques ──────────────────────────────────────────────────────────

  /// Calcule les stats à partir d'une liste déjà chargée (pas de requête Firestore).
  DepenseStats computeStats(List<DepenseModel> depenses) {
    double totalPaye = 0;
    double totalEngage = 0;
    double totalPrevu = 0;

    for (final d in depenses) {
      switch (d.statut) {
        case DepenseStatut.payee:
          totalPaye += d.montant;
          break;
        case DepenseStatut.engagee:
          totalEngage += d.montant;
          break;
        case DepenseStatut.prevue:
          totalPrevu += d.montant;
          break;
        default:
          break;
      }
    }

    return DepenseStats(
      totalPaye: totalPaye,
      totalEngage: totalEngage,
      totalPrevu: totalPrevu,
      total: depenses.length,
    );
  }

  /// Calcule les stats depuis Firestore (utile si on n'a pas la liste en mémoire).
  Future<DepenseStats> getStats({int? annee, String? residenceId}) async {
    final depenses = await getAll(annee: annee, residenceId: residenceId);
    return computeStats(depenses);
  }

  // ── Solde de caisse (logique du provider migrée ici) ─────────────────────

  /// Retourne le solde de caisse disponible ainsi que le montant encaissé
  /// depuis les budgets de l'année courante.
  Future<({double soldeCaisse, double montantEncaisse})>
      getSoldeCaisse() async {
    try {
      final annee = DateTime.now().year;
      final resume = await _budgetRepository.calculerResumeFinancier(annee);
      final montantEncaisse = resume.montantEncaisse;
      return (soldeCaisse: montantEncaisse, montantEncaisse: montantEncaisse);
    } catch (_) {
      return (soldeCaisse: 0.0, montantEncaisse: 0.0);
    }
  }

  /// Extrait les années disponibles depuis une liste de dépenses.
  List<int> computeAvailableYears(List<DepenseModel> depenses) {
    final years = <int>{};
    for (final d in depenses) {
      final date = d.dateReelle ?? d.datePrevue;
      if (date != null) years.add(date.year);
    }
    final sorted = years.toList()..sort((a, b) => b.compareTo(a));
    return sorted.isEmpty ? [DateTime.now().year] : sorted;
  }

  // ── Création ──────────────────────────────────────────────────────────────

  Future<DepenseModel> create({
    required DepenseModel depense,
    String? fichierPath,
    Function(double)? onProgress,
    String? userId,
  }) async {
    final anneeActuelle = DateTime.now().year;
    String? factureUrl;
    String? cloudinaryId;

    // 1. Vérifier le solde si PAYEE
    if (depense.statut == DepenseStatut.payee) {
      final soldeDisponible =
          await _budgetService.calculerSoldeCaisse(anneeActuelle);
      if (soldeDisponible < depense.montant) {
        throw Exception(
          '❌ SOLDE INSUFFISANT!\n'
          'Caisse disponible: ${soldeDisponible.toStringAsFixed(2)} DT\n'
          'Montant demandé: ${depense.montant.toStringAsFixed(2)} DT\n'
          'Impossible de créer cette dépense.',
        );
      }
    }

    onProgress?.call(10);

    // 2. Upload facture
    if (fichierPath != null) {
      try {
        final result = await _cloudinaryService.uploadImageFile(
          File(fichierPath),
          onProgress: (double p) => onProgress?.call(10 + (p * 0.5)),
        );
        if (result != null) {
          factureUrl = result;
          cloudinaryId = null;
        }
      } catch (e) {
        print('❌ Erreur upload facture: $e');
      }
    }

    onProgress?.call(60);

    // 3. Créer dans Firestore
    final data = depense
        .copyWith(
          factureUrl: factureUrl,
          cloudinaryId: cloudinaryId,
          createdBy: userId,
        )
        .toMap(isUpdate: false);

    final docRef = await _firestore.collection(_collection).add(data);
    final createdDepense = depense.copyWith(id: docRef.id);

    onProgress?.call(80);

    // 4. Soustraire du budget si PAYEE
    if (depense.statut == DepenseStatut.payee) {
      await _budgetService.soustraireDepenseDuSolde(
        depense.montant,
        anneeActuelle,
        chargeId: depense.chargeId,
      );
    }

    onProgress?.call(100);
    return createdDepense;
  }

  // ── Mise à jour ───────────────────────────────────────────────────────────

  Future<DepenseModel> update({
    required String id,
    required DepenseModel depense,
    String? userId,
  }) async {
    final ancienne = await getById(id);
    if (ancienne == null) throw Exception('Dépense introuvable');

    final anneeActuelle = DateTime.now().year;

    // Vérifier le solde si passage à PAYEE
    if (depense.statut == DepenseStatut.payee &&
        ancienne.statut != DepenseStatut.payee) {
      final soldeDisponible =
          await _budgetService.calculerSoldeCaisse(anneeActuelle);
      if (soldeDisponible < depense.montant) {
        throw Exception('Solde insuffisant pour payer cette dépense. '
            'Disponible: ${soldeDisponible.toStringAsFixed(2)} DT');
      }
    }

    await _firestore.collection(_collection).doc(id).update(
          depense.copyWith(updatedAt: DateTime.now()).toMap(isUpdate: true),
        );

    final updated = await getById(id);
    if (updated == null)
      throw Exception('Dépense introuvable après mise à jour');

    // Soustraire si passage à PAYEE
    if (updated.statut == DepenseStatut.payee &&
        ancienne.statut != DepenseStatut.payee) {
      await _budgetService.soustraireDepenseDuSolde(
        updated.montant,
        anneeActuelle,
        chargeId: updated.chargeId,
      );
    }

    return updated;
  }

  // ── Transitions de statut ─────────────────────────────────────────────────

  Future<DepenseModel> marquerPayee({
    required String id,
    required DateTime dateReelle,
    required DepenseModePaiement modePaiement,
    String? userId,
  }) async {
    final depense = await getById(id);
    if (depense == null) throw Exception('Dépense introuvable');

    final anneeActuelle = DateTime.now().year;
    final soldeDisponible =
        await _budgetService.calculerSoldeCaisse(anneeActuelle);

    if (soldeDisponible < depense.montant) {
      throw Exception('Solde insuffisant pour payer cette dépense. '
          'Disponible: ${soldeDisponible.toStringAsFixed(2)} DT');
    }

    await _firestore.collection(_collection).doc(id).update({
      'statut': 'PAYEE',
      'dateReelle': Timestamp.fromDate(dateReelle),
      'modePaiement': _modePaiementToString(modePaiement),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await _budgetService.soustraireDepenseDuSolde(
      depense.montant,
      anneeActuelle,
      chargeId: depense.chargeId,
    );

    return (await getById(id))!;
  }

  Future<DepenseModel> annuler({
    required String id,
    required String motif,
    String? userId,
  }) async {
    await _firestore.collection(_collection).doc(id).update({
      'statut': 'ANNULEE',
      'motifRejet': motif,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return (await getById(id))!;
  }

  // ── Création depuis travail ───────────────────────────────────────────────

  Future<DepenseModel> createFromTravail({
    required String travailId,
    required String titre,
    required double montant,
    required DateTime dateReelle,
    required DepenseModePaiement modePaiement,
    String? reference,
    String? beneficiaire,
    String? chargeId,
    String? facturePath,
    Function(double)? onProgress,
    String? userId,
  }) async {
    onProgress?.call(10);

    final anneeActuelle = DateTime.now().year;
    final soldeDisponible =
        await _budgetService.calculerSoldeCaisse(anneeActuelle);

    if (soldeDisponible < montant) {
      throw Exception('❌ SOLDE INSUFFISANT!\n'
          'Caisse disponible: ${soldeDisponible.toStringAsFixed(2)} DT\n'
          'Montant du travail: ${montant.toStringAsFixed(2)} DT');
    }

    onProgress?.call(30);

    String? factureUrl;
    String? cloudinaryId;
    if (facturePath != null) {
      try {
        final result = await _cloudinaryService.uploadImageFile(
          File(facturePath),
          onProgress: (double p) => onProgress?.call(30 + (p * 0.4)),
        );
        if (result != null) {
          factureUrl = result;
          cloudinaryId = null;
        }
      } catch (e) {
        print('Erreur upload facture: $e');
      }
    }

    onProgress?.call(70);

    final depense = DepenseModel(
      libelle: 'Travaux: $titre',
      description: 'Dépense liée aux travaux: $titre',
      categorie: DepenseCategorie.travaux,
      montant: montant,
      statut: DepenseStatut.payee,
      dateReelle: dateReelle,
      dateCreation: DateTime.now(),
      modePaiement: modePaiement,
      reference: reference ?? 'TRAV-${travailId.substring(0, 8)}',
      beneficiaire: beneficiaire,
      travailId: travailId,
      chargeId: chargeId,
      factureUrl: factureUrl,
      cloudinaryId: cloudinaryId,
      createdBy: userId,
    );

    final docRef =
        await _firestore.collection(_collection).add(depense.toMap());
    final created = depense.copyWith(id: docRef.id);

    onProgress?.call(90);

    await _budgetService.soustraireDepenseDuSolde(
      montant,
      anneeActuelle,
      chargeId: chargeId,
    );

    onProgress?.call(100);
    return created;
  }

  // ── Suppression ───────────────────────────────────────────────────────────

  Future<void> delete(String id) async {
    await _firestore.collection(_collection).doc(id).delete();
  }

  // ── Helpers privés ────────────────────────────────────────────────────────

  String _statutToString(DepenseStatut statut) {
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

  String _categorieToString(DepenseCategorie cat) {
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

  String _modePaiementToString(DepenseModePaiement mode) {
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
}
