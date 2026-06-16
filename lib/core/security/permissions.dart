enum AppPermission {
  viewDashboard,
  viewCharges,
  manageCharges,
  viewBudget,
  manageBudget,
  viewDebts,
  manageDebts,
  viewDocuments,
  uploadDocuments,
  validateDocuments,
  viewMeetings,
  manageMeetings,
  viewReports,
  manageReports,
  viewPayments,
  managePayments,
  viewUsers,
  manageUsers,
  viewResidences,
  manageResidences,
  viewWorks,
  manageWorks,
  vote,
  manageSettings,
}

class Permissions {
  static final Map<String, Set<AppPermission>> _rolePermissions = {
    'admin': {
      ...AppPermission.values,
    },
    'president': {
      AppPermission.viewDashboard,
      AppPermission.viewCharges,
      AppPermission.manageCharges,
      AppPermission.viewBudget,
      AppPermission.manageBudget,
      AppPermission.viewDebts,
      AppPermission.manageDebts,
      AppPermission.viewDocuments,
      AppPermission.uploadDocuments,
      AppPermission.validateDocuments,
      AppPermission.viewMeetings,
      AppPermission.manageMeetings,
      AppPermission.viewReports,
      AppPermission.manageReports,
      AppPermission.viewPayments,
      AppPermission.managePayments,
      AppPermission.viewUsers,
      AppPermission.manageUsers,
      AppPermission.viewResidences,
      AppPermission.manageResidences,
      AppPermission.viewWorks,
      AppPermission.manageWorks,
      AppPermission.manageSettings,
      AppPermission.vote,
    },
    'president': {
      AppPermission.viewDashboard,
      AppPermission.viewCharges,
      AppPermission.viewBudget,
      AppPermission.viewDebts,
      AppPermission.viewDocuments,
      AppPermission.validateDocuments,
      AppPermission.viewMeetings,
      AppPermission.manageMeetings,
      AppPermission.viewReports,
      AppPermission.viewPayments,
      AppPermission.viewUsers,
      AppPermission.viewResidences,
      AppPermission.viewWorks,
      AppPermission.vote,
    },
    'tresorier': {
      AppPermission.viewDashboard,
      AppPermission.viewCharges,
      AppPermission.manageCharges,
      AppPermission.viewBudget,
      AppPermission.manageBudget,
      AppPermission.viewDebts,
      AppPermission.manageDebts,
      AppPermission.viewDocuments,
      AppPermission.uploadDocuments,
      AppPermission.viewReports,
      AppPermission.manageReports,
      AppPermission.viewPayments,
      AppPermission.managePayments,
      AppPermission.viewMeetings,
      AppPermission.vote,
    },
    'proprietaire': {
      AppPermission.viewDashboard,
      AppPermission.viewCharges,
      AppPermission.viewBudget,
      AppPermission.viewDebts,
      AppPermission.viewDocuments,
      AppPermission.uploadDocuments,
      AppPermission.viewMeetings,
      AppPermission.viewReports,
      AppPermission.viewPayments,
      AppPermission.viewWorks,
      AppPermission.vote,
    },
    'locataire': {
      AppPermission.viewDashboard,
      AppPermission.viewCharges,
      AppPermission.viewDebts,
      AppPermission.viewDocuments,
      AppPermission.viewMeetings,
      AppPermission.viewPayments,
      AppPermission.viewWorks,
    },
  };

  static String normalizeRole(String? role) {
    if (role == null || role.trim().isEmpty) return '';

    final lower = role.toLowerCase().trim();
    final deAccented = lower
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

    if (deAccented == 'admin' || deAccented == 'administrateur') return 'admin';
    if (deAccented == 'coproprietaire' || deAccented == 'proprietaire') {
      return 'proprietaire';
    }
    if (deAccented == 'locataire') return 'locataire';
    if (deAccented == 'syndic') return 'syndic';
    if (deAccented == 'tresorier') return 'tresorier';
    if (deAccented == 'president') return 'president';

    return deAccented;
  }

  static Set<AppPermission> permissionsForRole(String? role) {
    return _rolePermissions[normalizeRole(role)] ?? <AppPermission>{};
  }

  static bool hasPermission(String? role, AppPermission permission) {
    return permissionsForRole(role).contains(permission);
  }

  static bool hasAnyPermission(
      String? role, Iterable<AppPermission> permissions) {
    final rolePermissions = permissionsForRole(role);
    return permissions.any(rolePermissions.contains);
  }

  static bool hasAllPermissions(
      String? role, Iterable<AppPermission> permissions) {
    final rolePermissions = permissionsForRole(role);
    return permissions.every(rolePermissions.contains);
  }
}
