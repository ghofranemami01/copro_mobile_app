import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/auth_service.dart';
import '../../../data/repositories/firestore_service.dart';
import '../../../core/providers/user_provider.dart';
import 'admin_dashboard_page.dart';
import 'copro_dashboard_page.dart';
import 'home_page.dart';

class DashboardRouterPage extends StatefulWidget {
  const DashboardRouterPage({super.key});

  @override
  State<DashboardRouterPage> createState() => _DashboardRouterPageState();
}

class _DashboardRouterPageState extends State<DashboardRouterPage> {
  final _authService = AuthService();
  final _firestoreService = FirestoreService();

  Widget? _currentDashboard;
  bool _isLoading = true;
  String? _error;
  bool _isLoadingDashboard = false;
  String? _lastRole; // Pour suivre les changements de rôle

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  @override
  void dispose() {
    _isLoadingDashboard = false;
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Écouter les changements de rôle dans UserProvider
    final userProvider = Provider.of<UserProvider>(context, listen: true);

    if (!userProvider.isLoading && userProvider.user != null && !_isLoadingDashboard) {
      final currentRole = userProvider.user?.selectedRole;
      if (_lastRole != currentRole) {
        _lastRole = currentRole;
        _reloadDashboard(); // ✅ Recharger quand le rôle change
      }
    }
  }

  void _reloadDashboard() {
    if (_isLoadingDashboard) return;
    _loadDashboard();
  }

  String _normalizeRole(String role) {
    if (role.isEmpty) return 'COPROPRIETAIRE';

    String normalized = role.trim().toUpperCase();
    normalized = normalized.replaceAll('-', ' ').replaceAll('_', ' ');
    normalized = normalized.replaceAll('É', 'E');
    normalized = normalized.replaceAll('È', 'E');
    normalized = normalized.replaceAll('Ê', 'E');

    if (normalized == 'ADMINISTRATEUR') return 'ADMIN';
    if (normalized == 'SECRETAIRE' || normalized == 'SECRETAIRE GENERAL') return 'SECRETAIRE_GENERAL';
    if (normalized == 'MEMBRE' || normalized == 'MEMBRE SYNDICAT') return 'MEMBRE_SYNDICAT';
    if (normalized == 'PROPRIETAIRE' || normalized == 'PROPRIÉTAIRE') return 'COPROPRIETAIRE';
    if (normalized == 'PRÉSIDENT') return 'PRESIDENT';
    if (normalized == 'TRÉSORIER') return 'TRESORIER';
    if (normalized == 'COPROPRIÉTAIRE') return 'COPROPRIETAIRE';
    if (normalized == 'COPROPRIETAIRE') return 'COPROPRIETAIRE';
    if (normalized == 'LOCATAIRE') return 'LOCATAIRE';

    return 'COPROPRIETAIRE';
  }

  Future<void> _loadDashboard() async {
    if (!mounted || _isLoadingDashboard) return;

    setState(() {
      _isLoading = true;
      _error = null;
      _isLoadingDashboard = true;
    });

    try {
      final user = _authService.currentUser;

      if (!mounted) return;

      if (user == null) {
        if (mounted) {
          Navigator.pushReplacementNamed(context, '/login');
        }
        return;
      }

      // Récupérer l'utilisateur depuis Firestore
      final userModel = await _firestoreService.getUser(user.uid);

      if (!mounted) return;

      final role = userModel?.selectedRole?.trim() ?? 'COPROPRIETAIRE';
      final normalizedRole = _normalizeRole(role);
      _lastRole = role;

      // Mettre à jour le UserProvider
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      await userProvider.refresh();

      debugPrint('🟢 DashboardRouterPage - Rôle original: "$role"');
      debugPrint('🟢 DashboardRouterPage - Rôle normalisé: "$normalizedRole"');

      // Sélection du dashboard
      Widget dashboard;

      final isAdmin = normalizedRole == 'ADMIN' ||
          normalizedRole == 'PRESIDENT' ||
          normalizedRole == 'TRESORIER' ||
          normalizedRole == 'SECRETAIRE_GENERAL';

      if (isAdmin) {
        dashboard = const AdminHomePage();
        debugPrint('🟢 Redirection vers AdminHomePage');
      } else {
        dashboard = const CoproDashboardPage();
        debugPrint('🟢 Redirection vers CoproDashboardPage');
      }

      if (mounted) {
        setState(() {
          _currentDashboard = dashboard;
          _isLoading = false;
          _isLoadingDashboard = false;
        });
      }
    } catch (e) {
      debugPrint('❌ DashboardRouterPage error: $e');
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
          _isLoadingDashboard = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Chargement de votre espace...'),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(
                'Erreur: $_error',
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadDashboard,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Réessayer'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () async {
                  await _authService.signOut();
                  if (mounted) {
                    Navigator.pushReplacementNamed(context, '/login');
                  }
                },
                child: const Text('Se déconnecter'),
              ),
            ],
          ),
        ),
      );
    }

    if (_currentDashboard == null) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Chargement...'),
            ],
          ),
        ),
      );
    }

    return _currentDashboard!;
  }
}