import 'package:copro_mobile_app/screens/admin/payments_page.dart';
import 'package:copro_mobile_app/screens/admin/residences_page.dart';
import 'package:copro_mobile_app/screens/admin/users_page.dart';
import 'package:copro_mobile_app/screens/admin/works_page.dart';
import 'package:copro_mobile_app/screens/settings/settings_page.dart';
import 'package:copro_mobile_app/services/auth_service.dart';
import 'package:copro_mobile_app/services/firestore_service.dart';
import 'package:copro_mobile_app/utils/constants.dart';
import 'package:copro_mobile_app/widgets/custom_app_bar.dart';
import 'package:flutter/material.dart';

import '../admin/appartements_page.dart';
import '../admin/batiments_Page.dart';
import '../admin/parkings_page.dart';

class AdminHomePage extends StatefulWidget {
  const AdminHomePage({super.key});

  @override
  State<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends State<AdminHomePage> {
  final _authService = AuthService();
  final _firestoreService = FirestoreService();

  String _userName = 'Administrateur';
  String _userEmail = '';
  String _userRole = 'Administrateur';
  String? _userPhotoUrl;
  int _selectedIndex = 0;
  bool _isLoading = true;

  // Données du dashboard
  int _usersCount = 0;
  int _residencesCount = 0;
  int _batimentsCount = 0;
  int _appartementsCount = 0;


  int _pendingPayments = 0;
  int _worksInProgress = 0;
  double _totalPayments = 0;
  int _unreadNotifications = 0;

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // Titres des pages
  final List<String> _pageTitles = const [
    'SyndiPRO',
    'Utilisateurs',
    'Résidences',
    'Bâtiments',
    'Appartements',
    'Parkings'
    'Paiements',
    'Travaux',
    'Documents',
    'Paramètres',
    'Notifications',
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final user = _authService.currentUser;
    if (user != null) {
      final userModel = await _firestoreService.getUser(user.uid);
      if (userModel != null) {
        setState(() {
          _userName = userModel.fullName ?? 'Administrateur';
          _userEmail = user.email!;
          _userRole = userModel.selectedRole;
          _userPhotoUrl = userModel.photoUrl;
        });
      }

      try {
        _unreadNotifications = await _firestoreService.getUnreadNotificationsCount(user.uid);
      } catch (e) {
        print('Erreur chargement notifications: $e');
      }
    }

    try {
      final users = await _firestoreService.getAllUsers();
      final residences = await _firestoreService.getAllResidences();
      final batiments = await _firestoreService.getAllResidences();
      final appartements = await _firestoreService.getAllResidences();


      final payments = await _firestoreService.getPaymentStats();
      final works = await _firestoreService.getWorkStats();

      setState(() {
        _usersCount = users.length;
        _residencesCount = residences.length;
        _batimentsCount = batiments.length;
        _appartementsCount = appartements.length;

        _pendingPayments = payments['pending'] ?? 0;
        _worksInProgress = works['inProgress'] ?? 0;
        _totalPayments = payments['totalAmount'] ?? 0;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  String _getCurrentTitle() {
    if (_selectedIndex < _pageTitles.length) {
      return _pageTitles[_selectedIndex];
    }
    return 'SyndiPRO';
  }

  void _showNotificationMenu() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                const Text(
                  'Notifications',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                if (_unreadNotifications > 0)
                  TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    child: const Text('Tout marquer comme lu'),
                  ),
              ],
            ),
            const Divider(),
            if (_unreadNotifications == 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Column(
                  children: [
                    Icon(
                      Icons.notifications_none_outlined,
                      size: 60,
                      color: AppColors.textSecondary.withOpacity(0.3),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Aucune notification',
                      style: TextStyle(
                        fontSize: 16,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                itemCount: 3,
                itemBuilder: (context, index) {
                  return ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.primaryDark.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.notifications,
                        color: AppColors.primaryDark,
                        size: 20,
                      ),
                    ),
                    title: const Text('Nouvelle notification'),
                    subtitle: const Text('Il y a 5 minutes'),
                    trailing: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.primaryDark,
                        shape: BoxShape.circle,
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isTablet = screenSize.width > 600;
    final padding = screenSize.width * 0.04;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: CustomAppBar(
          title: 'SyndiPRO',
          centerTitle: true,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(
                color: AppColors.primaryDark,
              ),
              SizedBox(height: screenSize.height * 0.02),
              Text(
                'Chargement...',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: screenSize.width * 0.035,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        title: _getCurrentTitle(),
        centerTitle: true,
        leading: !isTablet
            ? IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        )
            : null,
        actions: [
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined, color: Colors.white),
                onPressed: _showNotificationMenu,
              ),
              if (_unreadNotifications > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: AppColors.error,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Text(
                      _unreadNotifications > 9 ? '9+' : '$_unreadNotifications',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      drawer: !isTablet ? _buildCompactDrawer() : null,
      body: SafeArea(
        child: isTablet
            ? _buildTabletLayout(padding)
            : _buildMobileLayout(padding),
      ),
      bottomNavigationBar: !isTablet
          ? _buildMobileBottomNavBar()
          : null,
    );
  }

  // ==================== DRAWER COMPACT AVEC PHOTO ====================

  Widget _buildCompactDrawer() {
    return Drawer(
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
      ),
      child: Container(
        width: 280,
        color: Colors.white,
        child: Column(
          children: [
            // En-tête avec photo
            _buildCompactDrawerHeader(),

            // Menu compact
            Expanded(
              child: _buildCompactDrawerMenu(),
            ),

            // Pied de page compact
            _buildCompactDrawerFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactDrawerHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 40, 16, 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primaryDark, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          // Avatar avec photo ou initiales
          _buildDrawerAvatar(),
          const SizedBox(width: 12),

          // Infos utilisateur compactes
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _userName,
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
                  _userEmail,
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

          // Badge de rôle compact
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: Colors.amber.shade400.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Admin',
              style: TextStyle(
                color: Colors.amber.shade400,
                fontSize: 9,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Widget pour l'avatar avec photo ou initiales
  Widget _buildDrawerAvatar() {
    if (_userPhotoUrl != null && _userPhotoUrl!.isNotEmpty) {
      return Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 4,
              spreadRadius: 1,
            ),
          ],
        ),
        child: ClipOval(
          child: Image.network(
            _userPhotoUrl!,
            fit: BoxFit.cover,
            width: 48,
            height: 48,
            errorBuilder: (context, error, stackTrace) {
              // En cas d'erreur de chargement, afficher les initiales
              return _buildInitialsAvatar();
            },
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
          ),
        ),
      );
    } else {
      return _buildInitialsAvatar();
    }
  }

  // Avatar avec initiales
  Widget _buildInitialsAvatar() {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Center(
        child: Text(
          _userName.isNotEmpty ? _userName[0].toUpperCase() : 'A',
          style: TextStyle(
            color: AppColors.primaryDark,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildCompactDrawerMenu() {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 4),
      children: [
        // Section Administration
        _buildCompactSection('PRINCIPAL'),
        _buildCompactItem(Icons.dashboard_outlined, Icons.dashboard, 'Dashboard', 0),
        _buildCompactItem(Icons.people_outlined, Icons.people, 'Utilisateurs', 1),
        _buildCompactItem(Icons.apartment_outlined, Icons.apartment, 'Résidences', 2),
        _buildCompactItem(Icons.apartment_outlined, Icons.apartment, 'Bâtiments', 3),
        _buildCompactItem(Icons.apartment_outlined, Icons.apartment, 'Appartements', 4),
        _buildCompactItem(Icons.local_parking_outlined, Icons.local_parking_outlined, 'Parkings', 5),




        const Divider(height: 16, thickness: 0.5, indent: 16, endIndent: 16),

        // Section Finances
        _buildCompactSection('FINANCES'),
        _buildCompactItem(Icons.payment_outlined, Icons.payment, 'Paiements', 6),
        _buildCompactItem(Icons.trending_up_outlined, Icons.trending_up, 'Statistiques', null),

        const Divider(height: 16, thickness: 0.5, indent: 16, endIndent: 16),

        // Section Gestion
        _buildCompactSection('GESTION'),
        _buildCompactItem(Icons.build_outlined, Icons.build, 'Travaux', 7),
        _buildCompactItem(Icons.description_outlined, Icons.description, 'Documents', 8),

        const Divider(height: 16, thickness: 0.5, indent: 16, endIndent: 16),

        // Section Configuration
        _buildCompactSection('CONFIGURATION'),
        _buildCompactItem(Icons.settings_outlined, Icons.settings, 'Paramètres', 9),
        _buildCompactItem(Icons.notifications_outlined, Icons.notifications, 'Notifications', 10),

        const SizedBox(height: 16),

        // Support
        _buildCompactSupportItem(Icons.help_outline, 'Centre d\'aide'),
        _buildCompactSupportItem(Icons.info_outline, 'À propos'),

        const SizedBox(height: 16),

        // Déconnexion
        _buildCompactLogoutItem(),
      ],
    );
  }

  Widget _buildCompactSection(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary.withOpacity(0.7),
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildCompactItem(IconData outlinedIcon, IconData filledIcon, String label, int? index) {
    final isSelected = index != null && _selectedIndex == index;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      decoration: BoxDecoration(
        color: isSelected ? AppColors.primaryDark.withOpacity(0.08) : null,
        borderRadius: BorderRadius.circular(8),
      ),
      child: ListTile(
        dense: true,
        visualDensity: const VisualDensity(horizontal: 0, vertical: -2),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
        leading: Icon(
          isSelected ? filledIcon : outlinedIcon,
          color: isSelected ? AppColors.primaryDark : AppColors.textSecondary,
          size: 18,
        ),
        title: Text(
          label,
          style: TextStyle(
            color: isSelected ? AppColors.primaryDark : AppColors.textPrimary,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            fontSize: 13,
          ),
        ),
        onTap: () {
          Navigator.pop(context);
          if (index != null) {
            setState(() => _selectedIndex = index);
          }
        },
      ),
    );
  }

  Widget _buildCompactSupportItem(IconData icon, String label) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: ListTile(
        dense: true,
        visualDensity: const VisualDensity(horizontal: 0, vertical: -2),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
        leading: Icon(
          icon,
          color: AppColors.textSecondary,
          size: 18,
        ),
        title: Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textPrimary,
          ),
        ),
        trailing: Icon(
          Icons.arrow_forward_ios,
          size: 12,
          color: AppColors.textSecondary.withOpacity(0.5),
        ),
        onTap: () {
          Navigator.pop(context);
        },
      ),
    );
  }

  Widget _buildCompactLogoutItem() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: ListTile(
        dense: true,
        visualDensity: const VisualDensity(horizontal: 0, vertical: -2),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
        leading: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppColors.error.withOpacity(0.1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: const Icon(
            Icons.logout,
            color: AppColors.error,
            size: 16,
          ),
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
          Navigator.pop(context);
          _showLogoutDialog();
        },
      ),
    );
  }

  Widget _buildCompactDrawerFooter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.divider.withOpacity(0.3)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Version 2.0',
            style: TextStyle(
              color: AppColors.textSecondary.withOpacity(0.5),
              fontSize: 10,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 1,
            ),
            decoration: BoxDecoration(
              color: AppColors.success.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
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

  // ==================== AUTRES COMPOSANTS ====================

  Widget _buildTabletLayout(double padding) {
    return Row(
      children: [
        Container(
          width: 220,
          margin: EdgeInsets.all(padding),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.primaryDark, AppColors.primaryLight],
                  ),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(16),
                  ),
                ),
                child: Column(
                  children: [
                    _buildTabletAvatar(),
                    const SizedBox(height: 6),
                    Text(
                      _userName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  children: [
                    _buildSidebarItem(Icons.dashboard_outlined, Icons.dashboard, 'Dashboard', 0),
                    _buildSidebarItem(Icons.people_outline, Icons.people, 'Utilisateurs', 1),
                    _buildSidebarItem(Icons.apartment_outlined, Icons.apartment, 'Résidences', 2),
                    _buildSidebarItem(Icons.apartment_outlined, Icons.apartment, 'Bâtiments', 3),
                    _buildSidebarItem(Icons.apartment_outlined, Icons.apartment, 'Appartements', 4),
                    _buildSidebarItem(Icons.apartment_outlined, Icons.apartment, 'parkings', 5),

                    _buildSidebarItem(Icons.payment_outlined, Icons.payment, 'Paiements', 6),
                    _buildSidebarItem(Icons.build_outlined, Icons.build, 'Travaux', 7),
                    _buildSidebarItem(Icons.description_outlined, Icons.description, 'Documents', 8),
                    _buildSidebarItem(Icons.settings_outlined, Icons.settings, 'Paramètres', 9),
                    _buildSidebarItem(Icons.notifications_outlined, Icons.notifications, 'Notifications', 10),
                    const Divider(height: 16),
                    _buildSidebarItem(Icons.notifications_outlined, Icons.notifications, 'À propos', 10),
                    _buildSidebarItem(Icons.logout, Icons.logout, 'Déconnexion', 9, isLogout: true),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildContent(padding),
        ),
      ],
    );
  }

  Widget _buildTabletAvatar() {
    if (_userPhotoUrl != null && _userPhotoUrl!.isNotEmpty) {
      return Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: ClipOval(
          child: Image.network(
            _userPhotoUrl!,
            fit: BoxFit.cover,
            width: 48,
            height: 48,
            errorBuilder: (context, error, stackTrace) {
              return CircleAvatar(
                radius: 24,
                backgroundColor: Colors.white,
                child: Text(
                  _userName[0].toUpperCase(),
                  style: TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 20,
                  ),
                ),
              );
            },
          ),
        ),
      );
    } else {
      return CircleAvatar(
        radius: 24,
        backgroundColor: Colors.white,
        child: Text(
          _userName[0].toUpperCase(),
          style: TextStyle(
            color: AppColors.primaryDark,
            fontSize: 20,
          ),
        ),
      );
    }
  }

  Widget _buildSidebarItem(IconData iconOutlined, IconData iconFilled, String title, int index, {bool isLogout = false}) {
    final isSelected = _selectedIndex == index && !isLogout;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: isSelected ? AppColors.primaryDark.withOpacity(0.08) : null,
        borderRadius: BorderRadius.circular(6),
      ),
      child: ListTile(
        dense: true,
        visualDensity: const VisualDensity(horizontal: 0, vertical: -2),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
        leading: Icon(
          isSelected ? iconFilled : iconOutlined,
          color: isLogout
              ? AppColors.error
              : (isSelected ? AppColors.primaryDark : AppColors.textSecondary),
          size: 18,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: isLogout
                ? AppColors.error
                : (isSelected ? AppColors.primaryDark : AppColors.textPrimary),
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            fontSize: 13,
          ),
        ),
        onTap: () {
          if (isLogout) {
            _showLogoutDialog();
          } else {
            setState(() => _selectedIndex = index);
          }
        },
      ),
    );
  }

