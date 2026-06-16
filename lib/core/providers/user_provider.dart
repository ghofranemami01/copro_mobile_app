import 'package:flutter/foundation.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/data/models/user_model.dart';
import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:copro_mobile_app/core/permissions/role_permissions.dart';

class UserProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();

  UserModel? _user;
  bool _isLoading = true;
  bool _isRefreshing = false;

  UserModel? get user => _user;
  bool get isLoading => _isLoading;
  bool get isRefreshing => _isRefreshing;

  String get role => RolePermissions.normalize(_user?.selectedRole ?? '');

  // Getters pour les 7 rôles
  bool get isAdmin => const {'admin', 'administrateur'}.contains(role);
  bool get isPresident => role == 'president';
  bool get isTresorier => role == 'tresorier';
  bool get isSecretaireGeneral =>
      const {'secretairegeneral', 'secretaire'}.contains(role);
  bool get isMembreSyndicat =>
      const {'membresyndicat', 'membre'}.contains(role);
  bool get isCoproprietaire =>
      const {'coproprietaire', 'proprietaire'}.contains(role);
  bool get isLocataire => role == 'locataire';

  // Permissions basées sur les rôles
  bool get canManageSystem => RolePermissions.canManageSystem(role);
  bool get canAssignPermissions => RolePermissions.canAssignPermissions(role);
  bool get canFullyManageProperties =>
      RolePermissions.canFullyManageProperties(role);
  bool get canManageUsers => RolePermissions.canManageUsers(role);
  bool get canManageFinances => RolePermissions.canManageFinances(role);
  bool get canManageOfficialCommunication =>
      RolePermissions.canManageOfficialCommunication(role);
  bool get canViewOnly => RolePermissions.canViewOnly(role);
  bool get canAccessOwnProperty => RolePermissions.canAccessOwnProperty(role);
  bool get canModifyOwnProperty => RolePermissions.canModifyOwnProperty(role);
  bool get canReadOnly => RolePermissions.canReadOnly(role);
  bool get canUploadDocuments => RolePermissions.canUploadDocuments(role);
  bool get canAccessConfiguration =>
      RolePermissions.canAccessConfiguration(role);
  bool get canManageMeetings => RolePermissions.canManageMeetings(role);
  bool get canViewReports => RolePermissions.canViewReports(role);
  bool get canGenerateReports => RolePermissions.canGenerateReports(role);
  bool get canMakePayments => RolePermissions.canMakePayments(role);
  bool get canValidatePayments => RolePermissions.canValidatePayments(role);
  bool get canSendBroadcastNotifications =>
      RolePermissions.canSendBroadcastNotifications(role);

  // Niveau de permission
  PermissionLevel get permissionLevel =>
      RolePermissions.getPermissionLevel(role);

  // Méthode utilitaire pour vérifier si l'utilisateur a un rôle spécifique
  bool hasRole(String roleToCheck) {
    return role == RolePermissions.normalize(roleToCheck);
  }

  // Vérifier si l'utilisateur a au moins un des rôles spécifiés
  bool hasAnyRole(List<String> rolesToCheck) {
    return rolesToCheck.any((r) => role == RolePermissions.normalize(r));
  }

  // Vérifier si l'utilisateur a tous les rôles spécifiés
  bool hasAllRoles(List<String> rolesToCheck) {
    return rolesToCheck.every((r) => role == RolePermissions.normalize(r));
  }

  Future<void> loadUser() async {
    _isLoading = true;
    notifyListeners();

    try {
      final firebaseUser = _authService.currentUser;
      if (firebaseUser != null) {
        _user = await _firestoreService.getUser(firebaseUser.uid);

        // ✅ Debug - À retirer en production
        debugPrint('🟢 UserProvider.loadUser - Role: ${_user?.selectedRole}');
        debugPrint('🟢 UserProvider.loadUser - Normalized role: $role');
        debugPrint('🟢 UserProvider.loadUser - Permission level: $permissionLevel');
      } else {
        _user = null;
      }
    } catch (e) {
      debugPrint('UserProvider.loadUser error: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ✅ Méthode refresh pour forcer le rechargement
  Future<void> refresh() async {
    if (_isRefreshing) return;

    _isRefreshing = true;
    notifyListeners();

    try {
      final firebaseUser = _authService.currentUser;
      if (firebaseUser != null) {
        _user = await _firestoreService.getUser(firebaseUser.uid);
        debugPrint('🟢 UserProvider.refresh - Nouveau rôle: ${_user?.selectedRole}');
        debugPrint('🟢 UserProvider.refresh - Normalized role: $role');
      }
    } catch (e) {
      debugPrint('UserProvider.refresh error: $e');
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  // ✅ Méthode pour mettre à jour le rôle localement
  void updateRole(String newRole) {
    if (_user != null) {
      _user = _user!.copyWith(selectedRole: newRole);
      notifyListeners();
      debugPrint('🟢 UserProvider.updateRole - Role updated to: $newRole');
    }
  }

  // ✅ Nettoyage
  void clear() {
    _user = null;
    _isLoading = false;
    _isRefreshing = false;
    notifyListeners();
  }
}