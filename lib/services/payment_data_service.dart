// lib/services/payment_data_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';

import 'package:flutter/cupertino.dart';

class PaymentDataService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ==================== RÉCUPÉRATION DES PAIEMENTS ====================

  /// Récupère tous les paiements avec normalisation des données
  Future<List<Map<String, dynamic>>> getAllPayments() async {
    try {
      final snapshot = await _firestore.collection('paiements').get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,  // ID Firestore
          'docId': doc.id,
          ...data,
          // Normalisation des champs
          'montant': (data['amount'] ?? data['montant'] ?? 0).toDouble(),
          'amount': (data['amount'] ?? data['montant'] ?? 0).toDouble(),
          'mois': data['mois'] is int ? data['mois'] : int.tryParse(data['mois']?.toString() ?? '') ?? DateTime.now().month,
          'annee': data['annee'] is int ? data['annee'] : int.tryParse(data['annee']?.toString() ?? '') ?? DateTime.now().year,
        };
      }).toList();
    } catch (e) {
      debugPrint('Erreur getAllPayments: $e');
      return [];
    }
  }

  /// Récupère toutes les allocations
  Future<List<Map<String, dynamic>>> getAllAllocations() async {
    try {
      final snapshot = await _firestore.collection('paiement_allocations').get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          ...data,
          'montant_alloue': (data['montant_alloue'] ?? 0).toDouble(),
        };
      }).toList();
    } catch (e) {
      debugPrint('Erreur getAllAllocations: $e');
      return [];
    }
  }

  /// Récupère toutes les dettes
  Future<List<Map<String, dynamic>>> getAllDettes() async {
    try {
      final snapshot = await _firestore.collection('dettes').get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          ...data,
          'montant_restant': (data['montant_restant'] ?? 0).toDouble(),
          'montant_paye': (data['montant_paye'] ?? 0).toDouble(),
          'montant_original': (data['montant_original'] ?? 0).toDouble(),
          'mois': data['mois'] is int ? data['mois'] : int.tryParse(data['mois']?.toString() ?? '') ?? 1,
          'annee': data['annee'] is int ? data['annee'] : int.tryParse(data['annee']?.toString() ?? '') ?? DateTime.now().year,
        };
      }).toList();
    } catch (e) {
      debugPrint('Erreur getAllDettes: $e');
      return [];
    }
  }

  /// Récupère tous les appartements
  Future<List<Map<String, dynamic>>> getAllAppartements() async {
    try {
      final snapshot = await _firestore.collection('appartements').get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          ...data,
          'numero': data['numero'] ?? data['apartmentNumber'] ?? 'N/A',
        };
      }).toList();
    } catch (e) {
      debugPrint('Erreur getAllAppartements: $e');
      return [];
    }
  }

  // ==================== STREAMS EN TEMPS RÉEL ====================

  Stream<List<Map<String, dynamic>>> streamPayments() {
    return _firestore
        .collection('paiements')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'docId': doc.id,
          ...data,
          'montant': (data['amount'] ?? data['montant'] ?? 0).toDouble(),
        };
      }).toList();
    });
  }

  Stream<List<Map<String, dynamic>>> streamAllocations() {
    return _firestore
        .collection('paiement_allocations')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          ...data,
        };
      }).toList();
    });
  }

  Stream<List<Map<String, dynamic>>> streamDettes() {
    return _firestore
        .collection('dettes')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          ...data,
        };
      }).toList();
    });
  }
}