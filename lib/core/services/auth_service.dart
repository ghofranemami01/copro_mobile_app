import 'package:copro_mobile_app/data/models/user_model.dart';
import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirestoreService _firestoreService = FirestoreService();

  static const List<String> _rolePriority = [
    'Copropriétaire',
    'Locataire',
    'Président',
    'President',
    'Admin',
    'Administrateur',
    'Membre',
  ];

  // Stream d'utilisateur
  Stream<User?> get user => _auth.authStateChanges();

  Future<User?> waitForAuthState() async {
    try {
      return await _auth.authStateChanges().first;
    } catch (e) {
      print('Erreur waitForAuthState: $e');
      return currentUser;
    }
  }

  // Utilisateur courant
  User? get currentUser => _auth.currentUser;

  // ========== AUTHENTIFICATION ==========
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (e) {
      print('Erreur signOut: $e');
      rethrow;
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  Future<void> updatePassword(String newPassword) async {
    try {
      await currentUser?.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final user = _auth.currentUser;

      if (user == null) {
        throw Exception('Aucun utilisateur connecté');
      }

      if (user.email == null) {
        throw Exception('Email utilisateur non disponible');
      }

      // Réauthentifier l'utilisateur
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );

      await user.reauthenticateWithCredential(credential);

      // Changer le mot de passe
      await user.updatePassword(newPassword);

      // Mettre à jour Firestore
      await _firestore.collection('users').doc(user.uid).update({
        'passwordChangedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Logger l'activité
      await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('activities')
          .add({
        'action': 'password_changed',
        'timestamp': FieldValue.serverTimestamp(),
        'details': 'Mot de passe modifié avec succès',
      });
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  // ========== MISE À JOUR DU PROFIL ==========
  Future<void> updateProfile({
    String? displayName,
    String? photoUrl,
  }) async {
    try {
      final user = _auth.currentUser;

      if (user == null) {
        throw Exception('Aucun utilisateur connecté');
      }

      print('🟡 Mise à jour Auth - DisplayName: $displayName');
      print('🟡 Mise à jour Auth - PhotoURL: $photoUrl');

      // Mettre à jour le profil
      if (displayName != null) {
        await user.updateDisplayName(displayName);
      }

      if (photoUrl != null) {
        await user.updatePhotoURL(photoUrl);
      }

      // IMPORTANT: Recharger l'utilisateur
      await user.reload();

      // Vérifier que les changements sont appliqués
      final updatedUser = _auth.currentUser;
      print('🟢 Après mise à jour - DisplayName: ${updatedUser?.displayName}');
      print('🟢 Après mise à jour - PhotoURL: ${updatedUser?.photoURL}');
    } on FirebaseAuthException catch (e) {
      print('🔴 Erreur Auth: ${e.code} - ${e.message}');
      throw _handleAuthException(e);
    } catch (e) {
      print('🔴 Erreur générale: $e');
      throw Exception('Erreur lors de la mise à jour du profil: $e');
    }
  }

  Future<void> updateEmail({
    required String newEmail,
    required String password,
  }) async {
    try {
      final user = _auth.currentUser;

      if (user == null) {
        throw Exception('Aucun utilisateur connecté');
      }

      if (user.email == null) {
        throw Exception('Email utilisateur non disponible');
      }

      // Réauthentifier l'utilisateur
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: password,
      );

      await user.reauthenticateWithCredential(credential);

      // Mettre à jour l'email
      await user.verifyBeforeUpdateEmail(newEmail.trim());

      // Mettre à jour Firestore
      await _firestore.collection('users').doc(user.uid).update({
        'email': newEmail.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  // ========== GESTION DES ERREURS ==========
  String _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'Aucun utilisateur trouvé avec cet email';
      case 'wrong-password':
        return 'Mot de passe incorrect';
      case 'invalid-email':
        return 'Email invalide';
      case 'user-disabled':
        return 'Ce compte a été désactivé';
      case 'too-many-requests':
        return 'Trop de tentatives. Veuillez réessayer plus tard';
      case 'operation-not-allowed':
        return 'Opération non autorisée';
      case 'email-already-in-use':
        return 'Cet email est déjà utilisé';
      case 'weak-password':
        return 'Le mot de passe est trop faible (minimum 6 caractères)';
      case 'requires-recent-login':
        return 'Cette opération nécessite une authentification récente. Veuillez vous reconnecter.';
      case 'network-request-failed':
        return 'Problème de connexion réseau';
      default:
        return 'Erreur: ${e.message}';
    }
  }

  // ========== GESTION DE SESSION ==========
  Future<bool> isFirstLogin(User user) async {
    return user.metadata.creationTime == user.metadata.lastSignInTime;
  }

  Future<UserModel?> getCurrentUserModel() async {
    if (currentUser == null) return null;
    return await _firestoreService.getUser(currentUser!.uid);
  }

  Future<User?> getCurrentUserWithReload() async {
    try {
      await _auth.currentUser?.reload();
      return _auth.currentUser;
    } catch (e) {
      print('Erreur reload: $e');
      return _auth.currentUser;
    }
  }

  // ========== INITIALISATION ==========
  Future<UserModel> initializeUserAfterLogin(User user) async {
    final isFirst = await isFirstLogin(user);
    final userModel = await _firestoreService.getUser(user.uid);

    if (userModel != null) {
      // Mettre à jour lastLogin
      await _firestoreService.updateUser(user.uid, {
        'lastLogin': FieldValue.serverTimestamp(),
      });
      return userModel;
    } else {
      // Créer un nouvel utilisateur
      final newUser = UserModel(
        uid: user.uid,
        email: user.email ?? '',
        roles: ['Copropriétaire'],
        selectedRole: 'Copropriétaire',
        residence: '',
        firstLogin: isFirst,
      );
      await _firestoreService.createUser(newUser);
      return newUser;
    }
  }

  String resolvePreferredRole(
    List<String> roles, {
    String? selectedRole,
  }) {
    final normalizedRoles =
        roles.map(_normalizeRoleLabel).where((role) => role.isNotEmpty).toSet();

    final normalizedSelected = _normalizeRoleLabel(selectedRole);
    if (normalizedSelected.isNotEmpty &&
        normalizedRoles.contains(normalizedSelected)) {
      return selectedRole!.trim();
    }

    for (final preferred in _rolePriority) {
      final normalizedPreferred = _normalizeRoleLabel(preferred);
      if (normalizedRoles.contains(normalizedPreferred)) {
        return preferred;
      }
    }

    if (roles.isNotEmpty) {
      return roles.first.trim();
    }

    return 'Copropriétaire';
  }

  String _normalizeRoleLabel(String? role) {
    if (role == null) return '';

    final lower = role.toLowerCase().trim();
    return lower
        .replaceAll('é', 'e')
        .replaceAll('è', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('à', 'a')
        .replaceAll('â', 'a')
        .replaceAll('î', 'i')
        .replaceAll('ï', 'i')
        .replaceAll('ô', 'o')
        .replaceAll('ù', 'u')
        .replaceAll('û', 'u')
        .replaceAll('ç', 'c');
  }

  // ========== UTILITAIRES ==========
  bool get isAuthenticated => currentUser != null;

  String? get currentUserId => currentUser?.uid;

  Future<void> reloadCurrentUser() async {
    await currentUser?.reload();
  }

  Map<String, dynamic> getUserDebugInfo() {
    final user = currentUser;
    if (user == null) return {'error': 'No user'};

    return {
      'uid': user.uid,
      'email': user.email,
      'displayName': user.displayName,
      'photoURL': user.photoURL,
      'emailVerified': user.emailVerified,
      'creationTime': user.metadata.creationTime.toString(),
      'lastSignInTime': user.metadata.lastSignInTime.toString(),
    };
  }
}
