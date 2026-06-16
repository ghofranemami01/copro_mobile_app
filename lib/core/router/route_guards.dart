import 'package:flutter/material.dart';

import '../../data/models/user_model.dart';
import '../security/permissions.dart';
import '../security/role_guard.dart';
import '../services/auth_service.dart';

class RouteGuards {
  static bool isAuthenticated(AuthService authService) {
    return authService.currentUser != null;
  }

  static bool hasAllowedRole(String? role, Iterable<String> allowedRoles) {
    return RoleGuard.isAllowedRole(role, allowedRoles);
  }

  static bool hasPermission(String? role, AppPermission permission) {
    return Permissions.hasPermission(role, permission);
  }
}

class AuthGuard extends StatelessWidget {
  final Widget child;
  final String redirectTo;

  const AuthGuard({
    super.key,
    required this.child,
    this.redirectTo = '/login',
  });

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();
    if (RouteGuards.isAuthenticated(authService)) {
      return child;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) {
        Navigator.of(context).pushReplacementNamed(redirectTo);
      }
    });

    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}

class RoleRouteGuard extends StatelessWidget {
  final Widget child;
  final List<String> allowedRoles;
  final String unauthenticatedRedirect;
  final Widget? unauthorizedPage;

  const RoleRouteGuard({
    super.key,
    required this.child,
    required this.allowedRoles,
    this.unauthenticatedRedirect = '/login',
    this.unauthorizedPage,
  });

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();
    if (!RouteGuards.isAuthenticated(authService)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          Navigator.of(context).pushReplacementNamed(unauthenticatedRedirect);
        }
      });

      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return FutureBuilder<UserModel?>(
      future: authService.getCurrentUserModel(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final role = snapshot.data?.selectedRole;
        final canAccess = RouteGuards.hasAllowedRole(role, allowedRoles);
        if (canAccess) {
          return child;
        }

        return unauthorizedPage ?? const _DefaultUnauthorizedPage();
      },
    );
  }
}

class _DefaultUnauthorizedPage extends StatelessWidget {
  const _DefaultUnauthorizedPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Acces refuse')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 56),
              const SizedBox(height: 12),
              const Text(
                'Vous n\'avez pas les droits pour acceder a cette page.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () =>
                    Navigator.of(context).pushReplacementNamed('/home'),
                child: const Text('Retour a l\'accueil'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
