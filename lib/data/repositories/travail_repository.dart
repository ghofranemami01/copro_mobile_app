// lib/data/repositories/travail_repository.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/travail_model.dart';

class TravailRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'travaux';

  CollectionReference get _travauxRef => _firestore.collection(_collection);

  // ==================== CREATE ====================

  Future<String> create(TravailModel travail) async {
    try {
      final docRef = await _travauxRef.add(travail.toMap());
      return docRef.id;
    } catch (e) {
      debugPrint('❌ Erreur createTravail: $e');
      rethrow;
    }
  }

  // ==================== READ ====================

  Future<TravailModel?> getById(String id) async {
    try {
      final doc = await _travauxRef.doc(id).get();
      if (!doc.exists) return null;
      return TravailModel.fromFirestore(doc);
    } catch (e) {
      debugPrint('❌ Erreur getTravailById: $e');
      return null;
    }
  }

  Future<List<TravailModel>> getAll({
    String? residenceId,
    String? statut,
    String? categorie,
    int? annee,
  }) async {
    try {
      Query query = _travauxRef;

      if (residenceId != null && residenceId.isNotEmpty) {
        query = query.where('residenceId', isEqualTo: residenceId);
      }
      if (statut != null && statut.isNotEmpty) {
        query = query.where('statut', isEqualTo: statut);
      }
      if (categorie != null && categorie.isNotEmpty) {
        query = query.where('categorie', isEqualTo: categorie);
      }
      if (annee != null) {
        final startDate = DateTime(annee);
        final endDate = DateTime(annee + 1);
        query = query
            .where('dateDemande', isGreaterThanOrEqualTo: startDate)
            .where('dateDemande', isLessThan: endDate);
      }

      final snapshot = await query.orderBy('dateDemande', descending: true).get();
      return snapshot.docs.map((doc) => TravailModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('❌ Erreur getAllTravaux: $e');
      return [];
    }
  }

  Future<List<TravailModel>> getByCoproprietaire(String coproprietaireId) async {
    try {
      final snapshot = await _travauxRef
          .where('demandeurId', isEqualTo: coproprietaireId)
          .orderBy('dateDemande', descending: true)
          .get();
      return snapshot.docs.map((doc) => TravailModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('❌ Erreur getTravauxByCoproprietaire: $e');
      return [];
    }
  }

  Future<List<TravailModel>> getEnAttente() async {
    try {
      final snapshot = await _travauxRef
          .where('statut', isEqualTo: 'EN_ATTENTE')
          .orderBy('dateDemande', descending: true)
          .get();
      return snapshot.docs.map((doc) => TravailModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('❌ Erreur getTravauxEnAttente: $e');
      return [];
    }
  }

  // ==================== UPDATE ====================

  Future<void> update(String id, TravailModel travail) async {
    try {
      await _travauxRef.doc(id).update(travail.toMap());
    } catch (e) {
      debugPrint('❌ Erreur updateTravail: $e');
      rethrow;
    }
  }

  Future<void> updateStatus(String id, String statut) async {
    try {
      await _travauxRef.doc(id).update({
        'statut': statut,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('❌ Erreur updateTravailStatus: $e');
      rethrow;
    }
  }

  Future<void> approuver(String id, String approbateurId, String approbateurNom) async {
    try {
      await _travauxRef.doc(id).update({
        'statut': 'APPROUVE',
        'approbateurId': approbateurId,
        'approbateurNom': approbateurNom,
        'dateApprobation': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('❌ Erreur approuverTravail: $e');
      rethrow;
    }
  }

  Future<void> rejeter(String id, String motif, String approbateurId, String approbateurNom) async {
    try {
      await _travauxRef.doc(id).update({
        'statut': 'REJETE',
        'approbateurId': approbateurId,
        'approbateurNom': approbateurNom,
        'dateApprobation': FieldValue.serverTimestamp(),
        'motifRejet': motif,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('❌ Erreur rejeterTravail: $e');
      rethrow;
    }
  }

  // ==================== DELETE ====================

  Future<void> delete(String id) async {
    try {
      await _travauxRef.doc(id).delete();
    } catch (e) {
      debugPrint('❌ Erreur deleteTravail: $e');
      rethrow;
    }
  }

  // ==================== STREAMS ====================

  Stream<List<TravailModel>> streamByResidence(String residenceId) {
    return _travauxRef
        .where('residenceId', isEqualTo: residenceId)
        .orderBy('dateDemande', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => TravailModel.fromFirestore(doc)).toList());
  }

  Stream<List<TravailModel>> streamEnAttente() {
    return _travauxRef
        .where('statut', isEqualTo: 'EN_ATTENTE')
        .orderBy('dateDemande', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => TravailModel.fromFirestore(doc)).toList());
  }
}