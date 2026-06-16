import 'package:flutter/material.dart';

import '../../core/security/role_guard.dart';
import '../../core/services/auth_service.dart';
import '../../data/models/user_model.dart';

class RoleBasedWidget extends StatelessWidget {
  final Widget child;
  final List<String>? allowedRoles;
  final List<String>? deniedRoles;
  final Widget? fallback;
  final Widget? loading;

  const RoleBasedWidget({
    super.key,
    required this.child,
    this.allowedRoles,
    this.deniedRoles,
    this.fallback,
    this.loading,
  });

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();

    if (authService.currentUser == null) {
      return fallback ?? const SizedBox.shrink();
    }

    return FutureBuilder<UserModel?>(
      future: authService.getCurrentUserModel(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return loading ?? const SizedBox.shrink();
        }

        final role = snapshot.data?.selectedRole;
        final hasAllowed = allowedRoles == null ||
            allowedRoles!.isEmpty ||
            RoleGuard.isAllowedRole(role, allowedRoles!);
        final hasDenied = deniedRoles != null &&
            deniedRoles!.isNotEmpty &&
            RoleGuard.isDeniedRole(role, deniedRoles!);

        final canShow = hasAllowed && !hasDenied;
        if (canShow) return child;
        return fallback ?? const SizedBox.shrink();
      },
    );
  }
}
