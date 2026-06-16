import 'package:copro_mobile_app/core/router/route_guards.dart';
import 'package:flutter/material.dart';
import 'package:copro_mobile_app/features/documents/pages/document_detail_page.dart';

import '../../features/appartements/pages/appartements_page.dart';
import '../../features/auth/pages/login_page.dart';
import '../../features/auth/pages/splash_screen.dart';
import '../../features/batiments/pages/batiments_Page.dart';
import '../../features/budget/pages/budget_page.dart';
import '../../features/charges/pages/charge_repartition_page.dart';
import '../../features/charges/pages/charges_page.dart';
import '../../features/dashboard/pages/admin_dashboard_page.dart';
import '../../features/dashboard/pages/dashboard_router_page.dart';
import '../../features/depenses/pages/depenses_page.dart';
import '../../features/dettes/pages/dettes_page.dart';
import '../../features/documents/pages/documents_page.dart';
import '../../features/documents/providers/document_service.dart';
import '../../features/notifications/pages/notifications_page.dart';
import '../../features/paiements/pages/paiements_page.dart';
import '../../features/parkings/pages/parkings_page.dart';
import '../../features/profile/pages/profile_page.dart';
import '../../features/rapports/pages/rapports_page.dart';
import '../../features/residences/pages/residences_page.dart';
import '../../features/reunions/pages/reunion_detail_page.dart';
import '../../features/reunions/pages/reunions_page.dart';
import '../../features/settings/pages/about_page.dart';
import '../../features/settings/pages/settings_page.dart';
import '../../features/travaux/pages/travaux_page.dart';
import '../../features/utilisateurs/pages/utilisateurs_page.dart';
import '../../features/votes/pages/vote_history_page.dart';
import '../../features/votes/pages/vote_session_page.dart';
import '../services/auth_service.dart';

// ... (garde les imports existants)

class AppRouter {
  static const String initialRoute = '/';

  static const List<String> _adminRoles = ['Admin', 'Administrateur'];
  static const List<String> _gestionRoles = [
    'Admin', 'Administrateur', 'Syndic', 'Tresorier', 'President'
  ];
  static const List<String> _allPortalRoles = [
    'Admin', 'Administrateur', 'Syndic', 'Tresorier', 'President',
    'Proprietaire', 'Locataire', 'Coproprietaire', 'Resident',
  ];
  static const List<String> _memberReadRoles = [..._allPortalRoles, 'MEMBRE'];

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final routeName = settings.name ?? '';

