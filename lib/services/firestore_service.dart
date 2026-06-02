import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/user_model.dart';
import '../models/settings_model.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Collection references
  CollectionReference get _usersRef => _firestore.collection('users');
  CollectionReference get _residencesRef => _firestore.collection('residences');
  CollectionReference get _buildingsRef => _firestore.collection('batiments');
  CollectionReference get _apartmentsRef => _firestore.collection('appartements');
  CollectionReference get _paymentsRef => _firestore.collection('paiements');
  CollectionReference get _chargesRef => _firestore.collection('charges');
  CollectionReference get _worksRef => _firestore.collection('travaux');
  CollectionReference get _documentsRef => _firestore.collection('documents');
  CollectionReference get _paymentAllocationsRef => _firestore.collection('paiement_allocations');
  CollectionReference get _chargeRepartitionsRef => _firestore.collection('charge_repartitions');
  CollectionReference get _dettesRef => _firestore.collection('dettes');

  // Cloudinary configuration
  final String _cloudName = 'dwbcn1kui';
  final String _uploadPreset = 'syndipro_profiles';

  String get _uploadUrl => 'https://api.cloudinary.com/v1_1/$_cloudName/image/upload';

  // Timeout pour les requêtes
  final Duration _timeout = const Duration(seconds: 30);

  // Indicateur d'initialisation
  bool _isInitialized = false;

  // ========== INITIALISATION ==========

  /// Initialise le service Firestore avec les bonnes configurations
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Configuration pour la synchronisation
      if (!kIsWeb) {
        // Mobile: Activer la persistance pour le offline
         _firestore.settings = const Settings(
          persistenceEnabled: true,
          cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
        );
      }

      _isInitialized = true;
      print('✅ FirestoreService initialisé avec succès');
    } catch (e) {
      print('❌ Erreur lors de l\'initialisation: $e');
    }
  }
  Future<void> addPaymentAllocation({
    required String paiementId,
    required String detteId,
    required double montantAlloue,
    required int ordrePriorite,
  }) async {
    final allocationData = {
      'id': _firestore.collection('paiement_allocations').doc().id,
      'paiementId': paiementId,
      'detteId': detteId,
      'montant_alloue': montantAlloue,
      'ordre_priorite': ordrePriorite,
      'date_allocation': DateTime.now().toIso8601String(),
      'createdAt': FieldValue.serverTimestamp(),
    };

    await _firestore.collection('paiement_allocations').add(allocationData);
  }
  // ========== GESTIONNAIRE D'ERREURS ==========
  Future<T> _handleRequest<T>(Future<T> Function() request, {T? defaultValue}) async {
    try {
      return await request().timeout(_timeout);
    } on TimeoutException catch (e) {
      print('⏱️ Timeout: $e');
      if (defaultValue != null) return defaultValue;
      rethrow;
    } catch (e) {
      print('❌ Erreur Firestore: $e');
      if (defaultValue != null) return defaultValue;
      rethrow;
    }
  }

  // ========== STREAMS EN TEMPS RÉEL ==========

  /// Stream des paiements en temps réel
  Stream<List<Map<String, dynamic>>> streamPayments() {
    return _paymentsRef
        .orderBy('datePaiement', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return {
          'id': doc.id,
          ...data,
        };
      }).toList();
    });
  }

  /// Stream des appartements en temps réel
  Stream<List<Map<String, dynamic>>> streamApartments() {
    return _apartmentsRef
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return {
          'id': doc.id,
          ...data,
        };
      }).toList();
    });
  }

  /// Stream des résidences en temps réel
  Stream<List<Map<String, dynamic>>> streamResidences() {
    return _residencesRef
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return {
          'id': doc.id,
          ...data,
        };
      }).toList();
    });
  }

  /// Stream des charges en temps réel
  Stream<List<Map<String, dynamic>>> streamCharges() {
    return _chargesRef
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return {
          'id': doc.id,
          ...data,
        };
      }).toList();
    });
  }

  /// Stream des répartitions de charges en temps réel
  Stream<List<Map<String, dynamic>>> streamChargeRepartitions() {
    return _chargeRepartitionsRef
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return {
          'id': doc.id,
          ...data,
        };
      }).toList();
    });
  }

  /// Stream des dettes en temps réel
  Stream<List<Map<String, dynamic>>> streamDettes() {
    return _dettesRef
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return {
          'id': doc.id,
          ...data,
        };
      }).toList();
    });
  }

  /// Stream des allocations de paiement en temps réel
  Stream<List<Map<String, dynamic>>> streamPaymentAllocations() {
    return _paymentAllocationsRef
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return {
          'id': doc.id,
          ...data,
        };
      }).toList();
    });
  }

  /// Stream de l'utilisateur courant
  Stream<Map<String, dynamic>?> streamCurrentUser(String uid) {
    return _usersRef
        .doc(uid)
        .snapshots()
        .map((doc) {
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        return {
          'uid': doc.id,
          ...data,
        };
      }
      return null;
    });
  }

  // ========== FORCER LA SYNCHRONISATION ==========

  /// Force la synchronisation avec le serveur
  Future<void> forceSync() async {
    try {
      await _firestore.disableNetwork();
      await Future.delayed(const Duration(milliseconds: 500));
      await _firestore.enableNetwork();
      print('✅ Synchronisation forcée');
    } catch (e) {
      print('❌ Erreur lors de la synchronisation: $e');
    }
  }

  /// Vide le cache persistant (mobile uniquement)
  Future<void> clearCache() async {
    if (!kIsWeb) {
      try {
        await _firestore.clearPersistence();
        print('✅ Cache vidé');
      } catch (e) {
        print('❌ Erreur lors du vidage du cache: $e');
      }
    }
  }

  // ========== CLOUDINARY METHODS ==========
  Future<String?> uploadImageFile(File imageFile) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse(_uploadUrl));

      request.fields['upload_preset'] = _uploadPreset;
      request.fields['folder'] = 'syndipro/profiles';

      final file = await http.MultipartFile.fromPath('file', imageFile.path);
      request.files.add(file);

      final response = await request.send().timeout(_timeout);
      final responseData = await http.Response.fromStream(response);

      if (response.statusCode == 200) {
        final data = jsonDecode(responseData.body);
        return data['secure_url'];
      }
      return null;
    } catch (e) {
      print('❌ Exception upload: $e');
      return null;
    }
  }

  Future<String?> uploadImageBytes(Uint8List bytes) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse(_uploadUrl));

      request.fields['upload_preset'] = _uploadPreset;
      request.fields['folder'] = 'syndipro/profiles';

      final multipartFile = http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: 'profile.jpg',
      );

      request.files.add(multipartFile);

      final response = await request.send().timeout(_timeout);
      final responseData = await http.Response.fromStream(response);

      if (response.statusCode == 200) {
        final data = jsonDecode(responseData.body);
        return data['secure_url'];
      }
      return null;
    } catch (e) {
      print('❌ Exception upload bytes: $e');
      return null;
    }
  }

  // ========== USERS ==========
  Future<UserModel?> getUser(String userId) async {
    return _handleRequest(() async {
      final doc = await _usersRef.doc(userId).get();
      if (doc.exists) {
        return UserModel.fromFirestore(doc);
      }
      return null;
    }, defaultValue: null);
  }

  Future<List<UserModel>> getAllUsers() async {
    return _handleRequest(() async {
      final query = await _usersRef.get();
      return query.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
    }, defaultValue: []);
  }

  // ========== CURRENT USER ==========

  /// Récupère l'utilisateur actuellement connecté
  Future<Map<String, dynamic>?> getCurrentUser() async {
    return _handleRequest(() async {
      final auth = FirebaseAuth.instance;
      final currentUser = auth.currentUser;

      if (currentUser == null) {
        print('❌ Aucun utilisateur connecté');
        return null;
      }

      final userId = currentUser.uid;
      print('🟢 Récupération de l\'utilisateur connecté: $userId');

      final doc = await _usersRef.doc(userId).get();

      if (!doc.exists) {
        print('❌ Document utilisateur non trouvé pour: $userId');
        return null;
      }

      final data = doc.data() as Map<String, dynamic>;
      data['id'] = doc.id;
      data['uid'] = userId;

      final normalizedData = _normalizeUserData(data);

      print('✅ Utilisateur récupéré: ${normalizedData['fullName'] ?? normalizedData['fullname'] ?? 'Nom inconnu'}');

      return normalizedData;
    }, defaultValue: null);
  }

  /// Normalise les données utilisateur
  Map<String, dynamic> _normalizeUserData(Map<String, dynamic> data) {
    final normalized = Map<String, dynamic>.from(data);

    // Normaliser le nom complet
    if (normalized['fullName'] == null || normalized['fullName'].toString().isEmpty) {
      if (normalized['fullname'] != null && normalized['fullname'].toString().isNotEmpty) {
        normalized['fullName'] = normalized['fullname'];
      } else if (normalized['name'] != null && normalized['name'].toString().isNotEmpty) {
        normalized['fullName'] = normalized['name'];
      } else if (normalized['displayName'] != null && normalized['displayName'].toString().isNotEmpty) {
        normalized['fullName'] = normalized['displayName'];
      }
    }

    // Normaliser le numéro d'appartement
    if (normalized['apartmentNumber'] == null || normalized['apartmentNumber'].toString().isEmpty) {
      if (normalized['lot'] != null && normalized['lot'].toString().isNotEmpty) {
        normalized['apartmentNumber'] = normalized['lot'];
      } else if (normalized['apartment'] != null && normalized['apartment'].toString().isNotEmpty) {
        normalized['apartmentNumber'] = normalized['apartment'];
      } else if (normalized['appartement'] != null && normalized['appartement'].toString().isNotEmpty) {
        normalized['apartmentNumber'] = normalized['appartement'];
      }
    }

    // Normaliser le bâtiment
    if (normalized['building'] == null || normalized['building'].toString().isEmpty) {
      if (normalized['batiment'] != null && normalized['batiment'].toString().isNotEmpty) {
        normalized['building'] = normalized['batiment'];
      } else if (normalized['bloc'] != null && normalized['bloc'].toString().isNotEmpty) {
        normalized['building'] = normalized['bloc'];
      }
    }

    // Normaliser l'étage
    if (normalized['floor'] == null) {
      if (normalized['etage'] != null) {
        normalized['floor'] = normalized['etage'];
      }
    }

    return normalized;
  }

  Future<void> createUser(UserModel user) async {
    return _handleRequest(() async {
      await _usersRef.doc(user.uid).set(user.toMap());

      await _usersRef.doc(user.uid).collection('settings').doc('preferences').set(
          SettingsModel(userId: user.uid).toMap()
      );

      await normalizeUserFields(user.uid);
    });
  }

  Future<void> updateUser(String userId, Map<String, dynamic> data) async {
    return _handleRequest(() async {
      print('🟡 FirestoreService.updateUser - userId: $userId');
      print('🟡 FirestoreService.updateUser - data: $data');

      final cleanData = <String, dynamic>{};
      data.forEach((key, value) {
        if (value != null) {
          cleanData[key] = value;
        }
      });

      cleanData['updatedAt'] = FieldValue.serverTimestamp();

      print('🟢 FirestoreService.updateUser - cleanData: $cleanData');

      await _usersRef.doc(userId).update(cleanData);

      final logDetails = Map<String, dynamic>.from(data);
      logDetails.removeWhere((key, value) =>
      key == 'password' || key == 'token' || key.contains('secret'));

      await logActivity(userId, 'profile_updated', details: logDetails);
      await normalizeUserFields(userId);

      print('✅ FirestoreService.updateUser - Succès');
    });
  }

  Future<void> updateUserRole({
    required String userId,
    required String selectedRole,
  }) async {
    return _handleRequest(() async {
      await _usersRef.doc(userId).update({
        'selectedRole': selectedRole,
        'lastRoleSwitch': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await logActivity(userId, 'role_changed', details: {'newRole': selectedRole});
    });
  }

  Future<bool> userExists(String userId) async {
    return _handleRequest(() async {
      final doc = await _usersRef.doc(userId).get();
      return doc.exists;
    }, defaultValue: false);
  }

  Future<Map<String, dynamic>?> getUserFields(String userId, List<String> fields) async {
    return _handleRequest(() async {
      final doc = await _usersRef.doc(userId).get();
      if (!doc.exists) return null;

      final data = doc.data() as Map<String, dynamic>;
      final result = <String, dynamic>{};

      for (var field in fields) {
        if (data.containsKey(field)) {
          result[field] = data[field];
        }
      }

      return result;
    }, defaultValue: null);
  }

  // ========== ACTIVITY LOG ==========
  Future<void> logActivity(String userId, String action, {Map<String, dynamic>? details}) async {
    return _handleRequest(() async {
      await _usersRef
          .doc(userId)
          .collection('activities')
          .add({
        'action': action,
        'details': details ?? {},
        'timestamp': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<List<Map<String, dynamic>>> getUserActivities(String userId, {int limit = 20}) async {
    return _handleRequest(() async {
      final query = await _usersRef
          .doc(userId)
          .collection('activities')
          .orderBy('timestamp', descending: true)
          .limit(limit)
          .get();

      return query.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
    }, defaultValue: []);
  }

  // ========== SETTINGS ==========
  Future<SettingsModel?> getUserSettings(String userId) async {
    return _handleRequest(() async {
      final doc = await _usersRef.doc(userId).collection('settings').doc('preferences').get();
      if (doc.exists) {
        return SettingsModel.fromFirestore(userId, doc.data() as Map<String, dynamic>);
      }
      final defaultSettings = SettingsModel(userId: userId);
      await _usersRef.doc(userId).collection('settings').doc('preferences').set(defaultSettings.toMap());
      return defaultSettings;
    }, defaultValue: SettingsModel(userId: userId));
  }

  Future<void> updateUserSettings(String userId, Map<String, dynamic> data) async {
    return _handleRequest(() async {
      await _usersRef.doc(userId).collection('settings').doc('preferences').update(data);
    });
  }

  // ========== NOTIFICATIONS ==========
  Future<List<Map<String, dynamic>>> getUserNotifications(String userId, {bool unreadOnly = false}) async {
    return _handleRequest(() async {
      Query query = _usersRef
          .doc(userId)
          .collection('notifications')
          .orderBy('timestamp', descending: true);

      if (unreadOnly) {
        query = query.where('read', isEqualTo: false);
      }

      final snapshot = await query.limit(50).get();

      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
    }, defaultValue: []);
  }

  Future<int> getUnreadNotificationsCount(String userId) async {
    return _handleRequest(() async {
      final snapshot = await _usersRef
          .doc(userId)
          .collection('notifications')
          .where('read', isEqualTo: false)
          .get();
      return snapshot.docs.length;
    }, defaultValue: 0);
  }

  Future<void> markNotificationAsRead(String userId, String notificationId) async {
    return _handleRequest(() async {
      await _usersRef
          .doc(userId)
          .collection('notifications')
          .doc(notificationId)
          .update({'read': true});
    });
  }

  Future<void> markAllNotificationsAsRead(String userId) async {
    return _handleRequest(() async {
      final snapshot = await _usersRef
          .doc(userId)
          .collection('notifications')
          .where('read', isEqualTo: false)
          .get();

      final batch = _firestore.batch();
      for (var doc in snapshot.docs) {
        batch.update(doc.reference, {'read': true});
      }
      await batch.commit();

      await logActivity(userId, 'notifications_marked_all_read');
    });
  }

  Future<void> addNotification(String userId, String title, String body, {String? type}) async {
    return _handleRequest(() async {
      await _usersRef
          .doc(userId)
          .collection('notifications')
          .add({
        'title': title,
        'body': body,
        'type': type,
        'read': false,
        'timestamp': FieldValue.serverTimestamp(),
      });
    });
  }

  // ========== RESIDENCES ==========
  Future<List<Map<String, dynamic>>> getAllResidences() async {
    return _handleRequest(() async {
      final query = await _residencesRef.get();
      return query.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
    }, defaultValue: []);
  }

  Future<Map<String, dynamic>?> getResidence(String residenceId) async {
    return _handleRequest(() async {
      final doc = await _residencesRef.doc(residenceId).get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }
      return null;
    }, defaultValue: null);
  }

  Future<void> addResidence(Map<String, dynamic> data) async {
    return _handleRequest(() async {
      await _residencesRef.add({
        ...data,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> updateResidence(String residenceId, Map<String, dynamic> data) async {
    return _handleRequest(() async {
      await _residencesRef.doc(residenceId).update({
        ...data,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> deleteResidence(String residenceId) async {
    return _handleRequest(() async {
      await _residencesRef.doc(residenceId).delete();
    });
  }

  // ========== BUILDINGS ==========
  Future<List<Map<String, dynamic>>> getAllBuildings() async {
    return _handleRequest(() async {
      final query = await _buildingsRef.get();
      return query.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
    }, defaultValue: []);
  }

  Future<List<Map<String, dynamic>>> getBuildingsByResidence(String residenceId) async {
    return _handleRequest(() async {
      final query = await _buildingsRef
          .where('residenceDocId', isEqualTo: residenceId)
          .get();
      return query.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
    }, defaultValue: []);
  }

  Future<void> addBuilding(Map<String, dynamic> data) async {
    return _handleRequest(() async {
      await _buildingsRef.add({
        ...data,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> updateBuilding(String buildingId, Map<String, dynamic> data) async {
    return _handleRequest(() async {
      await _buildingsRef.doc(buildingId).update({
        ...data,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> deleteBuilding(String buildingId) async {
    return _handleRequest(() async {
      await _buildingsRef.doc(buildingId).delete();
    });
  }

  // ========== APARTMENTS ==========
  Future<Map<String, dynamic>?> getApartmentByUserId(String userId) async {
    return _handleRequest(() async {
      QuerySnapshot query = await _apartmentsRef
          .where('proprietaireId', isEqualTo: userId)
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        final data = query.docs.first.data() as Map<String, dynamic>;
        data['id'] = query.docs.first.id;
        return data;
      }

      query = await _apartmentsRef
          .where('locataireId', isEqualTo: userId)
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        final data = query.docs.first.data() as Map<String, dynamic>;
        data['id'] = query.docs.first.id;
        return data;
      }

      return null;
    }, defaultValue: null);
  }

  Future<List<Map<String, dynamic>>> getAllApartments() async {
    return _handleRequest(() async {
      final query = await _apartmentsRef.get();
      return query.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
    }, defaultValue: []);
  }

  Future<List<Map<String, dynamic>>> getApartmentsByBuilding(String buildingId) async {
    return _handleRequest(() async {
      final query = await _apartmentsRef
          .where('batimentDocId', isEqualTo: buildingId)
          .get();
      return query.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
    }, defaultValue: []);
  }

  // ========== PAYMENTS ==========
  Future<List<Map<String, dynamic>>> getAllPayments() async {
    return _handleRequest(() async {
      final query = await _paymentsRef.orderBy('date', descending: true).get();
      return query.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
    }, defaultValue: []);
  }

  Future<Map<String, dynamic>> getPaymentStats() async {
    return _handleRequest(() async {
      final payments = await _paymentsRef.get();
      int total = 0;
      int paid = 0;
      int pending = 0;
      double totalAmount = 0;

      for (var doc in payments.docs) {
        final data = doc.data() as Map<String, dynamic>;
        total++;
        totalAmount += (data['montant'] ?? 0).toDouble();
        if (data['statut'] == 'payé') {
          paid++;
        } else {
          pending++;
        }
      }

      return {
        'total': total,
        'paid': paid,
        'pending': pending,
        'totalAmount': totalAmount,
      };
    }, defaultValue: {'total': 0, 'paid': 0, 'pending': 0, 'totalAmount': 0});
  }

  // ========== CHARGES ==========
  Future<List<Map<String, dynamic>>> getAllCharges() async {
    return _handleRequest(() async {
      final query = await _chargesRef.orderBy('date', descending: true).get();
      return query.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
    }, defaultValue: []);
  }

  // ========== WORKS ==========
  Future<List<Map<String, dynamic>>> getAllWorks() async {
    return _handleRequest(() async {
      final query = await _worksRef.orderBy('dateDebut', descending: true).get();
      return query.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
    }, defaultValue: []);
  }

  Future<Map<String, dynamic>> getWorkStats() async {
    return _handleRequest(() async {
      final works = await _worksRef.get();
      int total = 0;
      int inProgress = 0;
      int completed = 0;

      for (var doc in works.docs) {
        final data = doc.data() as Map<String, dynamic>;
        total++;
        if (data['statut'] == 'en cours') {
          inProgress++;
        } else if (data['statut'] == 'terminé') {
          completed++;
        }
      }

      return {
        'total': total,
        'inProgress': inProgress,
        'completed': completed,
      };
    }, defaultValue: {'total': 0, 'inProgress': 0, 'completed': 0});
  }

  // ========== DOCUMENTS ==========
  Future<List<Map<String, dynamic>>> getAllDocuments() async {
    return _handleRequest(() async {
      final query = await _documentsRef.orderBy('date', descending: true).get();
      return query.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
    }, defaultValue: []);
  }

  // ========== PAIEMENT_ALLOCATIONS ==========
  Future<List<Map<String, dynamic>>> getAllPaymentAllocations() async {
    return _handleRequest(() async {
      final query = await _paymentAllocationsRef.get();
      return query.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
    }, defaultValue: []);
  }

  // ========== CHARGE_REPARTITIONS ==========
  Future<List<Map<String, dynamic>>> getAllChargeRepartitions() async {
    return _handleRequest(() async {
      final query = await _chargeRepartitionsRef.get();
      return query.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
    }, defaultValue: []);
  }

  // ========== DETTES ==========
  Future<List<Map<String, dynamic>>> getAllDettes() async {
    return _handleRequest(() async {
      final query = await _dettesRef.get();
      return query.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
    }, defaultValue: []);
  }

  // ========== MIGRATION ET NORMALISATION ==========

  Future<void> normalizeUserFields(String userId) async {
    return _handleRequest(() async {
      final doc = await _usersRef.doc(userId).get();
      if (!doc.exists) return;

      final data = doc.data() as Map<String, dynamic>;
      final updates = <String, dynamic>{};

      print('🟡 Normalisation des champs pour $userId');

      final nameValue = data['fullName'] ?? data['fullname'] ?? data['name'] ?? data['displayName'];
      if (nameValue != null && nameValue.toString().isNotEmpty) {
        updates['fullName'] = nameValue.toString();
        print('  - Nom normalisé: ${nameValue.toString()}');
      }

      final aptValue = data['apartmentNumber'] ??
          data['lot'] ??
          data['apartment'] ??
          data['appartement'] ??
          data['apt'];
      if (aptValue != null && aptValue.toString().isNotEmpty) {
        updates['apartmentNumber'] = aptValue.toString();
        updates['lot'] = aptValue.toString();
        print('  - Appartement normalisé: ${aptValue.toString()}');
      }

      final buildingValue = data['building'] ??
          data['batiment'] ??
          data['bâtiment'] ??
          data['bloc'];
      if (buildingValue != null && buildingValue.toString().isNotEmpty) {
        updates['building'] = buildingValue.toString();
        updates['batiment'] = buildingValue.toString();
        print('  - Bâtiment normalisé: ${buildingValue.toString()}');
      }

      final floorValue = data['floor'] ?? data['etage'] ?? data['floorNumber'];
      if (floorValue != null) {
        if (floorValue is int) {
          updates['floor'] = floorValue;
        } else {
          updates['floor'] = int.tryParse(floorValue.toString()) ?? 0;
        }
        updates['etage'] = updates['floor'];
        print('  - Étage normalisé: ${updates['floor']}');
      }

      if (data['roles'] != null || data['availableRoles'] != null || data['userRoles'] != null) {
        final roles = data['roles'] ?? data['availableRoles'] ?? data['userRoles'] ?? [];
        if (roles is List) {
          updates['roles'] = roles;
          updates['availableRoles'] = roles;
          print('  - Rôles normalisés: $roles');
        }
      }

      final photoValue = data['photoUrl'] ?? data['photoURL'] ?? data['photo_url'];
      if (photoValue != null && photoValue.toString().isNotEmpty) {
        updates['photoUrl'] = photoValue.toString();
        print('  - Photo normalisée');
      }

      final statusValue = data['status'] ?? data['accountStatus'] ?? 'active';
      updates['status'] = statusValue.toString();

      if (updates.isNotEmpty) {
        updates['lastNormalizedAt'] = FieldValue.serverTimestamp();
        updates['normalizationVersion'] = '1.0.0';

        await _usersRef.doc(userId).update(updates);
        print('✅ Normalisation terminée pour $userId');
        print('   Champs mis à jour: ${updates.keys}');

        await logActivity(userId, 'fields_normalized', details: {
          'updatedFields': updates.keys.toList(),
          'version': '1.0.0'
        });
      } else {
        print('ℹ️ Aucune normalisation nécessaire pour $userId');
      }
    });
  }

  Future<void> normalizeAllUsers() async {
    return _handleRequest(() async {
      print('🟡 Début de la normalisation de tous les utilisateurs...');

      final users = await _usersRef.get();
      int successCount = 0;
      int errorCount = 0;

      for (var doc in users.docs) {
        try {
          print('\n--- Traitement de ${doc.id} ---');
          await normalizeUserFields(doc.id);
          successCount++;
        } catch (e) {
          print('❌ Erreur pour ${doc.id}: $e');
          errorCount++;
        }

        await Future.delayed(const Duration(milliseconds: 100));
      }

      print('\n' + '=' * 50);
      print('📊 RÉSUMÉ DE LA NORMALISATION');
      print('=' * 50);
      print('✅ Succès: $successCount');
      print('❌ Erreurs: $errorCount');
      print('📝 Total: ${users.docs.length}');
      print('=' * 50);
    });
  }

  Future<List<Map<String, dynamic>>> getAllAppartements() async {
    final snap = await FirebaseFirestore.instance.collection('appartements').get();

    return snap.docs.map((doc) {
      return {
        ...doc.data(),
        'id': doc.id,
      };
    }).toList();
  }

  Future<Map<String, dynamic>> getUserFieldStats(String userId) async {
    return _handleRequest(() async {
      final doc = await _usersRef.doc(userId).get();
      if (!doc.exists) return {'error': 'User not found'};

      final data = doc.data() as Map<String, dynamic>;

      final nameFields = ['fullName', 'fullname', 'name', 'displayName'];
      final aptFields = ['apartmentNumber', 'lot', 'apartment', 'appartement', 'apt'];
      final buildingFields = ['building', 'batiment', 'bâtiment', 'bloc'];
      final floorFields = ['floor', 'etage', 'floorNumber'];
      final roleFields = ['roles', 'availableRoles', 'userRoles'];
      final photoFields = ['photoUrl', 'photoURL', 'photo_url'];

      int nameCount = 0;
      for (var field in nameFields) {
        if (data.containsKey(field) && data[field] != null) nameCount++;
      }

      int aptCount = 0;
      for (var field in aptFields) {
        if (data.containsKey(field) && data[field] != null) aptCount++;
      }

      int buildingCount = 0;
      for (var field in buildingFields) {
        if (data.containsKey(field) && data[field] != null) buildingCount++;
      }

      int floorCount = 0;
      for (var field in floorFields) {
        if (data.containsKey(field) && data[field] != null) floorCount++;
      }

      int roleCount = 0;
      for (var field in roleFields) {
        if (data.containsKey(field) && data[field] != null) roleCount++;
      }

      int photoCount = 0;
      for (var field in photoFields) {
        if (data.containsKey(field) && data[field] != null) photoCount++;
      }

      return {
        'uid': userId,
        'total_fields': data.length,
        'normalized_version': data['normalizationVersion'] ?? 'none',
        'last_normalized': data['lastNormalizedAt']?.toString() ?? 'never',
        'field_stats': {
          'name': {
            'count': nameCount,
            'fields': _getExistingFields(data, nameFields),
            'current_value': _getFirstValue(data, nameFields),
          },
          'apartment': {
            'count': aptCount,
            'fields': _getExistingFields(data, aptFields),
            'current_value': _getFirstValue(data, aptFields),
          },
          'building': {
            'count': buildingCount,
            'fields': _getExistingFields(data, buildingFields),
            'current_value': _getFirstValue(data, buildingFields),
          },
          'floor': {
            'count': floorCount,
            'fields': _getExistingFields(data, floorFields),
            'current_value': _getFirstValue(data, floorFields),
          },
          'roles': {
            'count': roleCount,
            'fields': _getExistingFields(data, roleFields),
            'current_value': _getFirstValue(data, roleFields),
          },
          'photo': {
            'count': photoCount,
            'fields': _getExistingFields(data, photoFields),
            'current_value': _getFirstValue(data, photoFields) != null ? 'exists' : null,
          },
        },
        'duplicates': _findDuplicates(data),
      };
    }, defaultValue: {});
  }

  Future<Map<String, dynamic>> getAllUsersStats() async {
    return _handleRequest(() async {
      final users = await _usersRef.get();

      int totalUsers = users.docs.length;
      int normalizedUsers = 0;
      int usersWithNameDuplicates = 0;

      for (var doc in users.docs) {
        final data = doc.data() as Map<String, dynamic>;

        if (data.containsKey('normalizationVersion')) {
          normalizedUsers++;
        }

        if (data.containsKey('fullName') &&
            (data.containsKey('fullname') || data.containsKey('name'))) {
          usersWithNameDuplicates++;
        }
      }

      return {
        'total_users': totalUsers,
        'normalized_users': normalizedUsers,
        'users_with_name_duplicates': usersWithNameDuplicates,
        'normalization_rate': totalUsers > 0
            ? (normalizedUsers / totalUsers * 100).toStringAsFixed(1) + '%'
            : '0%',
      };
    }, defaultValue: {});
  }

  // ========== UTILITAIRES PRIVÉS ==========

  List<String> _getExistingFields(Map<String, dynamic> data, List<String> fields) {
    final existing = <String>[];
    for (var field in fields) {
      if (data.containsKey(field) && data[field] != null) {
        existing.add(field);
      }
    }
    return existing;
  }

  dynamic _getFirstValue(Map<String, dynamic> data, List<String> fields) {
    for (var field in fields) {
      if (data.containsKey(field) && data[field] != null) {
        return data[field];
      }
    }
    return null;
  }

  Map<String, dynamic> _findDuplicates(Map<String, dynamic> data) {
    final duplicates = <String, dynamic>{};

    final nameValues = <String, dynamic>{};
    if (data.containsKey('fullName')) nameValues['fullName'] = data['fullName'];
    if (data.containsKey('fullname')) nameValues['fullname'] = data['fullname'];
    if (data.containsKey('name')) nameValues['name'] = data['name'];

    if (nameValues.length > 1) {
      duplicates['name'] = nameValues;
    }

    final aptValues = <String, dynamic>{};
    if (data.containsKey('apartmentNumber')) aptValues['apartmentNumber'] = data['apartmentNumber'];
    if (data.containsKey('lot')) aptValues['lot'] = data['lot'];
    if (data.containsKey('apartment')) aptValues['apartment'] = data['apartment'];

    if (aptValues.length > 1) {
      duplicates['apartment'] = aptValues;
    }

    return duplicates;
  }
}