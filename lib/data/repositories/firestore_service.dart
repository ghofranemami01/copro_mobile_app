import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../models/user_model.dart';
import '../models/settings_model.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Collection references
  CollectionReference get _usersRef => _firestore.collection('users');
  CollectionReference get _residencesRef => _firestore.collection('residences');
  CollectionReference get _buildingsRef => _firestore.collection('batiments');
  CollectionReference get _apartmentsRef =>
      _firestore.collection('appartements');
  CollectionReference get _paymentsRef => _firestore.collection('paiements');
  CollectionReference get _chargesRef => _firestore.collection('charges');
  CollectionReference get _worksRef => _firestore.collection('travaux');
  CollectionReference get _documentsRef => _firestore.collection('documents');

  // Cloudinary configuration
  final String _cloudName = 'ddp41xqud';
  final String _uploadPreset = 'syndicpro';

  String get _uploadUrl =>
      'https://api.cloudinary.com/v1_1/$_cloudName/image/upload';

  // Timeout pour les requêtes
  final Duration _timeout = const Duration(seconds: 30);

  // ========== GESTIONNAIRE D'ERREURS ==========
  Future<T> _handleRequest<T>(Future<T> Function() request,
      {T? defaultValue}) async {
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

  Future<void> createUser(UserModel user) async {
    return _handleRequest(() async {
      await _usersRef.doc(user.uid).set(user.toMap());

      // Créer les sous-collections
      await _usersRef
          .doc(user.uid)
          .collection('settings')
          .doc('preferences')
          .set(SettingsModel(userId: user.uid).toMap());

      // Normaliser les champs après création
      await normalizeUserFields(user.uid);
    });
  }

  Future<void> updateUser(String userId, Map<String, dynamic> data) async {
    return _handleRequest(() async {
      print('🟡 FirestoreService.updateUser - userId: $userId');
      print('🟡 FirestoreService.updateUser - data: $data');

      // Nettoyer les données (enlever les valeurs null si nécessaire)
      final cleanData = <String, dynamic>{};
      data.forEach((key, value) {
        if (value != null) {
          cleanData[key] = value;
        }
      });

      // Ajouter le timestamp
      cleanData['updatedAt'] = FieldValue.serverTimestamp();

      print('🟢 FirestoreService.updateUser - cleanData: $cleanData');

      await _usersRef.doc(userId).update(cleanData);

      // Logger l'activité (mais sans les données sensibles)
      final logDetails = Map<String, dynamic>.from(data);
      logDetails.removeWhere((key, value) =>
          key == 'password' || key == 'token' || key.contains('secret'));

      await logActivity(userId, 'profile_updated', details: logDetails);

      // Normaliser après mise à jour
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
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await logActivity(userId, 'role_changed',
          details: {'newRole': selectedRole});
    });
  }

  Future<bool> userExists(String userId) async {
    return _handleRequest(() async {
      final doc = await _usersRef.doc(userId).get();
      return doc.exists;
    }, defaultValue: false);
  }

  Future<Map<String, dynamic>?> getUserFields(
      String userId, List<String> fields) async {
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
  Future<void> logActivity(String userId, String action,
      {Map<String, dynamic>? details}) async {
    return _handleRequest(() async {
      await _usersRef.doc(userId).collection('activities').add({
        'action': action,
        'details': details ?? {},
        'timestamp': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<List<Map<String, dynamic>>> getUserActivities(String userId,
      {int limit = 20}) async {
    return _handleRequest(() async {
      final query = await _usersRef
          .doc(userId)
          .collection('activities')
          .orderBy('timestamp', descending: true)
          .limit(limit)
          .get();

      return query.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();
    }, defaultValue: []);
  }

  // ========== SETTINGS ==========
  Future<SettingsModel?> getUserSettings(String userId) async {
    return _handleRequest(() async {
      final doc = await _usersRef
          .doc(userId)
          .collection('settings')
          .doc('preferences')
          .get();
      if (doc.exists) {
        return SettingsModel.fromFirestore(
            userId, doc.data() as Map<String, dynamic>);
      }
      final defaultSettings = SettingsModel(userId: userId);
      await _usersRef
          .doc(userId)
          .collection('settings')
          .doc('preferences')
          .set(defaultSettings.toMap());
      return defaultSettings;
    }, defaultValue: SettingsModel(userId: userId));
  }

  Future<void> updateUserSettings(
      String userId, Map<String, dynamic> data) async {
    return _handleRequest(() async {
      await _usersRef
          .doc(userId)
          .collection('settings')
          .doc('preferences')
          .update(data);
    });
  }

  // ========== NOTIFICATIONS ==========
  Future<List<Map<String, dynamic>>> getUserNotifications(String userId,
      {bool unreadOnly = false, int limitCount = 50}) async {
    return _handleRequest(() async {
      final List<Map<String, dynamic>> userNotifications = [];
      try {
        var userNotificationsQuery = _usersRef
            .doc(userId)
            .collection('notifications')
            .orderBy('timestamp', descending: true);

        if (unreadOnly) {
          userNotificationsQuery =
              userNotificationsQuery.where('read', isEqualTo: false);
        }

        final userSnapshot =
            await userNotificationsQuery.limit(limitCount).get();
        userNotifications.addAll(userSnapshot.docs.map((doc) {
          final data = doc.data();
          final read = (data['read'] ?? false) == true;
          return {
            ...data,
            'id': doc.id,
            'read': read,
            'lue': read,
            '_source': 'users_notifications',
          };
        }));
      } catch (e) {
        debugPrint(
            '⚠️ getUserNotifications: fallback users/notifications disabled: $e');
      }

      final recipientIds = await _getNotificationRecipientIds(userId);
      final List<QuerySnapshot<Map<String, dynamic>>> alertesSnapshots = [];

      for (final recipientId in recipientIds) {
        var alertesQuery = _firestore
            .collection('alertes')
            .where('destinataireId', isEqualTo: recipientId)
            .orderBy('createdAt', descending: true);

        if (unreadOnly) {
          alertesQuery = alertesQuery.where('lue', isEqualTo: false);
        }

        final snapshot = await alertesQuery.limit(limitCount).get();
        alertesSnapshots.add(snapshot);
      }

      final alertesById = <String, Map<String, dynamic>>{};
      for (final snap in alertesSnapshots) {
        for (final doc in snap.docs) {
          final data = doc.data();
          final read = (data['read'] ?? data['lue'] ?? false) == true;
          alertesById[doc.id] = {
            ...data,
            'id': doc.id,
            'title': data['title'] ?? data['titre'] ?? 'Notification',
            'body': data['body'] ?? data['message'] ?? '',
            'read': read,
            'lue': read,
            'timestamp': data['timestamp'] ?? data['createdAt'],
            '_source': 'alertes',
          };
        }
      }

      final alertes = alertesById.values.toList();

      final merged = [...userNotifications, ...alertes];
      merged.sort((a, b) {
        final aDate = _asDateTime(a['timestamp']);
        final bDate = _asDateTime(b['timestamp']);
        return bDate.compareTo(aDate);
      });

      return merged;
    }, defaultValue: []);
  }

  Future<int> getUnreadNotificationsCount(String userId) async {
    return _handleRequest(() async {
      int userUnread = 0;
      try {
        final userSnapshot = await _usersRef
            .doc(userId)
            .collection('notifications')
            .where('read', isEqualTo: false)
            .get();
        userUnread = userSnapshot.docs.length;
      } catch (e) {
        debugPrint(
            '⚠️ getUnreadNotificationsCount: users/notifications unread unavailable: $e');
      }

      final recipientIds = await _getNotificationRecipientIds(userId);
      int alertesUnread = 0;
      final seen = <String>{};
      for (final recipientId in recipientIds) {
        final alertesSnapshot = await _firestore
            .collection('alertes')
            .where('destinataireId', isEqualTo: recipientId)
            .where('lue', isEqualTo: false)
            .get();
        for (final doc in alertesSnapshot.docs) {
          if (seen.add(doc.id)) {
            alertesUnread++;
          }
        }
      }

      return userUnread + alertesUnread;
    }, defaultValue: 0);
  }

  Future<void> markNotificationAsRead(
      String userId, String notificationId) async {
    return _handleRequest(() async {
      final userRef =
          _usersRef.doc(userId).collection('notifications').doc(notificationId);
      final userDoc = await userRef.get();

      if (userDoc.exists) {
        await userRef.update({'read': true});
        return;
      }

      final alerteRef = _firestore.collection('alertes').doc(notificationId);
      final alerteDoc = await alerteRef.get();
      if (alerteDoc.exists) {
        await alerteRef.update({'lue': true});
      }
    });
  }

  Future<void> markAllNotificationsAsRead(String userId) async {
    return _handleRequest(() async {
      final userSnapshot = await _usersRef
          .doc(userId)
          .collection('notifications')
          .where('read', isEqualTo: false)
          .get();

      final alertesSnapshot = await _firestore
          .collection('alertes')
          .where('destinataireId', isEqualTo: userId)
          .where('lue', isEqualTo: false)
          .get();

      final batch = _firestore.batch();
      for (var doc in userSnapshot.docs) {
        batch.update(doc.reference, {'read': true});
      }
      for (var doc in alertesSnapshot.docs) {
        batch.update(doc.reference, {'lue': true});
      }
      await batch.commit();

      await logActivity(userId, 'notifications_marked_all_read');
    });
  }

  Future<void> addNotification(
    String userId,
    String title,
    String body, {
    String? type,
    String? priorite,
    String? entityId,
    String? entityType,
    String? lienUrl,
    String? lienLabel,
  }) async {
    return _handleRequest(() async {
      final data = <String, dynamic>{
        'title': title,
        'body': body,
        'type': type,
        if (priorite != null) 'priorite': priorite,
        if (entityId != null) 'entityId': entityId,
        if (entityType != null) 'entityType': entityType,
        if (lienUrl != null) 'lienUrl': lienUrl,
        if (lienLabel != null) 'lienLabel': lienLabel,
        'read': false,
        'timestamp': FieldValue.serverTimestamp(),
      };

      await _usersRef.doc(userId).collection('notifications').add(data);
    });
  }

  Future<void> deleteNotification(String userId, String notificationId) async {
    return _handleRequest(() async {
      final userRef =
          _usersRef.doc(userId).collection('notifications').doc(notificationId);
      final userDoc = await userRef.get();
      if (userDoc.exists) {
        await userRef.delete();
        return;
      }

      final alerteRef = _firestore.collection('alertes').doc(notificationId);
      final alerteDoc = await alerteRef.get();
      if (alerteDoc.exists) {
        await alerteRef.delete();
      }
    });
  }

  DateTime _asDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  Future<List<String>> _getNotificationRecipientIds(String userId) async {
    final ids = <String>{userId};

    try {
      final userDoc = await _usersRef.doc(userId).get();
      if (userDoc.exists) {
        final data = userDoc.data() as Map<String, dynamic>?;
        if (data != null) {
          final candidates = [
            data['firebaseUid'],
            data['id'],
            data['userId'],
          ];
          for (final c in candidates) {
            if (c != null && c.toString().trim().isNotEmpty) {
              ids.add(c.toString());
            }
          }
        }
      }
    } catch (_) {
      // Silent fallback: keep Firebase uid only.
    }

    return ids.toList();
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

  Future<void> updateResidence(
      String residenceId, Map<String, dynamic> data) async {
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

  /// Récupérer tous les bâtiments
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

  Future<List<Map<String, dynamic>>> getBuildingsByResidence(
      String residenceId) async {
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

  Future<void> updateBuilding(
      String buildingId, Map<String, dynamic> data) async {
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
      var query = await _apartmentsRef
          .where('proprietaireId', isEqualTo: userId)
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        return query.docs.first.data() as Map<String, dynamic>;
      }

      query = await _apartmentsRef
          .where('locataireId', isEqualTo: userId)
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        return query.docs.first.data() as Map<String, dynamic>;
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

  Future<List<Map<String, dynamic>>> getApartmentsByBuilding(
      String buildingId) async {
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
      final query =
          await _worksRef.orderBy('dateDebut', descending: true).get();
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

  Future<String> createWork(Map<String, dynamic> workData) async {
    return _handleRequest(() async {
      final payload = Map<String, dynamic>.from(workData);
      payload['createdAt'] = FieldValue.serverTimestamp();
      payload['updatedAt'] = FieldValue.serverTimestamp();

      final doc = await _worksRef.add(payload);
      return doc.id;
    }, defaultValue: '');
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

  // ========== MIGRATION ET NORMALISATION ==========

  /// Normalise les champs d'un utilisateur pour assurer la cohérence
  Future<void> normalizeUserFields(String userId) async {
    return _handleRequest(() async {
      final doc = await _usersRef.doc(userId).get();
      if (!doc.exists) return;

      final data = doc.data() as Map<String, dynamic>;
      final updates = <String, dynamic>{};

      print('🟡 Normalisation des champs pour $userId');

      // 1. Normaliser le nom - priorité à fullName
      final nameValue = data['fullName'] ??
          data['fullname'] ??
          data['name'] ??
          data['displayName'];
      if (nameValue != null && nameValue.toString().isNotEmpty) {
        updates['fullName'] = nameValue.toString();
        print('  - Nom normalisé: ${nameValue.toString()}');
      }

      // 2. Normaliser l'appartement
      final aptValue = data['apartmentNumber'] ??
          data['lot'] ??
          data['apartment'] ??
          data['appartement'] ??
          data['apt'];
      if (aptValue != null && aptValue.toString().isNotEmpty) {
        updates['apartmentNumber'] = aptValue.toString();
        updates['lot'] = aptValue.toString(); // Garder pour compatibilité
        print('  - Appartement normalisé: ${aptValue.toString()}');
      }

      // 3. Normaliser le bâtiment
      final buildingValue = data['building'] ??
          data['batiment'] ??
          data['bâtiment'] ??
          data['bloc'];
      if (buildingValue != null && buildingValue.toString().isNotEmpty) {
        updates['building'] = buildingValue.toString();
        updates['batiment'] =
            buildingValue.toString(); // Garder pour compatibilité
        print('  - Bâtiment normalisé: ${buildingValue.toString()}');
      }

      // 4. Normaliser l'étage
      final floorValue = data['floor'] ?? data['etage'] ?? data['floorNumber'];
      if (floorValue != null) {
        if (floorValue is int) {
          updates['floor'] = floorValue;
        } else {
          updates['floor'] = int.tryParse(floorValue.toString()) ?? 0;
        }
        updates['etage'] = updates['floor']; // Garder pour compatibilité
        print('  - Étage normalisé: ${updates['floor']}');
      }

      // 5. Normaliser les rôles
      if (data['roles'] != null ||
          data['availableRoles'] != null ||
          data['userRoles'] != null) {
        final roles =
            data['roles'] ?? data['availableRoles'] ?? data['userRoles'] ?? [];
        if (roles is List) {
          updates['roles'] = roles;
          updates['availableRoles'] = roles; // Garder pour compatibilité
          print('  - Rôles normalisés: $roles');
        }
      }

      // 6. Normaliser la photo
      final photoValue =
          data['photoUrl'] ?? data['photoURL'] ?? data['photo_url'];
      if (photoValue != null && photoValue.toString().isNotEmpty) {
        updates['photoUrl'] = photoValue.toString();
        print('  - Photo normalisée');
      }

      // 7. Normaliser le statut
      final statusValue = data['status'] ?? data['accountStatus'] ?? 'active';
      updates['status'] = statusValue.toString();

      // Appliquer les mises à jour
      if (updates.isNotEmpty) {
        updates['lastNormalizedAt'] = FieldValue.serverTimestamp();
        updates['normalizationVersion'] = '1.0.0';

        await _usersRef.doc(userId).update(updates);
        print('✅ Normalisation terminée pour $userId');
        print('   Champs mis à jour: ${updates.keys}');

        // Logger l'activité
        await logActivity(userId, 'fields_normalized', details: {
          'updatedFields': updates.keys.toList(),
          'version': '1.0.0'
        });
      } else {
        print('ℹ️ Aucune normalisation nécessaire pour $userId');
      }
    });
  }

  /// Normalise tous les utilisateurs (à utiliser une seule fois)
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

        // Petite pause pour éviter de surcharger Firestore
        await Future.delayed(const Duration(milliseconds: 100));
      }

      print('\n${'=' * 50}');
      print('📊 RÉSUMÉ DE LA NORMALISATION');
      print('=' * 50);
      print('✅ Succès: $successCount');
      print('❌ Erreurs: $errorCount');
      print('📝 Total: ${users.docs.length}');
      print('=' * 50);
    });
  }

  Future<List<Map<String, dynamic>>> getAllAppartements() async {
    final snap =
        await FirebaseFirestore.instance.collection('appartements').get();

    return snap.docs.map((doc) {
      return {
        ...doc.data(),
        'id': doc.id,
      };
    }).toList();
  }

  /// Récupère les statistiques des champs pour debug
  Future<Map<String, dynamic>> getUserFieldStats(String userId) async {
    return _handleRequest(() async {
      final doc = await _usersRef.doc(userId).get();
      if (!doc.exists) return {'error': 'User not found'};

      final data = doc.data() as Map<String, dynamic>;

      // Compter les champs par catégorie
      final nameFields = ['fullName', 'fullname', 'name', 'displayName'];
      final aptFields = [
        'apartmentNumber',
        'lot',
        'apartment',
        'appartement',
        'apt'
      ];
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
            'current_value':
                _getFirstValue(data, photoFields) != null ? 'exists' : null,
          },
        },
        'duplicates': _findDuplicates(data),
      };
    }, defaultValue: {});
  }

  /// Récupère les statistiques pour tous les utilisateurs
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

        // Vérifier les doublons de nom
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
            ? '${(normalizedUsers / totalUsers * 100).toStringAsFixed(1)}%'
            : '0%',
      };
    }, defaultValue: {});
  }

  // ========== UTILITAIRES PRIVÉS ==========

  List<String> _getExistingFields(
      Map<String, dynamic> data, List<String> fields) {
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

    // Vérifier les doublons de nom
    final nameValues = <String, dynamic>{};
    if (data.containsKey('fullName')) nameValues['fullName'] = data['fullName'];
    if (data.containsKey('fullname')) nameValues['fullname'] = data['fullname'];
    if (data.containsKey('name')) nameValues['name'] = data['name'];

    if (nameValues.length > 1) {
      duplicates['name'] = nameValues;
    }

    // Vérifier les doublons d'appartement
    final aptValues = <String, dynamic>{};
    if (data.containsKey('apartmentNumber')) {
      aptValues['apartmentNumber'] = data['apartmentNumber'];
    }
    if (data.containsKey('lot')) aptValues['lot'] = data['lot'];
    if (data.containsKey('apartment')) {
      aptValues['apartment'] = data['apartment'];
    }

    if (aptValues.length > 1) {
      duplicates['apartment'] = aptValues;
    }

    return duplicates;
  }
  // Ajouter ces méthodes dans la classe FirestoreService

  /// Récupère les statistiques de revenus mensuels
  Future<Map<String, dynamic>> getMonthlyRevenueStats() async {
    try {
      final now = DateTime.now();
      final year = now.year;
      final List<double> monthlyValues = List.filled(12, 0.0);
      final List<String> months = const [
        'Jan',
        'Fév',
        'Mar',
        'Avr',
        'Mai',
        'Juin',
        'Juil',
        'Aoû',
        'Sep',
        'Oct',
        'Nov',
        'Déc'
      ];

      final paymentsSnapshot = await _firestore
          .collection('paiements')
          .where('status', isEqualTo: 'paid')
          .get();

      for (final doc in paymentsSnapshot.docs) {
        final data = doc.data();
        Timestamp? dateTimestamp = data['datePaiement'] as Timestamp?;
        if (dateTimestamp != null) {
          final date = dateTimestamp.toDate();
          if (date.year == year) {
            final monthIndex = date.month - 1;
            final amount = (data['montant'] ?? 0).toDouble();
            monthlyValues[monthIndex] += amount;
          }
        }
      }

      return {
        'values': monthlyValues,
        'months': months,
      };
    } catch (e) {
      debugPrint('Erreur getMonthlyRevenueStats: $e');
      return {'values': <double>[], 'months': <String>[]};
    }
  }

  /// Récupère la répartition des dépenses par catégorie
  Future<Map<String, double>> getExpenseBreakdown() async {
    try {
      final snapshot = await _firestore
          .collection('depenses')
          .where('statut', isEqualTo: 'payee')
          .get();

      final Map<String, double> breakdown = {};

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final categorie = data['categorie']?.toString() ?? 'Autres';
        final montant = (data['montant'] ?? 0).toDouble();

        breakdown[categorie] = (breakdown[categorie] ?? 0) + montant;
      }

      return breakdown;
    } catch (e) {
      debugPrint('Erreur getExpenseBreakdown: $e');
      return {};
    }
  }

