import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';

class User {
  final String uid;
  final String? email;
  final String? fullName;
  final String? selectedRole;

  User({
    required this.uid,
    this.email,
    this.fullName,
    this.selectedRole,
  });

  factory User.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return User(
      uid: doc.id,
      email: data['email'],
      fullName: data['fullName'] ?? data['fullname'],
      selectedRole: data['selectedRole'],
    );
  }
}

class UserService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<List<User>> getAllUsers() async {
    try {
      final snapshot = await _firestore.collection('users').get();
      return snapshot.docs.map((doc) => User.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('Erreur chargement users: $e');
      return [];
    }
  }

  Future<User?> getUserById(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists) {
        return User.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      debugPrint('Erreur chargement user: $e');
      return null;
    }
  }
  // Ajoutez cette méthode dans unified_payment_service.dart

  /// Met à jour le statut d'un paiement
  Future<Map<String, dynamic>> updatePaymentStatus(String paymentId, String status) async {
    try {
      await _firestore.collection('paiements').doc(paymentId).update({
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return {
        'success': true,
        'message': 'Statut mis à jour avec succès',
      };
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
        'message': 'Erreur lors de la mise à jour: ${e.toString()}',
      };
    }
  }
}