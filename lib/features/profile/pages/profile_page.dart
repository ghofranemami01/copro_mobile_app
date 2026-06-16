import 'package:copro_mobile_app/features/settings/pages/change_password_page.dart';
import 'package:copro_mobile_app/features/profile/pages/profile_edit_page.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:copro_mobile_app/data/models/user_model.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/app_drawer.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage>
    with TickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final _authService = AuthService();
  final _firestoreService = FirestoreService();

  UserModel? _userModel;
  bool _isLoading = true;
  bool _hasError = false;
  String? _errorMessage;
  int _imageKey = 0;

  // Animation controllers
  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );

    _loadUserData();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final user = _authService.currentUser;

      if (user != null) {
        final userModel = await _firestoreService.getUser(user.uid);

        if (mounted) {
          imageCache.clear();
          imageCache.clearLiveImages();
          _imageKey++;

          setState(() {
            _userModel = userModel;
            _isLoading = false;
          });

          _fadeController.forward();
        }
      } else {
        setState(() {
          _errorMessage = 'Utilisateur non connecté';
          _isLoading = false;
          _hasError = true;
        });
      }
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        await _loadUserDataFromAuth();
      } else {
        setState(() {
          _errorMessage = 'Erreur: ${e.message}';
          _isLoading = false;
          _hasError = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Erreur de chargement: $e';
          _isLoading = false;
          _hasError = true;
        });
      }
    }
  }

  Future<void> _loadUserDataFromAuth() async {
    try {
      final user = _authService.currentUser;
      if (user != null) {
        final userModel = UserModel(
          uid: user.uid,
          email: user.email ?? '',
          fullName: user.displayName,
          photoUrl: user.photoURL,
          roles: ['Utilisateur'],
          selectedRole: 'Utilisateur',
          residence: '',
          phone: '',
          building: '',
          apartmentNumber: '',
          floor: 0,
          hasParking: false,
          createdAt: null,
          updatedAt: null,
          lastLogin: null,
          passwordChangedAt: null,
          lastRoleSwitch: null,
          firstLogin: false,
          isActive: true,
          preferences: null,
        );

        if (mounted) {
          setState(() {
            _userModel = userModel;
            _isLoading = false;
          });
          _showSnackBar('Affichage limité - certaines données non disponibles',
              AppColors.warning);
        }
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Erreur de chargement: $e';
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Non renseigné';
    const months = [
      'Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Juin', 'Juil', 'Aoû', 'Sep', 'Oct', 'Nov', 'Déc'
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _getLocation() {
    if (_userModel == null) return 'Non renseigné';

    final parts = <String>[];
    if (_userModel!.building != null && _userModel!.building!.isNotEmpty) {
      parts.add(_userModel!.building!);
    }
    if (_userModel!.apartmentNumber != null &&
        _userModel!.apartmentNumber!.isNotEmpty) {
      parts.add('Appt ${_userModel!.apartmentNumber}');
    }
    return parts.isEmpty ? 'Non renseigné' : parts.join(' • ');
  }

  String _getInitial() {
    if (_userModel?.fullName?.isNotEmpty == true) {
      return _userModel!.fullName![0].toUpperCase();
    } else if (_userModel?.email.isNotEmpty == true) {
      return _userModel!.email[0].toUpperCase();
    }
    return '?';
  }

  Future<void> _navigateToEdit() async {
    if (_userModel == null) return;

    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => ProfileEditPage(userModel: _userModel!),
      ),
    );

    if (result == true) {
      await _loadUserData();
    }
  }

  void _navigateToChangePassword() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ChangePasswordPage(),
      ),
    );
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Déconnexion', style: TextStyle(fontSize: 16)),
        content: const Text('Voulez-vous vous déconnecter ?', style: TextStyle(fontSize: 13)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler', style: TextStyle(fontSize: 13))),
          ElevatedButton(
            onPressed: () async {
              await _authService.signOut();
              if (mounted) Navigator.pushReplacementNamed(context, '/login');
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            child: const Text('Déconnexion', style: TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 600;

    if (_isLoading) {
      return const LoadingScreen(message: 'Chargement du profil...');
    }

    if (_hasError || _userModel == null) {
      return ErrorScreen(
        message: _errorMessage ?? 'Erreur de chargement du profil',
        onRetry: _loadUserData,
      );
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        title: 'Mon Profil',
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              icon: const Icon(Icons.edit_outlined, color: Colors.white),
              onPressed: _navigateToEdit,
              tooltip: 'Modifier le profil',
            ),
          ),
        ],
      ),
      drawer: AppDrawer(
        userName: _userModel!.fullName ?? '',
        userEmail: _userModel!.email,
        userRole: _userModel!.selectedRole,
        userPhotoUrl: _userModel!.photoUrl,
        onLogout: _showLogoutDialog,
        adminMode: false,
        asDrawer: true,
        travauxUrgents: 0,
        travauxCritiques: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _loadUserData,
        color: AppColors.primaryDark,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildProfileCard(),
                      const SizedBox(height: 12),
                      _buildQuickStats(),
                      const SizedBox(height: 12),
                      _buildResidenceSection(),
                      const SizedBox(height: 12),
                      _buildPasswordChangeCard(),
                      const SizedBox(height: 12),
                      _buildLogoutButton(),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildProfileCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryDark, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withOpacity(0.15),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Stack(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: _buildCompactAvatar(),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check,
                    color: Colors.white,
                    size: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _userModel!.fullName ?? 'Nom non défini',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  _userModel!.email,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withOpacity(0.8),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _getRoleIcon(_userModel!.selectedRole),
                            color: Colors.white,
                            size: 8,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            _userModel!.selectedRole,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Row(
                        children: [
                          Icon(
                            Icons.location_on,
                            size: 10,
                            color: Colors.white.withOpacity(0.5),
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            child: Text(
                              _getLocation(),
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.5),
                                fontSize: 9,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactAvatar() {
    final hasPhoto = _userModel?.photoUrl?.isNotEmpty == true;

    if (!hasPhoto) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.2),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Text(
            _getInitial(),
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
      );
    }

    return ClipOval(
      child: Image.network(
        _userModel!.photoUrl!,
        key: ValueKey('avatar_$_imageKey'),
        fit: BoxFit.cover,
        width: 60,
        height: 60,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Center(
            child: CircularProgressIndicator(
              strokeWidth: 2,
              value: loadingProgress.expectedTotalBytes != null
                  ? loadingProgress.cumulativeBytesLoaded /
                  loadingProgress.expectedTotalBytes!
                  : null,
              color: Colors.white,
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          return Container(
            color: Colors.white.withOpacity(0.2),
            child: Center(
              child: Text(
                _getInitial(),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuickStats() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem(Icons.email, _userModel!.email),
          _buildStatItem(Icons.phone, _userModel!.phone ?? 'Non renseigné'),
          _buildStatItem(
              Icons.calendar_today, _formatDate(_userModel!.createdAt)),
        ],
      ),
    );
  }

  Widget _buildStatItem(IconData icon, String value) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.primaryDark.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: AppColors.primaryDark, size: 16),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildResidenceSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.accentBlue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.apartment_outlined,
                    color: AppColors.accentBlue, size: 16),
              ),
              const SizedBox(width: 8),
              const Text(
                'Résidence',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildInfoTile(Icons.apartment, 'Résidence', _userModel!.residence),
          _buildInfoTile(Icons.business, 'Bâtiment',
              _userModel!.building ?? 'Non renseigné'),
          _buildInfoTile(
            Icons.home,
            'Appartement',
            _userModel!.apartmentNumber?.isNotEmpty == true
                ? _userModel!.apartmentNumber!
                : 'Non renseigné',
          ),
          _buildInfoTile(
            Icons.stairs,
            'Étage',
            _userModel!.floor > 0 ? '${_userModel!.floor}' : 'Non renseigné',
          ),
          _buildInfoTile(
            Icons.local_parking,
            'Parking',
            _userModel!.hasParking ? 'Oui' : 'Non',
            valueColor: _userModel!.hasParking ? Colors.green : Colors.red,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTile(IconData icon, String label, String value,
      {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: valueColor ?? AppColors.textPrimary,
              ),
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordChangeCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: _navigateToChangePassword,
        borderRadius: BorderRadius.circular(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.warning.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.lock_outline,
                color: AppColors.warning,
                size: 16,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Changer le mot de passe',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Mettez à jour votre mot de passe',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.warning.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_forward,
                color: AppColors.warning,
                size: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoutButton() {
    return Container(
      width: double.infinity,
      height: 44,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error.withOpacity(0.3)),
      ),
      child: TextButton(
        onPressed: _showLogoutDialog,
        style: TextButton.styleFrom(
          foregroundColor: AppColors.error,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.logout, size: 18),
            SizedBox(width: 6),
            Text(
              'Se déconnecter',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getRoleIcon(String role) {
    final normalized = role.toLowerCase();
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
}