  Widget _buildMobileLayout(double padding) {
    return _buildContent(padding);
  }

  Widget _buildMobileBottomNavBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: BottomNavigationBar(
        currentIndex: _selectedIndex > 3 ? 0 : _selectedIndex,
        onTap: (index) {
          setState(() => _selectedIndex = index);
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: AppColors.primaryDark,
        unselectedItemColor: AppColors.textSecondary,
        selectedLabelStyle: const TextStyle(fontSize: 11),
        unselectedLabelStyle: const TextStyle(fontSize: 11),
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_outlined, size: 22),
            label: 'Accueil',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.people_outline, size: 22),
            label: 'Membres',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.payment_outlined, size: 22),
            label: 'Paiements',
          ),
          BottomNavigationBarItem(
            icon: Stack(
              children: [
                const Icon(Icons.notifications_outlined, size: 22),
                if (_unreadNotifications > 0)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.all(1),
                      decoration: BoxDecoration(
                        color: AppColors.error,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 12,
                        minHeight: 12,
                      ),
                      child: Text(
                        _unreadNotifications > 9 ? '9+' : '$_unreadNotifications',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
            label: 'Notif',
          ),
        ],
      ),
    );
  }

  Widget _buildContent(double padding) {
    final screenSize = MediaQuery.of(context).size;

    switch (_selectedIndex) {
      case 0:
        return _buildDashboard(padding, screenSize);
      case 1:
        return const UsersPage();
      case 2:
        return const ResidencesPage();
      case 3:
        return const BatimentsPage();
      case 4:
        return const AppartementsPage();
      case 5:
        return const ParkingsPage();
      case 6:
        return const PaymentsPage();
      case 7:
        return const WorksPage();
      case 8:
        return _buildDocumentsPage();
      case 9:
        return const SettingsPage();
      case 10:
        return _buildNotificationsPage();
      case 11:
        return _buildNotificationsPage();
      case 12:
        return _buildNotificationsPage();
      case 13:
        return _buildNotificationsPage();
      default:
        return _buildDashboard(padding, screenSize);
    }
  }

  Widget _buildDashboard(double padding, Size screenSize) {
    final isSmallScreen = screenSize.width < 380;
    final crossAxisCount = isSmallScreen ? 2 : (screenSize.width > 500 ? 4 : 2);

    return SingleChildScrollView(
      padding: EdgeInsets.all(padding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tableau de bord',
            style: TextStyle(
              fontSize: screenSize.width * 0.06,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: screenSize.height * 0.02),

          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: padding * 0.5,
            mainAxisSpacing: padding * 0.5,
            childAspectRatio: 1.2,
            children: [
              _buildStatCard('Utilisateurs', '$_usersCount', Icons.people, AppColors.primaryDark),
              _buildStatCard('Résidences', '$_residencesCount', Icons.apartment, AppColors.accentBlue),
              _buildStatCard('Batiments', '$_batimentsCount', Icons.apartment, AppColors.accentBlue),
              _buildStatCard('Appartements', '$_appartementsCount', Icons.apartment, AppColors.accentBlue),

              _buildStatCard('Paiements', '$_pendingPayments', Icons.payment, AppColors.warning),
              _buildStatCard('Travaux', '$_worksInProgress', Icons.build, AppColors.success),
            ],
          ),

          SizedBox(height: screenSize.height * 0.02),

          Container(
            padding: EdgeInsets.all(padding),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Total des paiements', style: TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 4),
                Text(
                  '${_totalPayments.toStringAsFixed(2)} DT',
                  style: TextStyle(
                    fontSize: screenSize.width * 0.06,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, color.withOpacity(0.8)],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: Colors.white, size: 20),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          Text(
            title,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentsPage() {
    return const Center(child: Text('Documents'));
  }

  Widget _buildNotificationsPage() {
    return const Center(child: Text('Notifications'));
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Déconnexion'),
        content: const Text('Voulez-vous vous déconnecter ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _authService.signOut();
              if (mounted) {
                Navigator.pushReplacementNamed(context, '/login');
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Déconnexion'),
          ),
        ],
      ),
    );
  }
}