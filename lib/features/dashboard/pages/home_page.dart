import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/app_drawer.dart';
import 'package:copro_mobile_app/features/notifications/services/notification_service.dart';
import 'package:copro_mobile_app/features/notifications/pages/notifications_page.dart';
import 'package:flutter/material.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final _authService = AuthService();
  final _firestoreService = FirestoreService();
  static const int _historyLimit = 200;

  late final NotificationService _notificationService;

  String _userName = 'Utilisateur';
  String _userEmail = '';
  String _userRole = '';
  String? _userPhotoUrl;
  String _residence = '';
  String _building = '';
  String _apartment = '';
  int _floor = 0;
  bool _hasParking = false;
  bool _isLoading = true;
  String? _userId;
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _notificationService = NotificationService();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final user = _authService.currentUser;
    if (user != null) {
      _userId = user.uid;
      final userModel = await _firestoreService.getUser(user.uid);
      if (userModel != null && mounted) {
        setState(() {
          _userName = userModel.fullName ?? user.email!.split('@').first;
          _userEmail = user.email!;
          _userRole = userModel.selectedRole;
          _userPhotoUrl = userModel.photoUrl;
          _residence = userModel.residence;
          _building = userModel.building ?? '';
          _apartment = userModel.apartment ?? '';
          _floor = userModel.floor;
          _hasParking = userModel.hasParking;
          _isLoading = false;
        });
        await _notificationService.loadNotifications(user.uid,
            limitCount: _historyLimit);
        if (mounted) {
          setState(() {
            _unreadCount = _notificationService.unreadCount;
          });
        }
      } else if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _getLocation() {
    final parts = <String>[];
    if (_building.isNotEmpty) parts.add(_building);
    if (_apartment.isNotEmpty) parts.add('Appt $_apartment');
    return parts.isNotEmpty ? parts.join(' • ') : 'Non renseigné';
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
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.primaryDark, AppColors.primaryLight],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.vertical(
              bottom: Radius.circular(20),
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  // Menu button
                  IconButton(
                    icon: const Icon(Icons.menu, color: Colors.white),
                    onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                  ),
                  const Expanded(
                    child: Text(
                      'SyndiPRO',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  // Notification button with badge
                  Builder(
                    builder: (context) {
                      final count = _unreadCount;
                      return Stack(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.notifications_outlined,
                                color: Colors.white),
                            onPressed: () async {
                              final navigator = Navigator.of(context);
                              if (_userId != null) {
                                await _notificationService.refresh(
                                  _userId!,
                                  limitCount: _historyLimit,
                                );
                                if (!mounted) return;
                                setState(() {
                                  _unreadCount =
                                      _notificationService.unreadCount;
                                });
                              }

                              if (!mounted) return;
                              await navigator.push(
                                MaterialPageRoute(
                                  builder: (_) => const NotificationsPage(
                                    userId: '',
                                  ),
                                ),
                              );

                              if (_userId != null) {
                                await _notificationService.refresh(
                                  _userId!,
                                  limitCount: _historyLimit,
                                );
                                if (!mounted) return;
                                setState(() {
                                  _unreadCount =
                                      _notificationService.unreadCount;
                                });
                              }
                            },
                          ),
                          if (count > 0)
                            Positioned(
                              right: 6,
                              top: 6,
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                constraints: const BoxConstraints(
                                    minWidth: 14, minHeight: 14),
                                child: Text(
                                  count > 99 ? '99+' : count.toString(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      drawer: AppDrawer(
        userName: _userName,
        userEmail: _userEmail,
        userRole: _userRole,
        userPhotoUrl: _userPhotoUrl,
        onLogout: _showLogoutDialog,
        adminMode: false,
        asDrawer: true,
        travauxUrgents: 0,
        travauxCritiques: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ========== EN-TÊTE AVEC AVATAR ==========
              Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.primaryDark, AppColors.primaryLight],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Center(
                      child: Text(
                        _userName.isNotEmpty ? _userName[0].toUpperCase() : 'U',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bonjour, $_userName',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primaryDark
                                    .withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _userRole,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.circle,
                                size: 6, color: Colors.green),
                            const SizedBox(width: 4),
                            const Text(
                              'Actif',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // ========== STATS CARDS MODERNES ==========
              _buildModernStatsGrid(),

              const SizedBox(height: 20),

              // ========== ACTIONS RAPIDES ==========
              _buildQuickActionsSection(),

              const SizedBox(height: 20),

              // ========== PROCHAINE RÉUNION ==========
              _buildNextMeetingCard(),

              const SizedBox(height: 20),

              // ========== ACTIVITÉS RÉCENTES (SCROLL HORIZONTAL) ==========
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Activités récentes',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        TextButton(
                          onPressed: () {},
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.primaryDark,
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 30),
                          ),
                          child: const Text(
                            'Voir tout',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 160,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          children: [
                            _buildActivityCard(
                              icon: Icons.payment,
                              iconColor: Colors.green,
                              title: 'Paiement reçu',
                              subtitle: '+150 DT',
                              time: 'Aujourd\'hui',
                            ),
                            const SizedBox(width: 12),
                            _buildActivityCard(
                              icon: Icons.construction,
                              iconColor: Colors.orange,
                              title: 'Travaux programmés',
                              subtitle: 'Ascenseur Bât A',
                              time: 'Hier',
                            ),
                            const SizedBox(width: 12),
                            _buildActivityCard(
                              icon: Icons.description,
                              iconColor: Colors.blue,
                              title: 'Document ajouté',
                              subtitle: 'PV réunion',
                              time: 'Il y a 2 jours',
                            ),
                            const SizedBox(width: 12),
                            _buildActivityCard(
                              icon: Icons.groups,
                              iconColor: Colors.purple,
                              title: 'Nouvelle réunion',
                              subtitle: 'AG Mars 2025',
                              time: 'Il y a 3 jours',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: AppColors.primaryDark,
        unselectedItemColor: AppColors.textSecondary,
        elevation: 8,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Accueil'),
          BottomNavigationBarItem(icon: Icon(Icons.receipt), label: 'Dépenses'),
          BottomNavigationBarItem(
              icon: Icon(Icons.payment), label: 'Paiements'),
          BottomNavigationBarItem(
              icon: Icon(Icons.trending_up), label: 'Budget'),
          BottomNavigationBarItem(icon: Icon(Icons.warning), label: 'Dettes'),
        ],
        currentIndex: 0,
        onTap: (index) {
          final routes = [
            '/home',
            '/depenses',
            '/paiements',
            '/budget',
            '/dettes'
          ];
          if (index < routes.length && index != 0) {
            Navigator.pushReplacementNamed(context, routes[index]);
          }
        },
      ),
    );
  }

  // ==================== WIDGETS MODERNES ====================

  Widget _buildModernStatsGrid() {
    final stats = [
      {
        'icon': Icons.apartment_outlined,
        'label': 'Résidence',
        'value': _residence.isNotEmpty ? _residence : 'Non définie',
        'color': AppColors.primaryDark,
      },
      {
        'icon': Icons.location_on_outlined,
        'label': 'Localisation',
        'value': _getLocation(),
        'color': AppColors.accentBlue,
      },
      {
        'icon': Icons.stairs_outlined,
        'label': 'Étage',
        'value': _floor > 0 ? '$_floorème' : 'Non défini',
        'color': AppColors.warning,
      },
      {
        'icon': Icons.local_parking_outlined,
        'label': 'Parking',
        'value': _hasParking ? 'Oui' : 'Non',
        'color': _hasParking ? AppColors.success : AppColors.error,
      },
    ];

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: stats.map((stat) {
        final color = stat['color'] as Color;
        return Container(
          width: (MediaQuery.of(context).size.width - 50) / 2,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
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
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(stat['icon'] as IconData, color: color, size: 20),
              ),
              const SizedBox(height: 8),
              Text(
                stat['label'] as String,
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                stat['value'] as String,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildQuickActionsSection() {
    final actions = [
      {
        'icon': Icons.payment,
        'label': 'Payer',
        'route': '/paiements',
        'color': AppColors.success
      },
      {
        'icon': Icons.description,
        'label': 'Documents',
        'route': '/documents',
        'color': AppColors.accentBlue
      },
      {
        'icon': Icons.construction,
        'label': 'Travaux',
        'route': '/travaux',
        'color': AppColors.warning
      },
      {
        'icon': Icons.groups,
        'label': 'Réunions',
        'route': '/reunions',
        'color': AppColors.primaryDark
      },
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Actions rapides',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: actions.map((action) {
              return Expanded(
                child: GestureDetector(
                  onTap: () =>
                      Navigator.pushNamed(context, action['route'] as String),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: (action['color'] as Color).withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: [
                        Icon(action['icon'] as IconData,
                            color: action['color'] as Color, size: 20),
                        const SizedBox(height: 4),
                        Text(
                          action['label'] as String,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: action['color'] as Color,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildNextMeetingCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primaryDark.withOpacity(0.9),
            AppColors.primaryLight
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withOpacity(0.15),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.calendar_today,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Prochaine réunion',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Assemblée générale',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Icon(Icons.access_time,
                        size: 10, color: Colors.white70),
                    const SizedBox(width: 4),
                    Text(
                      '15 Mars 2025 • 18h30',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.arrow_forward,
              color: Colors.white,
              size: 16,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String time,
  }) {
    return Container(
      width: 150,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            time,
            style: const TextStyle(
              fontSize: 9,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }
}