// lib/shared/widgets/app_drawer.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/permissions/role_permissions.dart' hide AppColors, AppStrings;
import '../../core/services/auth_service.dart';
import '../../core/providers/user_provider.dart';

class AppDrawer extends StatefulWidget {
  final String userName;
  final String userEmail;
  final String userRole;
  final String? userPhotoUrl;
  final VoidCallback onLogout;
  final bool adminMode;
  final bool asDrawer;
  final int travauxUrgents;
  final int travauxCritiques;

  const AppDrawer({
    super.key,
    required this.userName,
    required this.userEmail,
    required this.userRole,
    required this.onLogout,
    this.userPhotoUrl,
    this.adminMode = false,
    this.asDrawer = true,
    this.travauxUrgents = 0,
    this.travauxCritiques = 0,
  });

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  final AuthService _authService = AuthService();

  // Role management
  List<String> _availableRoles = [];
  String? _currentRole;
  bool _isSwitchingRole = false;

  @override
  void initState() {
    super.initState();
    _loadUserRoles();
  }

  // ==================== GESTION DES RÔLES ====================

  Future<void> _loadUserRoles() async {
    final user = _authService.currentUser;
    if (user == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (doc.exists) {
        final data = doc.data()!;
        final roles = _extractRoles(data);
        setState(() {
          _availableRoles = roles;
          _currentRole = data['selectedRole'] ??
              (roles.isNotEmpty ? roles.first : null);
        });
      }
    } catch (e) {
      debugPrint('Erreur chargement des rôles: $e');
    }
  }

  List<String> _extractRoles(Map<String, dynamic> data) {
    // Vérifier d'abord le nouveau format (liste de rôles)
    if (data['roles'] != null && data['roles'] is List) {
      return List<String>.from(data['roles'].map((r) => r.toString().toUpperCase()));
    }
    if (data['availableRoles'] != null && data['availableRoles'] is List) {
      return List<String>.from(data['availableRoles'].map((r) => r.toString().toUpperCase()));
    }

    // Ancien format (boolean flags)
    final roles = <String>[];
    if (data['isAdmin'] == true) roles.add('ADMIN');
    if (data['isPresident'] == true) roles.add('PRESIDENT');
    if (data['isTresorier'] == true) roles.add('TRESORIER');
    if (data['isSecretaireGeneral'] == true) roles.add('SECRETAIRE_GENERAL');
    if (data['isMembreSyndicat'] == true) roles.add('MEMBRE_SYNDICAT');
    if (data['isCoproprietaire'] == true) roles.add('COPROPRIETAIRE');
    if (data['isLocataire'] == true) roles.add('LOCATAIRE');

    return roles;
  }

  Future<void> _switchRole(String newRole) async {
    if (_currentRole == newRole || _isSwitchingRole) return;
    setState(() => _isSwitchingRole = true);
    try {
      final user = _authService.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({
          'selectedRole': newRole,
          'lastRoleSwitch': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        _showSuccess('Rôle changé : ${_getRoleDisplayName(newRole)}');

        if (mounted) {
          if (widget.asDrawer) Navigator.pop(context);

          // ✅ CORRECTION: Vider complètement l'historique et redémarrer
          Navigator.of(context).pushNamedAndRemoveUntil(
            '/dashboard',
                (route) => false,
          );
        }
      }
    } catch (e) {
      _showError('Erreur lors du changement de rôle: $e');
    } finally {
      if (mounted) setState(() => _isSwitchingRole = false);
    }
  }

  void _showRoleSelectionDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'Changer de rôle',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _availableRoles.length,
                  itemBuilder: (context, index) {
                    final role = _availableRoles[index];
                    final isSelected = _currentRole == role;
                    final roleColor = _getRoleColor(role);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          Navigator.pop(context);
                          _switchRole(role);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? roleColor.withOpacity(0.1)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected
                                  ? roleColor
                                  : Colors.grey.withOpacity(0.2),
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: roleColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  _getRoleIcon(role),
                                  color: roleColor,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _getRoleDisplayName(role),
                                      style: TextStyle(
                                        fontWeight: isSelected
                                            ? FontWeight.bold
                                            : FontWeight.w500,
                                        color: isSelected ? roleColor : null,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _getRoleDescription(role),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.grey[600],
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              if (isSelected)
                                Icon(
                                  Icons.check_circle,
                                  color: roleColor,
                                  size: 18,
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
        ],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red[400],
      ),
    );
  }

