// lib/data/repositories/paiement_repository.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/paiement_model.dart';

class PaiementRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference get _paiementsRef => _firestore.collection('paiements');
  CollectionReference get _allocationsRef => _firestore.collection('paiement_allocations');

  // ==================== CREATE ====================

  Future<String> createPaiement(PaymentModel paiement) async {
    try {
      final docRef = await _paiementsRef.add(paiement.toMap());
      return docRef.id;
    } catch (e) {
      debugPrint('❌ Erreur createPaiement: $e');
      rethrow;
    }
  }

  Future<void> createAllocation(Map<String, dynamic> allocation) async {
    try {
      await _allocationsRef.add(allocation);
    } catch (e) {
      debugPrint('❌ Erreur createAllocation: $e');
      rethrow;
    }
  }

  // ==================== READ ====================

  /// ✅ AJOUTÉ: Récupère tous les paiements
  Future<List<PaymentModel>> getAll() async {
    try {
      final snapshot = await _paiementsRef.orderBy('datePaiement', descending: true).get();
      return snapshot.docs.map((doc) => PaymentModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('❌ Erreur getAllPaiements: $e');
      return [];
    }
  }

  Future<List<PaymentModel>> getAllPaiements() async {
    return getAll();
  }

  Future<List<PaymentModel>> getPaiementsByAppartement(String appartementId) async {
    try {
      final snapshot = await _paiementsRef
          .where('appartementId', isEqualTo: appartementId)
          .orderBy('datePaiement', descending: true)
          .get();
      return snapshot.docs.map((doc) => PaymentModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('❌ Erreur getPaiementsByAppartement: $e');
      return [];
    }
  }

  Future<PaymentModel?> getPaiementById(String paiementId) async {
    try {
      final doc = await _paiementsRef.doc(paiementId).get();
      if (doc.exists) {
        return PaymentModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      debugPrint('❌ Erreur getPaiementById: $e');
      return null;
    }
  }

  Future<List<PaymentModel>> getPaiementsByCheque(String numCheque) async {
    try {
      final snapshot = await _paiementsRef
          .where('modePaiement', isEqualTo: 'cheque')
          .where('numCheque', isEqualTo: numCheque)
          .get();
      return snapshot.docs.map((doc) => PaymentModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('❌ Erreur getPaiementsByCheque: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> getPaiementsStats() async {
    try {
      final paiements = await getAll();
      final total = paiements.fold(0.0, (sum, p) => sum + p.montant);
      final paid = paiements.where((p) => p.isPaid).fold(0.0, (sum, p) => sum + p.montant);
      final pending = paiements.where((p) => p.isPending).fold(0.0, (sum, p) => sum + p.montant);
      final partial = paiements.where((p) => p.isPartial).fold(0.0, (sum, p) => sum + p.montant);

      return {
        'total': total,
        'paid': paid,
        'pending': pending,
        'partial': partial,
        'count': paiements.length,
        'paidCount': paiements.where((p) => p.isPaid).length,
      };
    } catch (e) {
      debugPrint('❌ Erreur getPaiementsStats: $e');
      return {
        'total': 0.0,
        'paid': 0.0,
        'pending': 0.0,
        'partial': 0.0,
        'count': 0,
        'paidCount': 0,
      };
    }
  }

  // ==================== UPDATE ====================

  Future<void> updatePaiement(String paiementId, Map<String, dynamic> data) async {
    try {
      await _paiementsRef.doc(paiementId).update({
        ...data,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('❌ Erreur updatePaiement: $e');
      rethrow;
    }
  }

  Future<void> updatePaiementStatus(String paiementId, String status) async {
    await updatePaiement(paiementId, {'status': status});
  }

  // ==================== DELETE ====================

  Future<void> deletePaiement(String paiementId) async {
    try {
      final allocations = await _allocationsRef.where('paiementId', isEqualTo: paiementId).get();
      final batch = _firestore.batch();

      for (var alloc in allocations.docs) {
        batch.delete(alloc.reference);
      }
      batch.delete(_paiementsRef.doc(paiementId));
      await batch.commit();
    } catch (e) {
      debugPrint('❌ Erreur deletePaiement: $e');
      rethrow;
    }
  }

  // ==================== STREAMS ====================

  Stream<List<PaymentModel>> streamPaiements() {
    return _paiementsRef
        .orderBy('datePaiement', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => PaymentModel.fromFirestore(doc)).toList());
  }

  Stream<List<PaymentModel>> streamPaiementsByAppartement(String appartementId) {
    return _paiementsRef
        .where('appartementId', isEqualTo: appartementId)
        .orderBy('datePaiement', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => PaymentModel.fromFirestore(doc)).toList());
  }
}