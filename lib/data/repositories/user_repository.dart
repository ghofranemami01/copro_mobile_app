import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/settings_model.dart';
import '../models/user_model.dart';
import 'firestore_repository.dart';

class UserRepository {
  final FirestoreRepository _firestoreRepository;

  UserRepository({FirestoreRepository? firestoreRepository})
      : _firestoreRepository = firestoreRepository ?? FirestoreRepository();

  Future<UserModel?> getById(String userId) {
    return _firestoreRepository.getUser(userId);
  }

  Future<List<UserModel>> getAll() {
    return _firestoreRepository.getAllUsers();
  }

  Future<void> save(UserModel user) async {
    final existing = await getById(user.uid);
    if (existing == null) {
      await _firestoreRepository.createUser(user);
      return;
    }

    await _firestoreRepository.updateUser(user.uid, user.toMap());
  }

  Future<void> updateProfile(
    String userId, {
    String? fullName,
    String? phone,
    String? photoUrl,
    String? building,
    String? apartmentNumber,
    int? floor,
    bool? hasParking,
  }) async {
    final data = <String, dynamic>{
      if (fullName != null) 'fullName': fullName,
      if (phone != null) 'phone': phone,
      if (photoUrl != null) 'photoUrl': photoUrl,
      if (building != null) 'building': building,
      if (apartmentNumber != null) 'apartmentNumber': apartmentNumber,
      if (floor != null) 'floor': floor,
      if (hasParking != null) 'hasParking': hasParking,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await _firestoreRepository.updateUser(userId, data);
  }

  Future<void> switchRole(String userId, String selectedRole) async {
    await _firestoreRepository.updateUserRole(
      userId: userId,
      selectedRole: selectedRole,
    );
  }

  Future<void> updateLastLogin(String userId) async {
    await _firestoreRepository.updateUser(userId, {
      'lastLogin': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setActive(String userId, bool isActive) {
    return _firestoreRepository.updateUser(userId, {'isActive': isActive});
  }

  Future<void> addRole(String userId, String role) async {
    final user = await getById(userId);
    if (user == null) return;

    final nextRoles = <String>{...user.roles, role}.toList(growable: false);
    await _firestoreRepository.updateUser(userId, {
      'roles': nextRoles,
      'availableRoles': nextRoles,
    });
  }

  Future<SettingsModel?> getSettings(String userId) {
    return _firestoreRepository.getUserSettings(userId);
  }

  Future<void> updateSettings(String userId, Map<String, dynamic> data) {
    return _firestoreRepository.updateUserSettings(userId, data);
  }
}
