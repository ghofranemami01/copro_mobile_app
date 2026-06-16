import '../models/settings_model.dart';
import '../models/user_model.dart';
import 'firestore_service.dart';

class FirestoreRepository {
  final FirestoreService _service;

  FirestoreRepository({FirestoreService? service})
      : _service = service ?? FirestoreService();

  Future<UserModel?> getUser(String userId) => _service.getUser(userId);

  Future<List<UserModel>> getAllUsers() => _service.getAllUsers();

  Future<void> createUser(UserModel user) => _service.createUser(user);

  Future<void> updateUser(String userId, Map<String, dynamic> data) =>
      _service.updateUser(userId, data);

  Future<void> updateUserRole({
    required String userId,
    required String selectedRole,
  }) =>
      _service.updateUserRole(userId: userId, selectedRole: selectedRole);

  Future<void> logActivity(
    String userId,
    String action, {
    Map<String, dynamic>? details,
  }) =>
      _service.logActivity(userId, action, details: details);

  Future<SettingsModel?> getUserSettings(String userId) =>
      _service.getUserSettings(userId);

  Future<void> updateUserSettings(String userId, Map<String, dynamic> data) =>
      _service.updateUserSettings(userId, data);

  Future<List<Map<String, dynamic>>> getAllResidences() =>
      _service.getAllResidences();

  Future<List<Map<String, dynamic>>> getAllBuildings() =>
      _service.getAllBuildings();

  Future<List<Map<String, dynamic>>> getAllApartments() =>
      _service.getAllApartments();

  Future<Map<String, dynamic>> getPaymentStats() => _service.getPaymentStats();

  Future<Map<String, dynamic>> getWorkStats() => _service.getWorkStats();
}
