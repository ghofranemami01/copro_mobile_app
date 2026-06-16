import 'package:flutter/material.dart';

class AppColors {
  static const Color primaryDark = Color(0xFF0D1B3E);
  static const Color primaryLight = Color(0xFF1A2C5E);
  static const Color accentBlue = Color(0xFF1976D2);
  static const Color secondary = accentBlue;
  static const Color warning = Color(0xFF3F5E9C);
  static const Color error = Color(0xFF5A7BBF);
  static const Color success = Color(0xFF2A3F7A);
  static const Color background = Color(0xFFF5F5F5);
  static const Color surfaceContainerLow = Color(0xFFF8FAFF);
  static const Color textPrimary = Color(0xFF212121);
  static const Color textSecondary = Color(0xFF757575);
  static const Color divider = Color(0xFFBDBDBD);
  static const Color surface = Colors.white;
  static const Color softBlue = Color(0xFF64B5F6);
  static const Color info = Color(0xFF2196F3);

  // Rôles
  static const Color roleAdmin = Color(0xFF0D1B3E);
  static const Color rolePresident = Color(0xFF5A7BBF);
  static const Color roleTresorier = Color(0xFF3F5E9C);
  static const Color roleSecretaire = Color(0xFF7C9AD9);
  static const Color roleMembre = Color(0xFF9BB5E8);
  static const Color roleCoproprietaire = Color(0xFF1A2C5E);
  static const Color roleLocataire = Color(0xFF2A3F7A);
}

class AppStrings {
  static const String appName = 'SyndiPRO';
  static const String version = 'Version 1.0.0';
  static const String login = 'Connexion';
  static const String register = 'Inscription';
  static const String email = 'Email';
  static const String password = 'Mot de passe';
  static const String confirmPassword = 'Confirmer le mot de passe';
  static const String forgotPassword = 'Mot de passe oublié ?';
  static const String noAccount = 'Pas encore de compte ?';
  static const String haveAccount = 'Déjà un compte ?';
  static const String signUp = 'S\'inscrire';
  static const String signIn = 'Se connecter';
  static const String logout = 'Déconnexion';
  static const String profile = 'Profil';
  static const String editProfile = 'Modifier le profil';
  static const String changePassword = 'Changer le mot de passe';
  static const String save = 'Enregistrer';
  static const String cancel = 'Annuler';
  static const String delete = 'Supprimer';
  static const String confirm = 'Confirmer';
  static const String loading = 'Chargement...';
  static const String error = 'Erreur';
  static const String success = 'Succès';
  static const String retry = 'Réessayer';
  static const String noData = 'Aucune donnée';
  static const String welcome = 'Bienvenue';
  static const String home = 'Accueil';
  static const String settings = 'Paramètres';
  static const String notifications = 'Notifications';
  static const String search = 'Rechercher';
  static const String filter = 'Filtrer';
  static const String sort = 'Trier';
  static const String more = 'Plus';
  static const String less = 'Moins';
  static const String yes = 'Oui';
  static const String no = 'Non';
  static const String unknown = 'Inconnu';
}

class AppDurations {
  static const Duration animationFast = Duration(milliseconds: 200);
  static const Duration animationNormal = Duration(milliseconds: 400);
  static const Duration animationSlow = Duration(milliseconds: 800);
  static const Duration snackBarShort = Duration(seconds: 2);
  static const Duration snackBarLong = Duration(seconds: 4);
  static const Duration timeout = Duration(seconds: 30);
  static const Duration splash = Duration(seconds: 3);
  static const Duration shortAnimation = Duration(milliseconds: 200);
}

class AppDimensions {
  static const double paddingSmall = 8.0;
  static const double paddingMedium = 16.0;
  static const double paddingLarge = 24.0;
  static const double marginSmall = 8.0;
  static const double marginMedium = 16.0;
  static const double marginLarge = 24.0;
  static const double borderRadiusSmall = 8.0;
  static const double borderRadiusMedium = 12.0;
  static const double borderRadiusLarge = 16.0;
  static const double borderRadiusExtraLarge = 30.0;
  static const double iconSizeSmall = 16.0;
  static const double iconSizeMedium = 24.0;
  static const double iconSizeLarge = 32.0;
  static const double avatarSizeSmall = 40.0;
  static const double avatarSizeMedium = 80.0;
  static const double avatarSizeLarge = 120.0;
  static const double maxWidthMobile = 600.0;
  static const double maxWidthTablet = 900.0;
  static const double maxWidthDesktop = 1400.0;
}

class AppRoles {
  static const String admin = 'Administrateur';
  static const String president = 'Président';
  static const String tresorier = 'Trésorier';
  static const String secretaireGeneral = 'Secrétaire général';
  static const String membreSyndicat = 'Membre du syndicat';
  static const String coproprietaire = 'Copropriétaire';
  static const String locataire = 'Locataire';

