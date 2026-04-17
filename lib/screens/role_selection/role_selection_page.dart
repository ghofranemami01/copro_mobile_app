import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../home/admin_home_page.dart';
import '../home/home_page.dart';

class RoleSelectionPage extends StatefulWidget {
  final User user;
  final List<String> availableRoles;
  final String? selectedRole;

  const RoleSelectionPage({
    super.key,
    required this.user,
    required this.availableRoles,
    this.selectedRole,
  });

  @override
  State<RoleSelectionPage> createState() => _RoleSelectionPageState();
}

class _RoleSelectionPageState extends State<RoleSelectionPage>
    with SingleTickerProviderStateMixin {
  String? _selectedRole;
  bool _isLoading = false;
  late AnimationController _animationController;
  bool _isDataLoaded = false;
  bool _hasError = false;

  // Données utilisateur
  late final User _user;
  late final List<String> _roles;

  // Informations complètes
  String _fullName = '';
  String _email = '';
  String _phone = '';
  String _status = '';
  String _residence = '';
  String _building = '';
  String _apartment = '';
  int _floor = 0;
  bool _hasParking = false;

  // Contrôleur pour le menu
  final GlobalKey _menuKey = GlobalKey();

  // Palette de couleurs professionnelle
  static const Color primaryDark = Color(0xFF0D1B3E); // Bleu nuit
  static const Color primaryMedium = Color(0xFF1A2C5E); // Bleu profond
  static const Color primaryLight = Color(0xFF2A3F7A); // Bleu moyen
  static const Color accentBlue = Color(0xFF3F5E9C); // Bleu clair
  static const Color softBlue = Color(0xFF5A7BBF); // Bleu doux

  static const Color backgroundColor = Color(0xFFF8F9FC); // Blanc cassé
  static const Color surfaceColor = Colors.white;
  static const Color textPrimary = Color(0xFF1E293B); // Gris anthracite
  static const Color textSecondary = Color(0xFF64748B); // Gris moyen
  static const Color dividerColor = Color(0xFFE2E8F0); // Gris très clair

  // Couleurs pour les rôles
  static const Color roleAdmin = Color(0xFF0D1B3E);
  static const Color roleCoproprietaire = Color(0xFF1A2C5E);
  static const Color roleLocataire = Color(0xFF2A3F7A);
  static const Color roleTresorier = Color(0xFF3F5E9C);
  static const Color rolePresident = Color(0xFF5A7BBF);
  static const Color roleGardien = Color(0xFF7C9AD9);

  @override
  void initState() {
    super.initState();
    _user = widget.user;
    _roles = widget.availableRoles;
    _email = _user.email ?? 'Email non disponible';
    _selectedRole = null;

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();

    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_user.uid)
          .get();

      if (doc.exists) {
        final data = doc.data()!;
        setState(() {
          _fullName = data['fullname'] ?? data['name'] ?? _email.split('@').first;
          _phone = data['phone'] ?? '';
          _status = data['status'] ?? 'Actif';
          _residence = data['residence'] ?? 'Non défini';
          _building = data['batiment'] ?? '';
          _apartment = data['lot'] ?? '';
          _floor = data['etage'] ?? 0;
          _hasParking = data['hasParking'] ?? false;
          _isDataLoaded = true;
        });
      }
    } catch (e) {
      setState(() {
        _hasError = true;
        _isDataLoaded = true;
      });
    }
  }

  String _getLocation() {
    if (_building.isEmpty && _apartment.isEmpty) return 'Non renseigné';
    final parts = <String>[];
    if (_building.isNotEmpty) parts.add(_building);
    if (_apartment.isNotEmpty) parts.add('Appt $_apartment');
    return parts.join(' • ');
  }

  String _getDetails() {
    final details = <String>[];
    if (_floor > 0) details.add('Étage $_floor');
    if (_hasParking) details.add('Parking');
    return details.isNotEmpty ? details.join(' • ') : 'Non renseigné';
  }

  Color _getRoleColor(String role) {
    switch (role) {
      case 'ADMIN': return roleAdmin;
      case 'COPROPRIETAIRE': return roleCoproprietaire;
      case 'LOCATAIRE': return roleLocataire;
      case 'TRESORIER': return roleTresorier;
      case 'PRESIDENT': return rolePresident;
      case 'GARDIEN': return roleGardien;
      default: return primaryMedium;
    }
  }

  IconData _getRoleIcon(String role) {
    switch (role) {
      case 'ADMIN': return Icons.admin_panel_settings;
      case 'COPROPRIETAIRE': return Icons.home;
      case 'LOCATAIRE': return Icons.key;
      case 'TRESORIER': return Icons.account_balance_wallet;
      case 'PRESIDENT': return Icons.star;
      case 'GARDIEN': return Icons.security;
      default: return Icons.person;
    }
  }

  String _getRoleDescription(String role) {
    switch (role) {
      case 'ADMIN': return 'Administration complète du système';
      case 'COPROPRIETAIRE': return 'Gestion de votre bien et suivi des charges';
      case 'LOCATAIRE': return 'Accès à votre espace locataire';
      case 'TRESORIER': return 'Gestion financière et suivi des paiements';
      case 'PRESIDENT': return 'Supervision et coordination du syndicat';
      case 'GARDIEN': return 'Gestion des accès et interventions';
      default: return role;
    }
  }

  Future<void> _confirmAndNavigate() async {
    if (_selectedRole == null) return;

    setState(() => _isLoading = true);

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_user.uid)
          .update({
        'selectedRole': _selectedRole,
        'lastRoleSwitch': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => _selectedRole == 'ADMIN'
                ? const AdminHomePage()
                :  HomePage(),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }



  Widget _buildMenuItemRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size screenSize = MediaQuery.of(context).size;
    final double horizontalPadding = screenSize.width * 0.04;

    if (!_isDataLoaded) {
      return _buildLoadingScreen();
    }

    if (_hasError) {
      return _buildErrorScreen();
    }

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        elevation: 0,
        toolbarHeight: 56,
        backgroundColor: Colors.transparent,
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [primaryDark, primaryLight],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        title: const Text(
          'SyndiPRO',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Colors.white,
            letterSpacing: 0.5,
          ),
        ),
        centerTitle: true,

      ),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: Column(
            children: [
              SizedBox(height: screenSize.height * 0.02),

              // Titre
              FadeTransition(
                opacity: _animationController,
                child: const Text(
                  'Choisissez votre rôle',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
              ),

              SizedBox(height: screenSize.height * 0.01),

              // Description
              FadeTransition(
                opacity: _animationController,
                child: Text(
                  'Vous avez accès à ${_roles.length} profils',
                  style: TextStyle(
                    fontSize: 14,
                    color: textSecondary,
                  ),
                ),
              ),

              SizedBox(height: screenSize.height * 0.03),

              // Liste des rôles en cards
              Expanded(
                child: ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  itemCount: _roles.length,
                  itemBuilder: (context, index) {
                    final role = _roles[index];
                    final color = _getRoleColor(role);
                    final isSelected = _selectedRole == role;

                    return FadeTransition(
                      opacity: _animationController,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: GestureDetector(
                          onTap: () {
                            setState(() => _selectedRole = role);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeInOut,
                            decoration: BoxDecoration(
                              color: isSelected ? color.withOpacity(0.05) : surfaceColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isSelected ? color : dividerColor,
                                width: isSelected ? 2 : 1,
                              ),
                              boxShadow: isSelected
                                  ? [
                                BoxShadow(
                                  color: color.withOpacity(0.15),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                                  : [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.02),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Stack(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    children: [
                                      // Icône avec fond coloré
                                      Container(
                                        width: 56,
                                        height: 56,
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [color, color.withOpacity(0.8)],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          ),
                                          borderRadius: BorderRadius.circular(14),
                                          boxShadow: [
                                            BoxShadow(
                                              color: color.withOpacity(0.3),
                                              blurRadius: 8,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: Icon(
                                          _getRoleIcon(role),
                                          color: Colors.white,
                                          size: 28,
                                        ),
                                      ),

                                      const SizedBox(width: 16),

                                      // Informations du rôle
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              role,
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                                color: isSelected ? color : textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _getRoleDescription(role),
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: textSecondary,
                                                height: 1.3,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),

                                      // Indicateur de sélection
                                      if (isSelected)
                                        Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: BoxDecoration(
                                            color: color,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.check,
                                            color: Colors.white,
                                            size: 16,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Bouton de confirmation
              FadeTransition(
                opacity: _animationController,
                child: Container(
                  width: double.infinity,
                  height: 52,
                  margin: EdgeInsets.only(bottom: screenSize.height * 0.02),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: _selectedRole != null
                        ? LinearGradient(
                      colors: [
                        _getRoleColor(_selectedRole!),
                        _getRoleColor(_selectedRole!).withOpacity(0.8),
                      ],
                    )
                        : LinearGradient(
                      colors: [
                        primaryLight.withOpacity(0.5),
                        primaryMedium.withOpacity(0.5),
                      ],
                    ),
                    boxShadow: _selectedRole != null
                        ? [
                      BoxShadow(
                        color: _getRoleColor(_selectedRole!).withOpacity(0.2),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ]
                        : null,
                  ),
                  child: ElevatedButton(
                    onPressed: _isLoading || _selectedRole == null
                        ? null
                        : _confirmAndNavigate,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                        : Text(
                      _selectedRole == null
                          ? 'Sélectionner un rôle'
                          : 'Confirmer',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),


              SizedBox(height: screenSize.height * 0.01),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingScreen() {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(primaryMedium),
            ),
            const SizedBox(height: 16),
            Text(
              'Chargement...',
              style: TextStyle(color: textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorScreen() {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: 48,
                color: Colors.red.shade300,
              ),
              const SizedBox(height: 16),
              const Text(
                'Une erreur est survenue',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Impossible de charger vos informations',
                style: TextStyle(color: textSecondary),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _isDataLoaded = false;
                    _loadUserData();
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryMedium,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}