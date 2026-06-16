import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/charge_model.dart';

class ChargeRepository {
  final FirebaseFirestore _firestore;
  final String _collection;

  ChargeRepository({
    FirebaseFirestore? firestore,
    String collection = 'charges',
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _collection = collection;

  // Récupérer toutes les charges avec filtrage par résidence
  Future<List<ChargeModel>> getAll({String? residenceId}) async {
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
      print('❌ ChargeRepository.getAll: $e');
      return [];
    }
  }

  // Récupérer une charge par ID
  Future<ChargeModel?> getById(String id) async {
    try {
      final doc = await _firestore.collection(_collection).doc(id).get();
      if (!doc.exists) return null;
      return ChargeModel.fromFirestore(doc);
    } catch (e) {
      print('❌ ChargeRepository.getById: $e');
      return null;
    }
  }

  // Récupérer les charges par type
  Future<List<ChargeModel>> getByType(
    ChargeType type, {
    String? residenceId,
  }) async {
    try {
      Query query = _firestore
          .collection(_collection)
          .where('type_charge', isEqualTo: _typeToString(type));

      if (residenceId != null && residenceId.isNotEmpty) {
        query = query.where('residenceId', isEqualTo: residenceId);
      }

      final snapshot = await query.get();

      return snapshot.docs
          .map((doc) => ChargeModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      print('❌ ChargeRepository.getByType: $e');
      return [];
    }
  }

  // Récupérer les charges actives
  Future<List<ChargeModel>> getActive({String? residenceId}) async {
    try {
      Query query = _firestore
          .collection(_collection)
          .where('statut', isEqualTo: 'ACTIVE');

      if (residenceId != null && residenceId.isNotEmpty) {
        query = query.where('residenceId', isEqualTo: residenceId);
      }

      final snapshot = await query.get();

      return snapshot.docs
          .map((doc) => ChargeModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      print('❌ ChargeRepository.getActive: $e');
      return [];
    }
  }

  // Statistiques des charges
  Future<Map<String, dynamic>> getStats({String? residenceId}) async {
    try {
      final charges = await getAll(residenceId: residenceId);

      double totalFixes = 0;
      double totalTravaux = 0;
      double totalVariables = 0;

      for (final charge in charges) {
        switch (charge.type) {
          case ChargeType.fixe:
            totalFixes += charge.montant;
            break;
          case ChargeType.travaux:
            totalTravaux += charge.montant;
            break;
          case ChargeType.variable:
            totalVariables += charge.montant;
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
        'totalAnnuel': (totalFixes * 12) + totalTravaux + totalVariables,
      };
    } catch (e) {
      print('❌ ChargeRepository.getStats: $e');
      return {
        'total': 0,
        'fixes': 0,
        'travaux': 0,
        'variables': 0,
        'totalFixes': 0,
        'totalTravaux': 0,
        'totalVariables': 0,
        'totalAnnuel': 0,
      };
    }
  }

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
