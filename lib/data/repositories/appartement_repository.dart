// lib/data/repositories/appartement_repository.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class AppartementRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'appartements';

  CollectionReference get _appartementsRef => _firestore.collection(_collection);

  // ==================== READ ====================

  Future<List<Map<String, dynamic>>> getAll({String? residenceId}) async {
    try {
      Query query = _appartementsRef;

      if (residenceId != null && residenceId.isNotEmpty) {
        query = query.where('residenceDocId', isEqualTo: residenceId);
      }

      final snapshot = await query.get();

      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        data['docId'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      debugPrint('❌ Erreur getAllAppartements: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>?> getById(String id) async {
    try {
      final doc = await _appartementsRef.doc(id).get();
      if (!doc.exists) return null;

      final data = doc.data() as Map<String, dynamic>;
      data['id'] = doc.id;
      data['docId'] = doc.id;
      return data;
    } catch (e) {
      debugPrint('❌ Erreur getAppartementById: $e');
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getByBatiment(String batimentId) async {
    try {
      final snapshot = await _appartementsRef
          .where('batimentDocId', isEqualTo: batimentId)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        data['docId'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      debugPrint('❌ Erreur getAppartementsByBatiment: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>?> getByNumero(String numero, {String? residenceId}) async {
    try {
      Query query = _appartementsRef.where('numero', isEqualTo: numero);

      if (residenceId != null && residenceId.isNotEmpty) {
        query = query.where('residenceDocId', isEqualTo: residenceId);
      }

      final snapshot = await query.limit(1).get();

      if (snapshot.docs.isEmpty) return null;

      final data = snapshot.docs.first.data() as Map<String, dynamic>;
      data['id'] = snapshot.docs.first.id;
      data['docId'] = snapshot.docs.first.id;
      return data;
    } catch (e) {
      debugPrint('❌ Erreur getAppartementByNumero: $e');
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getByProprietaire(String proprietaireId) async {
    try {
      final snapshot = await _appartementsRef
          .where('proprietaireId', isEqualTo: proprietaireId)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        data['docId'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      debugPrint('❌ Erreur getAppartementsByProprietaire: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getByLocataire(String locataireId) async {
    try {
      final snapshot = await _appartementsRef
          .where('locataireId', isEqualTo: locataireId)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        data['docId'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      debugPrint('❌ Erreur getAppartementsByLocataire: $e');
      return [];
    }
  }

  // ==================== STATISTIQUES ====================

  Future<int> count({String? residenceId}) async {
    try {
      Query query = _appartementsRef;
      if (residenceId != null && residenceId.isNotEmpty) {
        query = query.where('residenceDocId', isEqualTo: residenceId);
      }

      // ✅ CORRIGÉ: Utiliser get() puis compter les documents
      final snapshot = await query.get();
      return snapshot.docs.length;
    } catch (e) {
      debugPrint('❌ Erreur countAppartements: $e');
      return 0;
    }
  }

  Future<Map<String, int>> getStatsByType({String? residenceId}) async {
    try {
      final appartements = await getAll(residenceId: residenceId);
      final Map<String, int> stats = {};

      for (final apt in appartements) {
        final type = apt['type']?.toString() ?? 'Inconnu';
        stats[type] = (stats[type] ?? 0) + 1;
      }

      return stats;
    } catch (e) {
      debugPrint('❌ Erreur getStatsByType: $e');
      return {};
    }
  }

  // ==================== STREAMS ====================

  Stream<List<Map<String, dynamic>>> streamAll({String? residenceId}) {
    Query query = _appartementsRef;

    if (residenceId != null && residenceId.isNotEmpty) {
      query = query.where('residenceDocId', isEqualTo: residenceId);
    }

    return query.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        data['docId'] = doc.id;
        return data;
      }).toList();
    });
  }

  Stream<Map<String, dynamic>?> streamById(String id) {
    return _appartementsRef.doc(id).snapshots().map((doc) {
      if (!doc.exists) return null;
      final data = doc.data() as Map<String, dynamic>;
      data['id'] = doc.id;
      data['docId'] = doc.id;
      return data;
    });
  }
}