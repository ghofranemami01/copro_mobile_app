import 'package:flutter/material.dart';

import 'permissions.dart';

class RoleGuard {
  static bool isAllowedRole(
      String? currentRole, Iterable<String> allowedRoles) {
    final normalizedCurrent = Permissions.normalizeRole(currentRole);
    final normalizedAllowed = allowedRoles
        .map(Permissions.normalizeRole)
        .where((role) => role.isNotEmpty)
        .toSet();

    if (normalizedAllowed.isEmpty) return true;
    return normalizedAllowed.contains(normalizedCurrent);
  }

  static bool isDeniedRole(String? currentRole, Iterable<String> deniedRoles) {
    final normalizedCurrent = Permissions.normalizeRole(currentRole);
    final normalizedDenied = deniedRoles
        .map(Permissions.normalizeRole)
        .where((role) => role.isNotEmpty)
        .toSet();

    return normalizedDenied.contains(normalizedCurrent);
  }
}

class RoleGuardWidget extends StatelessWidget {
  final String? role;
  final List<String> allowedRoles;
  final Widget child;
  final Widget? fallback;

  const RoleGuardWidget({
    super.key,
    required this.role,
    required this.allowedRoles,
    required this.child,
    this.fallback,
  });

  @override
  Widget build(BuildContext context) {
    final canAccess = RoleGuard.isAllowedRole(role, allowedRoles);
    if (canAccess) return child;

    return fallback ?? const SizedBox.shrink();
  }
}
