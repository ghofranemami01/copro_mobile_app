import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../data/models/charge_model.dart';

class ChargeService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'charges';

  // ==========================================================================
  // Récupérer toutes les charges
  // ==========================================================================

  /// Récupère toutes les charges, optionnellement filtrées par résidence
  Future<List<ChargeModel>> getAllCharges({String? residenceId}) async {
    try {
      Query query = _firestore.collection(_collection);

      if (residenceId != null && residenceId.isNotEmpty) {
        query = query.where('residenceId', isEqualTo: residenceId);
      }

      final snapshot = await query.orderBy('libelle').get();

      return snapshot.docs
          .map((doc) => ChargeModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      debugPrint('❌ ChargeService.getAllCharges: $e');
      return [];
    }
  }

  // ==========================================================================
  // Récupérer les charges par type
  // ==========================================================================

  /// Récupère les charges par type enum (fixe, travaux, variable)
  Future<List<ChargeModel>> getChargesByType(
    ChargeType type, {
    String? residenceId,
  }) async {
    try {
      final typeString = _typeToString(type);

      Query query = _firestore
          .collection(_collection)
          .where('type_charge', isEqualTo: typeString);

      if (residenceId != null && residenceId.isNotEmpty) {
        query = query.where('residenceId', isEqualTo: residenceId);
      }

      final snapshot = await query.get();

      return snapshot.docs
          .map((doc) => ChargeModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      debugPrint('❌ ChargeService.getChargesByType: $e');
      return [];
    }
  }

  // ==========================================================================
  // Récupérer une charge par ID
  // ==========================================================================

  /// Récupère une charge spécifique par son ID
  Future<ChargeModel?> getChargeById(String id) async {
    try {
      final doc = await _firestore.collection(_collection).doc(id).get();
      if (doc.exists) {
        return ChargeModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      debugPrint('❌ ChargeService.getChargeById: $e');
      return null;
    }
  }

  // ==========================================================================
  // Récupérer les charges actives uniquement
  // ==========================================================================

  /// Récupère uniquement les charges actives
  Future<List<ChargeModel>> getActiveCharges({String? residenceId}) async {
    try {
      Query query = _firestore
          .collection(_collection)
          .where('statut', isEqualTo: 'ACTIVE');

      if (residenceId != null && residenceId.isNotEmpty) {
        query = query.where('residenceId', isEqualTo: residenceId);
      }

      final snapshot = await query.orderBy('libelle').get();

      return snapshot.docs
          .map((doc) => ChargeModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      debugPrint('❌ ChargeService.getActiveCharges: $e');
      return [];
    }
  }

  // ==========================================================================
  // Statistiques
  // ==========================================================================

  /// Calcule les statistiques des charges avec montant annuel réel
  Future<Map<String, dynamic>> getChargeStats({String? residenceId}) async {
    try {
      final charges = await getAllCharges(residenceId: residenceId);

      double totalFixes = 0;
      double totalTravaux = 0;
      double totalVariables = 0;
      double totalAnnuelReel = 0;

      for (var charge in charges) {
        switch (charge.type) {
          case ChargeType.fixe:
            totalFixes += charge.montant;
            totalAnnuelReel += _calculerMontantAnnuel(charge);
            break;
          case ChargeType.travaux:
            totalTravaux += charge.montant;
            totalAnnuelReel += charge.montant;
            break;
          case ChargeType.variable:
            totalVariables += charge.montant;
            totalAnnuelReel += charge.montant * 12;
            break;
        }
      }

      return {
        'total': charges.length,
        'fixes': charges.where((c) => c.type == ChargeType.fixe).length,
        'travaux': charges.where((c) => c.type == ChargeType.travaux).length,
        'variables': charges.where((c) => c.type == ChargeType.variable).length,
        'totalFixes': totalFixes,
        'totalTravaux': totalTravaux,
        'totalVariables': totalVariables,
        'totalAnnuel': totalAnnuelReel,
        'actives': charges.where((c) => c.statut == ChargeStatus.active).length,
        'terminees':
            charges.where((c) => c.statut == ChargeStatus.terminee).length,
        'suspendues':
            charges.where((c) => c.statut == ChargeStatus.suspendue).length,
        'planifiees':
            charges.where((c) => c.statut == ChargeStatus.planifiee).length,
      };
    } catch (e) {
      debugPrint('❌ ChargeService.getChargeStats: $e');
      return {
        'total': 0,
        'fixes': 0,
        'travaux': 0,
        'variables': 0,
        'totalFixes': 0,
        'totalTravaux': 0,
        'totalVariables': 0,
        'totalAnnuel': 0,
        'actives': 0,
        'terminees': 0,
        'suspendues': 0,
        'planifiees': 0,
      };
    }
  }

  // ==========================================================================
  // CRUD — CREATE, UPDATE, DELETE
  // ==========================================================================

  /// Crée une nouvelle charge
  Future<String?> createCharge(ChargeModel charge) async {
    try {
      final docRef = await _firestore.collection(_collection).add({
        ...charge.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      return docRef.id;
    } catch (e) {
      debugPrint('❌ ChargeService.createCharge: $e');
      return null;
    }
  }

  /// Met à jour une charge existante
  Future<bool> updateCharge(String id, ChargeModel charge) async {
    try {
      await _firestore.collection(_collection).doc(id).update(charge.toMap());
      return true;
    } catch (e) {
      debugPrint('❌ ChargeService.updateCharge: $e');
      return false;
    }
  }

  /// Supprime une charge
  Future<bool> deleteCharge(String id) async {
    try {
      await _firestore.collection(_collection).doc(id).delete();
      return true;
    } catch (e) {
      debugPrint('❌ ChargeService.deleteCharge: $e');
      return false;
    }
  }

  // ==========================================================================
  // Helpers privés
  // ==========================================================================

  /// Calcule le montant annuel réel d'une charge fixe
  double _calculerMontantAnnuel(ChargeModel charge) {
    if (charge.type != ChargeType.fixe) return charge.montant;

    final now = DateTime.now();
    final debut = charge.dateDebut;
    final fin = charge.dateFin ?? DateTime(now.year + 10, now.month, now.day);

    int moisActifs =
        (fin.year - debut.year) * 12 + (fin.month - debut.month) + 1;

    if (moisActifs > 12) moisActifs = 12;
    if (moisActifs < 1) moisActifs = 1;

    return charge.montant * moisActifs;
  }

  /// Convertit un enum ChargeType en string Firestore
  String _typeToString(ChargeType type) {
    switch (type) {
      case ChargeType.fixe:
        return 'FIXE';
      case ChargeType.travaux:
        return 'TRAVAUX';
      case ChargeType.variable:
        return 'VARIABLE';
    }
  }
}