  static const List<String> allRoles = [
    admin,
    president,
    tresorier,
    secretaireGeneral,
    membreSyndicat,
    coproprietaire,
    locataire,
  ];

  static String getRoleLabel(String role) {
    switch (role) {
      case admin:
        return 'Administrateur';
      case president:
        return 'Président';
      case tresorier:
        return 'Trésorier';
      case secretaireGeneral:
        return 'Secrétaire général';
      case membreSyndicat:
        return 'Membre du syndicat';
      case coproprietaire:
        return 'Copropriétaire';
      case locataire:
        return 'Locataire';
      default:
        return role;
    }
  }

  static IconData getRoleIcon(String role) {
    switch (role) {
      case admin:
        return Icons.admin_panel_settings;
      case president:
        return Icons.star;
      case tresorier:
        return Icons.account_balance_wallet;
      case secretaireGeneral:
        return Icons.description;
      case membreSyndicat:
        return Icons.visibility;
      case coproprietaire:
        return Icons.home;
      case locataire:
        return Icons.key;
      default:
        return Icons.person;
    }
  }

  static Color getRoleColor(String role) {
    switch (role) {
      case admin:
        return AppColors.roleAdmin;
      case president:
        return AppColors.rolePresident;
      case tresorier:
        return AppColors.roleTresorier;
      case secretaireGeneral:
        return AppColors.roleSecretaire;
      case membreSyndicat:
        return AppColors.roleMembre;
      case coproprietaire:
        return AppColors.roleCoproprietaire;
      case locataire:
        return AppColors.roleLocataire;
      default:
        return AppColors.primaryDark;
    }
  }

  static String getRoleDescription(String role) {
    switch (role) {
      case admin:
        return 'Niveau de contrôle principal du système. Gestion globale des données immobilières, configuration de la plateforme et attribution des droits d\'accès aux membres du syndicat.';
      case president:
        return 'Bénéficie de tous les droits d\'administration et de gestion sur une ou plusieurs copropriétés.';
      case tresorier:
        return 'Copropriétaire élu, responsable du suivi financier, de la prévision du budget et de la validation des règlements.';
      case secretaireGeneral:
        return 'Copropriétaire élu, chargé de la rédaction des procès-verbaux (PV), de la gestion de l\'ordre du jour et de la communication officielle.';
      case membreSyndicat:
        return 'Accès en consultation permettant de visualiser les informations relatives à la copropriété sans possibilité de modification.';
      case coproprietaire:
        return 'Utilisateur standard qui accède aux informations et fonctionnalités liées à son lot et à sa copropriété.';
      case locataire:
        return 'Droits limités en lecture sur les informations générales de la copropriété et de son logement.';
      default:
        return role;
    }
  }
}

class RolePermissions {
  static String normalize(String role) {
    return role.trim().toLowerCase();
  }

  static String labelFor(String role) {
    switch (normalize(role)) {
      case 'admin':
      case 'administrateur':
        return 'Administrateur';
      case 'president':
        return 'Président';
      case 'tresorier':
        return 'Trésorier';
      case 'secretairegeneral':
      case 'secretaire':
        return 'Secrétaire général';
      case 'membresyndicat':
      case 'membre':
        return 'Membre du syndicat';
      case 'coproprietaire':
      case 'proprietaire':
        return 'Copropriétaire';
      case 'locataire':
        return 'Locataire';
      default:
        return role;
    }
  }

  // Gestion globale des données immobilières et configuration
  static bool canManageSystem(String role) {
    final normalized = normalize(role);
    return const {'admin', 'administrateur'}.contains(normalized);
  }

  // Attribution des droits d'accès aux membres
  static bool canAssignPermissions(String role) {
    final normalized = normalize(role);
    return const {'admin', 'administrateur'}.contains(normalized);
  }

  // Administration complète d'une ou plusieurs copropriétés
  static bool canFullyManageProperties(String role) {
    final normalized = normalize(role);
    return const {'admin', 'administrateur', 'president'}.contains(normalized);
  }

  // Gestion des utilisateurs
  static bool canManageUsers(String role) {
    final normalized = normalize(role);
    return const {'admin', 'administrateur', 'president'}.contains(normalized);
  }

  // Gestion financière, budget, validation des règlements
  static bool canManageFinances(String role) {
    final normalized = normalize(role);
    return const {'admin', 'administrateur', 'president', 'tresorier'}
        .contains(normalized);
  }

  // Rédaction des PV, ordre du jour, communication officielle
  static bool canManageOfficialCommunication(String role) {
    final normalized = normalize(role);
    return const {'admin', 'administrateur', 'president', 'secretairegeneral'}
        .contains(normalized);
  }

  // Consultation des informations sans modification
  static bool canViewOnly(String role) {
    final normalized = normalize(role);
    return const {'membresyndicat'}.contains(normalized);
  }

