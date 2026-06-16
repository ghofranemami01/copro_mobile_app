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

  // ✅ MODIFIÉ: Recherche de paiements par chèque avec les nouveaux champs
  Future<List<PaymentModel>> getPaiementsByCheque(String numeroCheque) async {
    try {
      // Recherche dans checkInfo.numeroCheque
      final snapshot1 = await _paiementsRef
          .where('modePaiement', isEqualTo: 'cheque')
          .where('checkInfo.numeroCheque', isEqualTo: numeroCheque)
          .get();
      
      // Recherche dans l'ancien champ numCheque (compatibilité)
      final snapshot2 = await _paiementsRef
          .where('modePaiement', isEqualTo: 'cheque')
          .where('numCheque', isEqualTo: numeroCheque)
          .get();
      
      // Fusionner les résultats sans doublons
      final Map<String, PaymentModel> uniqueResults = {};
      
      for (var doc in snapshot1.docs) {
        uniqueResults[doc.id] = PaymentModel.fromFirestore(doc);
      }
      for (var doc in snapshot2.docs) {
        if (!uniqueResults.containsKey(doc.id)) {
          uniqueResults[doc.id] = PaymentModel.fromFirestore(doc);
        }
      }
      
      return uniqueResults.values.toList();
    } catch (e) {
      debugPrint('❌ Erreur getPaiementsByCheque: $e');
      return [];
    }
  }

  // ✅ NOUVEAU: Recherche par banque émettrice
  Future<List<PaymentModel>> getPaiementsByBanque(String banque) async {
    try {
      final snapshot = await _paiementsRef
          .where('modePaiement', isEqualTo: 'cheque')
          .where('checkInfo.banque', isEqualTo: banque)
          .get();
      return snapshot.docs.map((doc) => PaymentModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('❌ Erreur getPaiementsByBanque: $e');
      return [];
    }
  }

  // ✅ NOUVEAU: Recherche par agence
  Future<List<PaymentModel>> getPaiementsByAgence(String agence) async {
    try {
      final snapshot = await _paiementsRef
          .where('modePaiement', isEqualTo: 'cheque')
          .where('checkInfo.agence', isEqualTo: agence)
          .get();
      return snapshot.docs.map((doc) => PaymentModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('❌ Erreur getPaiementsByAgence: $e');
      return [];
    }
  }

  // ✅ NOUVEAU: Recherche par période d'émission
  Future<List<PaymentModel>> getPaiementsByDateEmission(DateTime startDate, DateTime endDate) async {
    try {
      final snapshot = await _paiementsRef
          .where('modePaiement', isEqualTo: 'cheque')
          .where('checkInfo.dateEmission', isGreaterThanOrEqualTo: _formatDate(startDate))
          .where('checkInfo.dateEmission', isLessThanOrEqualTo: _formatDate(endDate))
          .get();
      return snapshot.docs.map((doc) => PaymentModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('❌ Erreur getPaiementsByDateEmission: $e');
      return [];
    }
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  Future<Map<String, dynamic>> getPaiementsStats() async {
    try {
      final paiements = await getAll();
      final total = paiements.fold(0.0, (sum, p) => sum + p.montant);
      final paid = paiements.where((p) => p.isPaid).fold(0.0, (sum, p) => sum + p.montant);
      final pending = paiements.where((p) => p.isPending).fold(0.0, (sum, p) => sum + p.montant);
      final partial = paiements.where((p) => p.isPartial).fold(0.0, (sum, p) => sum + p.montant);

      // ✅ NOUVEAU: Statistiques sur les chèques
      final cheques = paiements.where((p) => p.isCheckPayment);
      final chequeCount = cheques.length;
      final chequeTotal = cheques.fold(0.0, (sum, p) => sum + p.montant);
      
      // ✅ NOUVEAU: Banques les plus utilisées
      final Map<String, int> bankCounts = {};
      for (final cheque in cheques) {
        final bank = cheque.displayCheckBank;
        if (bank.isNotEmpty) {
          bankCounts[bank] = (bankCounts[bank] ?? 0) + 1;
        }
      }

      return {
        'total': total,
        'paid': paid,
        'pending': pending,
        'partial': partial,
        'count': paiements.length,
        'paidCount': paiements.where((p) => p.isPaid).length,
        // ✅ NOUVEAUX CHAMPS
        'chequeCount': chequeCount,
        'chequeTotal': chequeTotal,
        'bankStats': bankCounts,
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
        'chequeCount': 0,
        'chequeTotal': 0.0,
        'bankStats': {},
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

  // ✅ NOUVEAU: Mise à jour des informations de chèque
  Future<void> updateCheckInfo(String paiementId, CheckInfoModel checkInfo) async {
    await updatePaiement(paiementId, {'checkInfo': checkInfo.toJson()});
  }

  // ✅ NOUVEAU: Mise à jour du statut OCR
  Future<void> updateOcrStatus(String paiementId, String ocrRawText, double confidence) async {
    await updatePaiement(paiementId, {
      'checkInfo.ocrRawText': ocrRawText,
      'checkInfo.ocrConfidence': confidence,
    });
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

  // ✅ NOUVEAU: Stream des paiements par chèque
  Stream<List<PaymentModel>> streamPaiementsByCheque(String numeroCheque) {
    return _paiementsRef
        .where('modePaiement', isEqualTo: 'cheque')
        .where('checkInfo.numeroCheque', isEqualTo: numeroCheque)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => PaymentModel.fromFirestore(doc)).toList());
  }

  // ✅ NOUVEAU: Stream des paiements par banque
  Stream<List<PaymentModel>> streamPaiementsByBanque(String banque) {
    return _paiementsRef
        .where('modePaiement', isEqualTo: 'cheque')
        .where('checkInfo.banque', isEqualTo: banque)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => PaymentModel.fromFirestore(doc)).toList());
  }
}