  void _showSuccess(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green[400],
      ),
    );
  }

  // ==================== WIDGET RÔLE SWITCH ====================

  Widget _buildRoleSwitchWidget() {
    if (_availableRoles.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _getRoleColor(_currentRole ?? _availableRoles.first),
            _getRoleColor(_currentRole ?? _availableRoles.first)
                .withOpacity(0.7),
          ],
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _getRoleIcon(_currentRole ?? _availableRoles.first),
                color: Colors.white,
                size: 16,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Rôle actuel',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (_isSwitchingRole)
                const SizedBox(
                  height: 12,
                  width: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.5,
                    color: Colors.white,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            _getRoleDisplayName(_currentRole ?? _availableRoles.first),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: _isSwitchingRole ? null : _showRoleSelectionDialog,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.swap_horiz, color: Colors.white, size: 12),
                  SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Changer de rôle',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== MÉTHODES UTILITAIRES POUR LES RÔLES ====================

  String _getRoleDisplayName(String role) {
    final normalized = RolePermissions.normalize(role);
    switch (normalized) {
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

  String _getRoleDescription(String role) {
    final normalized = RolePermissions.normalize(role);
    switch (normalized) {
      case 'admin':
      case 'administrateur':
        return 'Administration complète du système';
      case 'president':
        return 'Supervision et coordination du syndicat';
      case 'tresorier':
        return 'Gestion financière et suivi des paiements';
      case 'secretairegeneral':
      case 'secretaire':
        return 'Rédaction des PV et communication officielle';
      case 'membresyndicat':
      case 'membre':
        return 'Consultation des informations de la copropriété';
      case 'coproprietaire':
      case 'proprietaire':
        return 'Gestion de votre bien et suivi des charges';
      case 'locataire':
        return 'Accès à votre espace locataire';
      default:
        return role;
    }
  }

  Color _getRoleColor(String role) {
    final normalized = RolePermissions.normalize(role);
    switch (normalized) {
      case 'admin':
      case 'administrateur':
        return const Color(0xFF6366F1);
      case 'president':
        return const Color(0xFFF59E0B);
      case 'tresorier':
        return const Color(0xFF10B981);
      case 'secretairegeneral':
      case 'secretaire':
        return const Color(0xFF3B82F6);
      case 'membresyndicat':
      case 'membre':
        return const Color(0xFF8B5CF6);
      case 'coproprietaire':
      case 'proprietaire':
        return const Color(0xFF0891B2);
      case 'locataire':
        return const Color(0xFF6B7280);
      default:
        return AppColors.primaryDark;
    }
  }

  IconData _getRoleIcon(String role) {
    final normalized = RolePermissions.normalize(role);
    switch (normalized) {
      case 'admin':
      case 'administrateur':
        return Icons.admin_panel_settings;
      case 'president':
        return Icons.star;
      case 'tresorier':
        return Icons.account_balance_wallet;
      case 'secretairegeneral':
      case 'secretaire':
        return Icons.description;
      case 'membresyndicat':
      case 'membre':
        return Icons.visibility;
      case 'coproprietaire':
      case 'proprietaire':
        return Icons.home;
      case 'locataire':
        return Icons.key;
      default:
        return Icons.person;
    }
  }

  // ==================== PERMISSIONS ====================

  bool _canManageProperties(String role) {
    final normalized = RolePermissions.normalize(role);
    return const {
      'admin', 'administrateur', 'president', 'coproprietaire', 'proprietaire'
    }.contains(normalized);
  }

  bool _canManageUsers(String role) {
    final normalized = RolePermissions.normalize(role);
    return const {'admin', 'administrateur', 'president'}.contains(normalized);
  }

  bool _canManageFinances(String role) {
    final normalized = RolePermissions.normalize(role);
    return const {
      'admin', 'administrateur', 'president', 'tresorier'
    }.contains(normalized);
  }

  bool _canViewReports(String role) {
    final normalized = RolePermissions.normalize(role);
    return const {
      'admin', 'administrateur', 'president', 'tresorier', 'secretairegeneral', 'coproprietaire'
    }.contains(normalized);
  }

  bool _canSeeMeetings(String role) {
    final normalized = RolePermissions.normalize(role);
    return normalized != 'locataire';
  }

  String _getPaymentLabel(String role) {
    final normalized = RolePermissions.normalize(role);
    return normalized == 'locataire' ? 'Mes paiements' : 'Paiements';
  }

  // ==================== BUILD ====================

  @override
  Widget build(BuildContext context) {
    final userProvider = Provider.of<UserProvider>(context);
    final providerUser = userProvider.isLoading ? null : userProvider.user;

    final effectiveName = widget.userName.isNotEmpty
        ? widget.userName
        : (providerUser?.fullName ?? '');
    final effectiveEmail = widget.userEmail.isNotEmpty
        ? widget.userEmail
        : (providerUser?.email ?? '');
    final effectiveRole = widget.userRole.isNotEmpty
        ? widget.userRole
        : (providerUser?.selectedRole ?? '');
    final effectivePhotoUrl = widget.userPhotoUrl ?? providerUser?.photoUrl;

    final displayName = effectiveName.isNotEmpty
        ? effectiveName
        : effectiveEmail.split('@').first;

    final canManageProperties = _canManageProperties(effectiveRole);
    final canManageUsers = _canManageUsers(effectiveRole);
    final canManageFinances = _canManageFinances(effectiveRole);
    final canViewReports = _canViewReports(effectiveRole);
    final canSeeMeetings = _canSeeMeetings(effectiveRole);
    final paymentLabel = _getPaymentLabel(effectiveRole);

    final drawerContent = Container(
      width: 280,
      color: Colors.white,
      child: Column(
        children: [
          _buildDrawerHeader(displayName, effectivePhotoUrl, effectiveEmail),
          _buildRoleSwitchWidget(),
          const Divider(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 4),
              children: [
                // Section principale - Tableau de bord
                _buildDrawerMenuItem(
                  context,
                  'Tableau de bord',
                  Icons.dashboard_outlined,
                  Icons.dashboard,
                  _route('/dashboard'),
                ),

                // Section GESTION
                if (canManageProperties) ...[
                  const SizedBox(height: 4),
                  _buildSectionTitle('GESTION'),
                  _buildDrawerMenuItem(
                    context,
                    'Résidences',
                    Icons.apartment_outlined,
                    Icons.apartment,
                    _route('/residences'),
                  ),
                  _buildDrawerMenuItem(
                    context,
                    'Bâtiments',
                    Icons.house_outlined,
                    Icons.house,
                    _route('/batiments'),
                  ),
                  _buildDrawerMenuItem(
                    context,
                    'Appartements',
                    Icons.villa_outlined,
                    Icons.villa,
                    _route('/appartements'),
                  ),
                  _buildDrawerMenuItem(
                    context,
                    'Parkings',
                    Icons.local_parking_outlined,
                    Icons.local_parking,
                    _route('/parkings'),
                  ),
                  if (canManageUsers)
                    _buildDrawerMenuItem(
                      context,
                      'Utilisateurs',
                      Icons.people_outline,
                      Icons.people,
                      _route('/utilisateurs'),
                    ),
                  _buildDrawerMenuItem(
                    context,
                    'Travaux',
                    Icons.build_outlined,
                    Icons.build,
                    _route('/travaux'),
                    badge: widget.travauxUrgents > 0
                        ? widget.travauxUrgents.toString()
                        : null,
                    isCritical: widget.travauxCritiques > 0,
                  ),
                ],

                // Section FINANCES
                if (canManageFinances) ...[
                  const SizedBox(height: 4),
                  _buildSectionTitle('FINANCES'),
                  _buildDrawerMenuItem(
                    context,
                    paymentLabel,
                    Icons.payment_outlined,
                    Icons.payment,
                    _route('/paiements'),
                  ),
                  _buildDrawerMenuItem(
                    context,
                    'Cotisations',
                    Icons.receipt_long_outlined,
                    Icons.receipt_long,
                    _route('/charges'),
                  ),
                  _buildDrawerMenuItem(
                    context,
                    'Dettes',
                    Icons.warning_amber_outlined,
                    Icons.warning_amber,
                    _route('/dettes'),
                  ),
                  _buildDrawerMenuItem(
                    context,
                    'Dépenses',
                    Icons.trending_down_outlined,
                    Icons.trending_down,
                    _route('/depenses'),
                  ),
                  _buildDrawerMenuItem(
                    context,
                    'Budget',
                    Icons.account_balance_outlined,
                    Icons.account_balance,
                    _route('/budget'),
                  ),
                  if (canViewReports)
                    _buildDrawerMenuItem(
                      context,
                      'Rapports',
                      Icons.bar_chart_outlined,
                      Icons.bar_chart,
                      _route('/rapports'),
                    ),
                ],

                // Section VIE DE LA RÉSIDENCE
                if (canSeeMeetings) ...[
                  const SizedBox(height: 4),
                  _buildSectionTitle('VIE DE LA RÉSIDENCE'),
                  _buildDrawerMenuItem(
                    context,
                    'Réunions',
                    Icons.groups_outlined,
                    Icons.groups,
                    _route('/reunions'),
                  ),
                  _buildDrawerMenuItem(
                    context,
                    'Votes',
                    Icons.how_to_vote_outlined,
                    Icons.how_to_vote,
                    _route('/votes'),
                  ),
                ],

                // Section DOCUMENTS
                const SizedBox(height: 4),
                _buildSectionTitle('DOCUMENTS'),
                _buildDrawerMenuItem(
                  context,
                  'Documents',
                  Icons.description_outlined,
                  Icons.description,
                  _route('/documents'),
                ),

                // Section CONFIGURATION
                const SizedBox(height: 4),
                _buildSectionTitle('CONFIGURATION'),
                _buildDrawerMenuItem(
                  context,
                  'Paramètres',
                  Icons.settings_outlined,
                  Icons.settings,
                  _route('/settings'),
                ),
                _buildDrawerMenuItem(
                  context,
                  'Mon profil',
                  Icons.person_outline,
                  Icons.person,
                  _route('/profile'),
                ),
                _buildDrawerMenuItem(
                  context,
                  'À propos',
                  Icons.info_outline,
                  Icons.info,
                  _route('/about'),
                ),

                const SizedBox(height: 12),
                _buildDrawerMenuItem(
                  context,
                  'Centre d\'aide',
                  Icons.help_outline,
                  Icons.help,
                  _route('/help'),
                ),

                const SizedBox(height: 12),
                _buildDrawerLogoutItem(context),
              ],
            ),
          ),
          _buildDrawerFooter(),
        ],
      ),
    );

    if (widget.asDrawer) {
      return Drawer(child: drawerContent);
    }
    return drawerContent;
  }

  // ==================== HEADER ====================

  Widget _buildDrawerHeader(
      String displayName,
      String? photoUrl,
      String email,
      ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 48, 16, 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0D1B3E), Color(0xFF1A2C5E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          _buildAvatar(48, displayName, photoUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  email,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.8),
                    fontSize: 11,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar(double size, String displayName, String? photoUrl) {
    if (photoUrl != null && photoUrl.isNotEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: ClipOval(
          child: Image.network(
            photoUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildInitialsAvatar(size, displayName),
          ),
        ),
      );
    }
    return _buildInitialsAvatar(size, displayName);
  }

  Widget _buildInitialsAvatar(double size, String displayName) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Center(
        child: Text(
          displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U',
          style: const TextStyle(
            color: Color(0xFF0D1B3E),
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  // ==================== SECTION TITRE ====================

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  // ==================== MENU ITEM ====================

  Widget _buildDrawerMenuItem(
      BuildContext context,
      String label,
      IconData icon,
      IconData activeIcon,
      String route, {
        String? badge,
        bool isCritical = false,
      }) {
    final currentRoute = ModalRoute.of(context)?.settings.name ?? '';
    final isSelected = currentRoute.contains(route.replaceFirst('/admin', ''));

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: isSelected
            ? AppColors.primaryDark.withOpacity(0.08)
            : null,
        borderRadius: BorderRadius.circular(10),
      ),
      child: ListTile(
        dense: true,
        visualDensity: const VisualDensity(horizontal: 0, vertical: -2),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: Icon(
          isSelected ? activeIcon : icon,
          color: isSelected ? AppColors.primaryDark : AppColors.textSecondary,
          size: 20,
        ),
        title: Text(
          label,
          style: TextStyle(
            color: isSelected ? AppColors.primaryDark : AppColors.textPrimary,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            fontSize: 13,
          ),
        ),
        trailing: badge != null
            ? Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: isCritical
                ? Colors.red
                : AppColors.primaryDark.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            badge,
            style: TextStyle(
              color: isCritical ? Colors.white : AppColors.primaryDark,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        )
            : null,
        onTap: () {
          if (widget.asDrawer) Navigator.pop(context);
          Navigator.pushNamed(context, route);
        },
      ),
    );
  }

  Widget _buildDrawerLogoutItem(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppColors.error.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.logout, color: AppColors.error, size: 18),
        ),
        title: const Text(
          'Déconnexion',
          style: TextStyle(
            color: AppColors.error,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        onTap: () {
          if (widget.asDrawer) Navigator.pop(context);
          widget.onLogout();
        },
      ),
    );
  }

  // ==================== FOOTER ====================

  Widget _buildDrawerFooter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.divider.withOpacity(0.5)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Version ${AppStrings.version}',
            style: TextStyle(
              color: AppColors.textSecondary.withOpacity(0.6),
              fontSize: 10,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.success.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'PROD',
              style: TextStyle(
                color: AppColors.success,
                fontSize: 8,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== UTILITAIRES ====================

  String _route(String path) {
    return widget.adminMode ? '/admin$path' : path;
  }
}