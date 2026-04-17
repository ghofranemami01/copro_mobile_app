import 'package:copro_mobile_app/screens/settings/about_page.dart';
import 'package:copro_mobile_app/screens/settings/appearance_page.dart';
import 'package:copro_mobile_app/screens/settings/notifications_page.dart';
import 'package:copro_mobile_app/screens/settings/profile_page.dart';
import 'package:copro_mobile_app/screens/settings/security_page.dart';
import 'package:copro_mobile_app/services/auth_service.dart';
import 'package:copro_mobile_app/services/firestore_service.dart';
import 'package:copro_mobile_app/utils/constants.dart';
import 'package:copro_mobile_app/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/widgets/error_screen.dart';
import 'package:copro_mobile_app/widgets/loading_screen.dart';
import 'package:flutter/material.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _authService = AuthService();
  final _firestoreService = FirestoreService();

  String _userId = '';
  String _userName = '';
  String _userEmail = '';
  String _userRole = '';
  int _unreadCount = 0;
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final user = _authService.currentUser;
      if (user != null) {
        _userId = user.uid;
        _userEmail = user.email ?? '';

        final userModel = await _firestoreService.getUser(user.uid);
        if (userModel != null) {
          _userName = userModel.fullName ?? user.email!.split('@').first;
          _userRole = userModel.selectedRole;
        }

        final unreadCount = await _firestoreService.getUnreadNotificationsCount(user.uid);
        _unreadCount = unreadCount;

        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const LoadingScreen(message: 'Chargement des paramètres...');
    }

    if (_hasError) {
      return ErrorScreen(
        message: 'Erreur de chargement',
        onRetry: _loadData,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Profil
          _buildSectionTitle('Compte'),
          const SizedBox(height: 8),
          _buildSettingsTile(
            icon: Icons.person_outline,
            label: 'Mon profil',
            subtitle: 'Gérer vos informations personnelles',
            color: AppColors.primaryDark,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfilePage()),
              );
            },
          ),

          const SizedBox(height: 16),

          // Préférences
          _buildSectionTitle('Préférences'),
          const SizedBox(height: 8),
          _buildSettingsTile(
            icon: Icons.notifications_outlined,
            label: 'Notifications',
            subtitle: _unreadCount > 0 ? '$_unreadCount non lues' : 'Gérer vos notifications',
            color: AppColors.accentBlue,
            badge: _unreadCount,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => NotificationsPage(userId: _userId),
                ),
              ).then((_) => _loadData());
            },
          ),
          _buildSettingsTile(
            icon: Icons.security_outlined,
            label: 'Sécurité',
            subtitle: 'Mot de passe, authentification',
            color: AppColors.warning,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SecurityPage(userId: _userId),
                ),
              );
            },
          ),
          _buildSettingsTile(
            icon: Icons.palette_outlined,
            label: 'Apparence',
            subtitle: 'Thème, langue',
            color: AppColors.success,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AppearancePage(userId: _userId),
                ),
              );
            },
          ),

          const SizedBox(height: 16),

          // Informations
          _buildSectionTitle('Informations'),
          const SizedBox(height: 8),
          _buildSettingsTile(
            icon: Icons.info_outline,
            label: 'À propos',
            subtitle: 'Version ${AppStrings.version}',
            color: AppColors.info,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AboutPage()),
              );
            },
          ),

          const SizedBox(height: 24),

          // Déconnexion
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.error.withOpacity(0.3)),
            ),
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.logout, color: AppColors.error),
              ),
              title: const Text(
                'Se déconnecter',
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: AppColors.error,
                ),
              ),
              onTap: _showLogoutDialog,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String label,
    required String subtitle,
    required Color color,
    int? badge,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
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
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            if (badge != null && badge > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.error,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  badge > 9 ? '9+' : '$badge',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: onTap,
      ),
    );
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Déconnexion'),
        content: const Text('Voulez-vous vraiment vous déconnecter ?'),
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
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
  }
}