    // ✅ Route pour /documents/{id}
    final documentDetailMatch = RegExp(r'^/documents/([^/]+)$').firstMatch(routeName);
    if (documentDetailMatch != null) {
      final documentId = documentDetailMatch.group(1);
      if (documentId != null && documentId.isNotEmpty) {
        return _materialRoute(
          AuthGuard(
            child: FutureBuilder(
              future: DocumentService().getDocumentById(documentId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Scaffold(body: Center(child: CircularProgressIndicator()));
                }
                if (snapshot.hasError || snapshot.data == null) {
                  return const Scaffold(body: Center(child: Text('Document non trouvé')));
                }
                return DocumentDetailPage(document: snapshot.data!);
              },
            ),
          ),
          settings,
        );
      }
    }

    // ✅ Route pour /reunions/:reunionId/vote/:sessionId
    final voteFromReunionMatch = RegExp(r'^/reunions/([^/]+)/vote/([^/]+)$').firstMatch(routeName);
    if (voteFromReunionMatch != null) {
      final sessionId = voteFromReunionMatch.group(2);
      if (sessionId != null && sessionId.isNotEmpty) {
        return _materialRoute(
          AuthGuard(child: VoteSessionPage(sessionId: sessionId)),
          settings,
        );
      }
    }

    // ✅ Route pour /votes/session/:sessionId
    final voteSessionMatch = RegExp(r'^/votes/session/([^/]+)$').firstMatch(routeName);
    if (voteSessionMatch != null) {
      final sessionId = voteSessionMatch.group(1);
      if (sessionId != null && sessionId.isNotEmpty) {
        return _materialRoute(
          AuthGuard(child: VoteSessionPage(sessionId: sessionId)),
          settings,
        );
      }
    }

    // ✅ Route pour /reunions/:reunionId/votes
    final reunionVotesMatch = RegExp(r'^/reunions/([^/]+)/votes$').firstMatch(routeName);
    if (reunionVotesMatch != null) {
      return _materialRoute(
        const AuthGuard(child: VoteHistoryPage()),
        settings,
      );
    }

    // ✅ Route pour /reunions/:reunionId
    final reunionDetailsMatch = RegExp(r'^/reunions/([^/]+)$').firstMatch(routeName);
    if (reunionDetailsMatch != null) {
      final reunionId = reunionDetailsMatch.group(1);
      if (reunionId != null && reunionId.isNotEmpty) {
        return _materialRoute(
          RoleRouteGuard(
            allowedRoles: _memberReadRoles,
            child: ReunionDetailPage(reunionId: reunionId),
          ),
          settings,
        );
      }
    }

    // ✅ Route pour /dettes/:detteId (détail)
    final detteDetailMatch = RegExp(r'^/dettes/([^/]+)$').firstMatch(routeName);
    if (detteDetailMatch != null) {
      final detteId = detteDetailMatch.group(1);
      if (detteId != null && detteId.isNotEmpty) {
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _memberReadRoles,
            child: DettesPage(), // À remplacer par DetteDetailPage si existant
          ),
          settings,
        );
      }
    }

    switch (routeName) {
      case '/':
        return _materialRoute(const SplashScreen(), settings);
      case '/login':
        return _materialRoute(const LoginPage(), settings);
      case '/home':
      case '/dashboard':
        return _materialRoute(
          const AuthGuard(child: DashboardRouterPage()),
          settings,
        );
      case '/admin':
      case '/admin/dashboard':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _adminRoles,
            child: AdminHomePage(),
          ),
          settings,
        );

      case '/residences':
      case '/admin/residences':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _memberReadRoles,
            child: ResidencesPage(),
          ),
          settings,
        );
      case '/appartements':
      case '/admin/appartements':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _memberReadRoles,
            child: AppartementsPage(),
          ),
          settings,
        );
      case '/batiments':
      case '/admin/batiments':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _memberReadRoles,
            child: BatimentsPage(),
          ),
          settings,
        );
      case '/parkings':
      case '/admin/parkings':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _memberReadRoles,
            child: ParkingsPage(),
          ),
          settings,
        );
      case '/utilisateurs':
      case '/admin/utilisateurs':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _adminRoles,
            child: UsersPage(),
          ),
          settings,
        );

      case '/paiements':
      case '/admin/paiements':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _memberReadRoles,
            child: PaiementsPage(),
          ),
          settings,
        );

    // ✅ Route pour l'historique des paiements (corrigée)
      case '/paiements/historique':
      case '/admin/paiements/historique':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _memberReadRoles,
            child: PaiementsPage(),
          ),
          settings,
        );

      case '/depenses':
      case '/admin/depenses':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: ['Admin', 'Administrateur', 'Syndic', 'Tresorier'],
            child: DepensesPage(),
          ),
          settings,
        );
      case '/charges':
      case '/admin/charges':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _gestionRoles,
            child: ChargesPage(),
          ),
          settings,
        );

    // ✅ Route pour la répartition des charges (corrigée)
      case '/charges/repartition':
      case '/admin/charges/repartition':
        final chargeId = settings.arguments as String? ?? '';
        return _materialRoute(
          RoleRouteGuard(
            allowedRoles: _gestionRoles,
            child: ChargeRepartitionPage(chargeId: chargeId),
          ),
          settings,
        );

      case '/budget':
      case '/admin/budget':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _memberReadRoles,
            child: BudgetPage(),
          ),
          settings,
        );

      case '/dette':
      case '/admin/dette':
      case '/dettes':
      case '/admin/dettes':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _memberReadRoles,
            child: DettesPage(),
          ),
          settings,
        );

      case '/documents':
      case '/admin/documents':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _memberReadRoles,
            child: DocumentsPage(),
          ),
          settings,
        );

      case '/travaux':
      case '/admin/travaux':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _memberReadRoles,
            child: TravauxPage(),
          ),
          settings,
        );

      case '/reunions':
      case '/admin/reunions':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _memberReadRoles,
            child: ReunionsPage(),
          ),
          settings,
        );

      case '/votes':
      case '/admin/votes':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _memberReadRoles,
            child: VoteHistoryPage(),
          ),
          settings,
        );

      case '/rapports':
      case '/admin/rapports':
        return _materialRoute(
          const RoleRouteGuard(
            allowedRoles: _gestionRoles,
            child: RapportsPage(),
          ),
          settings,
        );

      case '/profile':
      case '/admin/profile':
        return _materialRoute(
          const AuthGuard(child: ProfilePage()),
          settings,
        );
      case '/settings':
      case '/admin/settings':
        return _materialRoute(
          const AuthGuard(child: SettingsPage()),
          settings,
        );
      case '/notification':
      case '/notifications':
        final userId = AuthService().currentUser?.uid ?? '';
        return _materialRoute(
          AuthGuard(
            child: NotificationsPage(userId: userId),
          ),
          settings,
        );
      case '/about':
      case '/admin/about':
        return _materialRoute(
          const AuthGuard(child: AboutPage()),
          settings,
        );

      default:
        return onUnknownRoute(settings);
    }
  }

  static Route<dynamic> onUnknownRoute(RouteSettings settings) {
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('Page introuvable')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.travel_explore_outlined, size: 56),
                const SizedBox(height: 12),
                Text(
                  'Route inconnue: ${settings.name}',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () =>
                      Navigator.of(context).pushReplacementNamed('/home'),
                  child: const Text('Retour à l\'accueil'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static MaterialPageRoute<dynamic> _materialRoute(
      Widget child, RouteSettings settings) {
    return MaterialPageRoute<dynamic>(
      settings: settings,
      builder: (_) => child,
    );
  }
}