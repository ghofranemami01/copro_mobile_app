// lib/data/repositories/dette_repository.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/dette_model.dart';

class DetteRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference get _dettesRef => _firestore.collection('dettes');

  // ==================== CREATE ====================

  Future<String> createDette(DetteModel dette) async {
    try {
      final docRef = await _dettesRef.add(dette.toMap());
      return docRef.id;
    } catch (e) {
      debugPrint('❌ Erreur createDette: $e');
      rethrow;
    }
  }

  // ==================== READ ====================

  Future<List<DetteModel>> getAll({String? residenceId}) async {
    try {
      Query query = _dettesRef;
      if (residenceId != null && residenceId.isNotEmpty) {
        query = query.where('residenceId', isEqualTo: residenceId);
      }
      final snapshot = await query.get();
      return snapshot.docs.map((doc) => DetteModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('❌ Erreur getAllDettes: $e');
      return [];
    }
  }

  Future<List<DetteModel>> getAllDettes() async {
    return getAll();
  }

  Future<DetteModel?> getById(String detteId) async {
    try {
      final doc = await _dettesRef.doc(detteId).get();
      if (doc.exists) {
        return DetteModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      debugPrint('❌ Erreur getById: $e');
      return null;
    }
  }

  Future<List<DetteModel>> getDettesByAppartement(String appartementId) async {
    try {
      final snapshot = await _dettesRef
          .where('appartementId', isEqualTo: appartementId)
          .get();
      return snapshot.docs.map((doc) => DetteModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('❌ Erreur getDettesByAppartement: $e');
      return [];
    }
  }

  Future<List<DetteModel>> getDettesByResidence(String residenceId) async {
    try {
      final snapshot = await _dettesRef
          .where('residenceId', isEqualTo: residenceId)
          .get();
      return snapshot.docs.map((doc) => DetteModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('❌ Erreur getDettesByResidence: $e');
      return [];
    }
  }

  Future<List<DetteModel>> getDettesImpayees() async {
    try {
      final snapshot = await _dettesRef
          .where('statut', isEqualTo: 'IMPAYEE')
          .get();
      return snapshot.docs.map((doc) => DetteModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('❌ Erreur getDettesImpayees: $e');
      return [];
    }
  }

  // ✅ AJOUTÉ: Récupère les dettes non soldées par copropriétaire
  Future<List<DetteModel>> getDettesNonSoldees(String coproprietaireId) async {
    if (coproprietaireId.isEmpty) return [];

    try {
      final snapshot = await _dettesRef
          .where('coproprietaireId', isEqualTo: coproprietaireId)
          .where('statut', whereNotIn: ['PAYEE'])
          .get();
      return snapshot.docs.map((doc) => DetteModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('❌ Erreur getDettesNonSoldees: $e');
      // Fallback: récupérer toutes les dettes et filtrer côté client
      try {
        final allDettes = await getDettesByCoproprietaire(coproprietaireId);
        return allDettes.where((d) => d.statut != DetteStatut.payee).toList();
      } catch (e2) {
        debugPrint('❌ Erreur fallback getDettesNonSoldees: $e2');
        return [];
      }
    }
  }

  // ✅ AJOUTÉ: Récupère les dettes par copropriétaire
  Future<List<DetteModel>> getDettesByCoproprietaire(String coproprietaireId) async {
    if (coproprietaireId.isEmpty) return [];

    try {
      final snapshot = await _dettesRef
          .where('coproprietaireId', isEqualTo: coproprietaireId)
          .get();
      return snapshot.docs.map((doc) => DetteModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('❌ Erreur getDettesByCoproprietaire: $e');
      return [];
    }
  }

  Future<DetteModel?> getDetteById(String detteId) async {
    try {
      final doc = await _dettesRef.doc(detteId).get();
      if (doc.exists) {
        return DetteModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      debugPrint('❌ Erreur getDetteById: $e');
      return null;
    }
  }

  Future<double> getTotalDettesByAppartement(String appartementId) async {
    try {
      final dettes = await getDettesByAppartement(appartementId);
      return dettes.fold<double>(0.0, (sum, d) => sum + d.montantRestant);
    } catch (e) {
      debugPrint('❌ Erreur getTotalDettesByAppartement: $e');
      return 0.0;
    }
  }

  Future<Map<String, dynamic>> getDettesStats() async {
    try {
      final dettes = await getAll();
      final totalImpayees = dettes.where((d) => d.isUnpaid).fold<double>(0.0, (sum, d) => sum + d.montantRestant);
      final totalPartielles = dettes.where((d) => d.isPartial).fold<double>(0.0, (sum, d) => sum + d.montantRestant);
      final nbImpayees = dettes.where((d) => d.isUnpaid).length;
      final nbPartielles = dettes.where((d) => d.isPartial).length;

      return {
        'totalImpayees': totalImpayees,
        'totalPartielles': totalPartielles,
        'nbImpayees': nbImpayees,
        'nbPartielles': nbPartielles,
        'totalDettes': totalImpayees + totalPartielles,
      };
    } catch (e) {
      debugPrint('❌ Erreur getDettesStats: $e');
      return {
        'totalImpayees': 0.0,
        'totalPartielles': 0.0,
        'nbImpayees': 0,
        'nbPartielles': 0,
        'totalDettes': 0.0,
      };
    }
  }

  // ==================== UPDATE ====================

  Future<void> updateDette(String detteId, Map<String, dynamic> data) async {
    try {
      await _dettesRef.doc(detteId).update({
        ...data,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('❌ Erreur updateDette: $e');
      rethrow;
    }
  }

  // ✅ AJOUTÉ: Affecter un paiement à une dette
  Future<DetteModel?> affecterPaiement(String detteId, double montant, String paiementId) async {
    try {
      final dette = await getDetteById(detteId);
      if (dette == null) throw Exception('Dette non trouvée');

      final nouveauPaye = dette.montantPaye + montant;
      final nouveauRestant = dette.montantRestant - montant;
      final nouveauStatut = nouveauRestant <= 0.01 ? DetteStatut.payee : DetteStatut.partielle;

      await updateDette(detteId, {
        'montantPaye': nouveauPaye,
        'montantRestant': nouveauRestant > 0 ? nouveauRestant : 0.0,
        'statut': nouveauStatut.value,
        if (nouveauStatut == DetteStatut.payee) 'dateSolde': DateTime.now().toIso8601String().split('T').first,
      });

      return await getDetteById(detteId);
    } catch (e) {
      debugPrint('❌ Erreur affecterPaiement: $e');
      return null;
    }
  }

  Future<void> payerPartiellement(String detteId, double montantPaye) async {
    try {
      final dette = await getDetteById(detteId);
      if (dette == null) throw Exception('Dette non trouvée');

      final nouveauPaye = dette.montantPaye + montantPaye;
      final nouveauRestant = dette.montantRestant - montantPaye;
      final nouveauStatut = nouveauRestant <= 0.01 ? DetteStatut.payee : DetteStatut.partielle;

      await updateDette(detteId, {
        'montantPaye': nouveauPaye,
        'montantRestant': nouveauRestant,
        'statut': nouveauStatut.value,
      });
    } catch (e) {
      debugPrint('❌ Erreur payerPartiellement: $e');
      rethrow;
    }
  }

  Future<void> solderDette(String detteId) async {
    try {
      final dette = await getDetteById(detteId);
      if (dette == null) throw Exception('Dette non trouvée');

      await updateDette(detteId, {
        'montantPaye': dette.montantOriginal,
        'montantRestant': 0.0,
        'statut': DetteStatut.payee.value,
        'dateSolde': DateTime.now().toIso8601String().split('T').first,
      });
    } catch (e) {
      debugPrint('❌ Erreur solderDette: $e');
      rethrow;
    }
  }

  // ✅ AJOUTÉ: Incrémenter le compteur de relances
  Future<void> incrementerRelance(String detteId) async {
    try {
      final dette = await getDetteById(detteId);
      if (dette == null) throw Exception('Dette non trouvée');

      await updateDette(detteId, {
        'nbRelances': (dette.nbRelances + 1),
      });
    } catch (e) {
      debugPrint('❌ Erreur incrementerRelance: $e');
      rethrow;
    }
  }

  // ==================== DELETE ====================

  Future<void> deleteDette(String detteId) async {
    try {
      await _dettesRef.doc(detteId).delete();
    } catch (e) {
      debugPrint('❌ Erreur deleteDette: $e');
      rethrow;
    }
  }

  // ==================== STREAMS ====================

  Stream<List<DetteModel>> streamDettesByAppartement(String appartementId) {
    return _dettesRef
        .where('appartementId', isEqualTo: appartementId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => DetteModel.fromFirestore(doc)).toList());
  }

  Stream<List<DetteModel>> streamDettesByCoproprietaire(String coproprietaireId) {
    return _dettesRef
        .where('coproprietaireId', isEqualTo: coproprietaireId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => DetteModel.fromFirestore(doc)).toList());
  }

  Stream<Map<String, dynamic>> streamDettesStats() {
    return _dettesRef.snapshots().map((snapshot) {
      final dettes = snapshot.docs.map((doc) => DetteModel.fromFirestore(doc)).toList();
      final totalImpayees = dettes.where((d) => d.isUnpaid).fold<double>(0.0, (sum, d) => sum + d.montantRestant);
      final totalPartielles = dettes.where((d) => d.isPartial).fold<double>(0.0, (sum, d) => sum + d.montantRestant);
      final nbImpayees = dettes.where((d) => d.isUnpaid).length;
      final nbPartielles = dettes.where((d) => d.isPartial).length;

      return {
        'totalImpayees': totalImpayees,
        'totalPartielles': totalPartielles,
        'nbImpayees': nbImpayees,
        'nbPartielles': nbPartielles,
        'totalDettes': totalImpayees + totalPartielles,
      };
    });
  }
}