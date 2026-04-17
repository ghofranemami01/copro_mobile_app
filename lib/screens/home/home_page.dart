import 'package:copro_mobile_app/screens/home/widgets/home_drawer.dart';
import 'package:copro_mobile_app/screens/home/widgets/recent_activities.dart';
import 'package:copro_mobile_app/screens/home/widgets/stats_cards.dart';
import 'package:copro_mobile_app/services/auth_service.dart';
import 'package:copro_mobile_app/services/firestore_service.dart';
import 'package:copro_mobile_app/utils/constants.dart';
import 'package:copro_mobile_app/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/widgets/user_menu_button.dart';
import 'package:flutter/material.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _authService = AuthService();
  final _firestoreService = FirestoreService();

  String _userName = 'Utilisateur';
  String _userEmail = '';
  String _userRole = '';
  String _residence = '';
  String _building = '';
  String _apartment = '';
  int _floor = 0;
  bool _hasParking = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final user = _authService.currentUser;
    if (user != null) {
      final userModel = await _firestoreService.getUser(user.uid);
      if (userModel != null && mounted) {
        setState(() {
          _userName = userModel.fullName ?? user.email!.split('@').first;
          _userEmail = user.email!;
          _userRole = userModel.selectedRole;
          _residence = userModel.residence;
          _building = userModel.building ?? '';
          _apartment = userModel.apartment ?? '';
          _floor = userModel.floor;
          _hasParking = userModel.hasParking;
          _isLoading = false;
        });
      }
    }
  }

  String _getLocation() {
    final parts = <String>[];
    if (_building.isNotEmpty) parts.add(_building);
    if (_apartment.isNotEmpty) parts.add('Appt $_apartment');
    return parts.isNotEmpty ? parts.join(' • ') : 'Non renseigné';
  }

  String _getDetails() {
    final details = <String>[];
    if (_floor > 0) details.add('Étage $_floor');
    if (_hasParking) details.add('Parking');
    return details.isNotEmpty ? details.join(' • ') : 'Non renseigné';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        title: 'SyndiPRO',
        actions: [
          UserMenuButton(
            userName: _userName,
            userEmail: _userEmail,
            userPhone: '',
            residence: _residence,
            location: _getLocation(),
            details: _getDetails(),
            onLogout: () async {
              await _authService.signOut();
              if (mounted) {
                Navigator.pushReplacementNamed(context, '/login');
              }
            },
          ),
        ],
      ),
      drawer: HomeDrawer(
        userName: _userName,
        userEmail: _userEmail,
        userRole: _userRole,
        onLogout: () async {
          await _authService.signOut();
          if (mounted) {
            Navigator.pushReplacementNamed(context, '/login');
          }
        },
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              Text(
                'Bonjour, $_userName',
                style: AppTextStyles.headline2,
              ),
              const SizedBox(height: 8),
              Text(
                'Bienvenue dans votre espace $_userRole',
                style: AppTextStyles.body2,
              ),
              const SizedBox(height: 24),
              StatsCards(
                residence: _residence,
                location: _getLocation(),
                details: _getDetails(),
              ),
              const SizedBox(height: 24),
              const Text(
                'Activités récentes',
                style: AppTextStyles.headline3,
              ),
              const SizedBox(height: 16),
              const Expanded(
                child: RecentActivities(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}