// ========== PARKINGS ==========
  Future<List<Map<String, dynamic>>> getAllParkings() async {
    return _handleRequest(() async {
      final query = await _firestore.collection('parkings').get();
      return query.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
    }, defaultValue: []);
  }

  Future<Map<String, dynamic>?> getParking(String parkingId) async {
    return _handleRequest(() async {
      final doc = await _firestore.collection('parkings').doc(parkingId).get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }
      return null;
    }, defaultValue: null);
  }

  /// Récupère le taux de recouvrement
  Future<double> getCollectionRate() async {
    try {
      // Total des dettes
      final dettesSnapshot = await _firestore.collection('dettes').get();
      double totalDu = 0;
      for (final doc in dettesSnapshot.docs) {
        totalDu += (doc.data()['montant_original'] ?? 0).toDouble();
      }

      // Total payé
      final paymentsSnapshot = await _firestore
          .collection('paiements')
          .where('status', isEqualTo: 'paid')
          .get();
      double totalPaye = 0;
      for (final doc in paymentsSnapshot.docs) {
        totalPaye += (doc.data()['montant'] ?? 0).toDouble();
      }

      if (totalDu == 0) return 100;
      return (totalPaye / totalDu) * 100;
    } catch (e) {
      debugPrint('Erreur getCollectionRate: $e');
      return 0;
    }
  }
}