  // Accès aux informations liées à son lot uniquement
  static bool canAccessOwnProperty(String role) {
    final normalized = normalize(role);
    return const {'coproprietaire', 'locataire'}.contains(normalized);
  }

  // Peut modifier les informations de son lot
  static bool canModifyOwnProperty(String role) {
    final normalized = normalize(role);
    return const {'coproprietaire'}.contains(normalized);
  }

  // Consultation en lecture seule (locataire)
  static bool canReadOnly(String role) {
    final normalized = normalize(role);
    return const {'locataire'}.contains(normalized);
  }

  // Tableau de bord
  static bool canAccessDashboard(String role) {
    return true; // Tous les rôles ont accès au tableau de bord
  }

  // Documents
  static bool canAccessDocuments(String role) {
    final normalized = normalize(role);
    return !const {'locataire'}.contains(normalized);
  }

  static bool canUploadDocuments(String role) {
    final normalized = normalize(role);
    return const {'admin', 'administrateur', 'president', 'secretairegeneral'}
        .contains(normalized);
  }

  // Configuration
  static bool canAccessConfiguration(String role) {
    final normalized = normalize(role);
    return const {'admin', 'administrateur', 'president'}.contains(normalized);
  }

  // Réunions
  static bool canManageMeetings(String role) {
    final normalized = normalize(role);
    return const {'admin', 'administrateur', 'president', 'secretairegeneral'}
        .contains(normalized);
  }

  static bool canViewMeetings(String role) {
    return true; // Tous peuvent voir les réunions
  }

  // Rapports
  static bool canViewReports(String role) {
    final normalized = normalize(role);
    return const {
      'admin',
      'administrateur',
      'president',
      'tresorier',
      'secretairegeneral',
      'coproprietaire'
    }.contains(normalized);
  }

  static bool canGenerateReports(String role) {
    final normalized = normalize(role);
    return const {'admin', 'administrateur', 'president', 'tresorier'}
        .contains(normalized);
  }

  // Paiements
  static bool canMakePayments(String role) {
    final normalized = normalize(role);
    return const {'coproprietaire', 'locataire'}.contains(normalized);
  }

  static bool canValidatePayments(String role) {
    final normalized = normalize(role);
    return const {'admin', 'administrateur', 'president', 'tresorier'}
        .contains(normalized);
  }

  static bool canViewPayments(String role) {
    return true; // Tous peuvent voir leurs paiements
  }

  // Notifications
  static bool canSendBroadcastNotifications(String role) {
    final normalized = normalize(role);
    return const {'admin', 'administrateur', 'president', 'secretairegeneral'}
        .contains(normalized);
  }

  // Méthodes utilitaires pour obtenir le niveau de permission
  static PermissionLevel getPermissionLevel(String role) {
    final normalized = normalize(role);
    switch (normalized) {
      case 'admin':
      case 'administrateur':
        return PermissionLevel.superAdmin;
      case 'president':
        return PermissionLevel.fullManagement;
      case 'tresorier':
        return PermissionLevel.financialManagement;
      case 'secretairegeneral':
        return PermissionLevel.officialManagement;
      case 'coproprietaire':
        return PermissionLevel.standardUser;
      case 'membresyndicat':
        return PermissionLevel.viewOnly;
      case 'locataire':
        return PermissionLevel.limitedReadOnly;
      default:
        return PermissionLevel.viewOnly;
    }
  }
}

enum PermissionLevel {
  superAdmin,        // Admin : contrôle total du système
  fullManagement,    // Président : tous droits sur une ou plusieurs copropriétés
  financialManagement, // Trésorier : gestion financière
  officialManagement,   // Secrétaire général : PV, ordre du jour, communication
  standardUser,      // Copropriétaire : accès et modification de son lot
  viewOnly,          // Membre du syndicat : consultation uniquement
  limitedReadOnly,   // Locataire : droits limités en lecture
}

class AppRoutes {
  static const String login = '/login';
  static const String register = '/register';
  static const String home = '/home';
  static const String admin = '/admin';
  static const String profile = '/profile';
  static const String editProfile = '/profile/edit';
  static const String changePassword = '/profile/change-password';
  static const String settings = '/settings';
  static const String notifications = '/notifications';
  static const String payments = '/payments';
  static const String charges = '/charges';
  static const String works = '/works';
  static const String documents = '/documents';
  static const String residents = '/residents';
  static const String about = '/about';
  static const String help = '/help';
}

class AppTextStyles {
  static const TextStyle headline1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.bold,
    color: AppColors.textPrimary,
  );

  static const TextStyle headline2 = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.bold,
    color: AppColors.textPrimary,
  );

  static const TextStyle headline3 = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static const TextStyle body1 = TextStyle(
    fontSize: 16,
    color: AppColors.textPrimary,
  );

  static const TextStyle body2 = TextStyle(
    fontSize: 14,
    color: AppColors.textSecondary,
  );

  static const TextStyle button = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: Colors.white,
  );
}