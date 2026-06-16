import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:copro_mobile_app/data/models/depense_model.dart';

class DepenseRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'depenses';

  // Récupérer toutes les dépenses (avec filtres optionnels)
  Future<List<DepenseModel>> getAll({
    DepenseStatut? statut,
    DepenseCategorie? categorie,
    int? annee,
    String? search,
    String? residenceId,
  }) async {
    try {
      Query query = _firestore.collection(_collection);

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

      final snapshot =
          await query.orderBy('dateCreation', descending: true).get();

      var depenses =
          snapshot.docs.map((doc) => DepenseModel.fromFirestore(doc)).toList();

      print(
          '🔎 DepenseRepository.getAll - avant filtrage: ${depenses.length} docs, residenceId=$residenceId, annee=$annee');

      // Filtrage côté client pour les filtres non supportés par Firestore
      if (annee != null) {
        depenses = depenses.where((d) {
          // Vérifier l'année en priorité sur dateReelle, puis dateCreation, puis datePrevue
          final dateYear =
              d.dateReelle?.year ?? d.datePrevue?.year ?? d.dateCreation.year;
          return dateYear == annee;
        }).toList();
        print(
            '🔎 DepenseRepository.getAll - après filtrage annee=$annee: ${depenses.length} docs restants');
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

  // Récupérer une dépense par ID
  Future<DepenseModel?> getById(String id) async {
    try {
      final doc = await _firestore.collection(_collection).doc(id).get();
      if (doc.exists) {
        return DepenseModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      print('❌ Erreur getDepenseById: $e');
      return null;
    }
  }

  // Récupérer les dépenses par travailId
  Future<List<DepenseModel>> getByTravailId(String travailId) async {
    try {
      final query = await _firestore
          .collection(_collection)
          .where('travailId', isEqualTo: travailId)
          .get();
      return query.docs.map((doc) => DepenseModel.fromFirestore(doc)).toList();
    } catch (e) {
      print('❌ Erreur getByTravailId: $e');
      return [];
    }
  }

  // Créer une dépense
  Future<DepenseModel> create(DepenseModel depense) async {
    final docRef = await _firestore.collection(_collection).add({
      ...depense.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'dateCreation': FieldValue.serverTimestamp(),
    });

    final created = await getById(docRef.id);
    return created!;
  }

  // Mettre à jour une dépense
  Future<void> update(String id, DepenseModel depense) async {
    await _firestore.collection(_collection).doc(id).update(depense.toMap());
  }

  // Supprimer une dépense
  Future<void> delete(String id) async {
    await _firestore.collection(_collection).doc(id).delete();
  }

  // Marquer comme payée
  Future<void> marquerPayee(
      String id, DateTime dateReelle, DepenseModePaiement modePaiement) async {
    await _firestore.collection(_collection).doc(id).update({
      'statut': 'PAYEE',
      'dateReelle': Timestamp.fromDate(dateReelle),
      'modePaiement': _modePaiementToString(modePaiement),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Annuler une dépense
  Future<void> annuler(String id, String motif) async {
    await _firestore.collection(_collection).doc(id).update({
      'statut': 'ANNULEE',
      'motifRejet': motif,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Créer une dépense depuis un travail
  Future<DepenseModel> createFromTravail({
    required String travailId,
    required String titre,
    required double montant,
    required DateTime dateReelle,
    required DepenseModePaiement modePaiement,
    String? reference,
    String? beneficiaire,
    String? chargeId,
    String? factureUrl,
    String? cloudinaryId,
  }) async {
    final depense = DepenseModel(
      libelle: 'Travaux: $titre',
      description: 'Dépense liée aux travaux: $titre',
      categorie: DepenseCategorie.travaux,
      montant: montant,
      statut: DepenseStatut.payee,
      dateReelle: dateReelle,
      modePaiement: modePaiement,
      reference: reference ?? 'TRAV-${travailId.substring(0, 8)}',
      beneficiaire: beneficiaire,
      travailId: travailId,
      chargeId: chargeId,
      factureUrl: factureUrl,
      cloudinaryId: cloudinaryId,
      dateCreation: DateTime.now(),
    );
    return await create(depense);
  }

  // Obtenir les statistiques
  Future<DepenseStats> getStats({int? annee, String? residenceId}) async {
    final depenses = await getAll(annee: annee, residenceId: residenceId);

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

  // Helpers privés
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
