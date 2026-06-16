import 'package:copro_mobile_app/data/models/user_model.dart';
import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/app_drawer.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

// Énumération pour les types de relations
enum RoleOccupation {
  COPROPRIETAIRE_OCCUPANT,
  COPROPRIETAIRE_BAILLEUR,
  LOCATAIRE,
  OCCUPANT_GRATUIT,
}

// Extension pour les labels et couleurs
extension RoleOccupationExtension on RoleOccupation {
  String get label {
    switch (this) {
      case RoleOccupation.COPROPRIETAIRE_OCCUPANT:
        return '🏠 Copropriétaire occupant';
      case RoleOccupation.COPROPRIETAIRE_BAILLEUR:
        return '🔑 Copropriétaire bailleur';
      case RoleOccupation.LOCATAIRE:
        return '📄 Locataire';
      case RoleOccupation.OCCUPANT_GRATUIT:
        return '🎁 Occupant gratuit';
    }
  }

  String get shortLabel {
    switch (this) {
      case RoleOccupation.COPROPRIETAIRE_OCCUPANT:
        return 'Copropriétaire occupant';
      case RoleOccupation.COPROPRIETAIRE_BAILLEUR:
        return 'Copropriétaire bailleur';
      case RoleOccupation.LOCATAIRE:
        return 'Locataire';
      case RoleOccupation.OCCUPANT_GRATUIT:
        return 'Occupant gratuit';
    }
  }

  Color get color {
    switch (this) {
      case RoleOccupation.COPROPRIETAIRE_OCCUPANT:
        return AppColors.primaryDark;
      case RoleOccupation.COPROPRIETAIRE_BAILLEUR:
        return AppColors.primaryLight;
      case RoleOccupation.LOCATAIRE:
        return AppColors.accentBlue;
      case RoleOccupation.OCCUPANT_GRATUIT:
        return AppColors.warning;
    }
  }

  IconData get icon {
    switch (this) {
      case RoleOccupation.COPROPRIETAIRE_OCCUPANT:
        return Icons.home;
      case RoleOccupation.COPROPRIETAIRE_BAILLEUR:
        return Icons.key;
      case RoleOccupation.LOCATAIRE:
        return Icons.receipt;
      case RoleOccupation.OCCUPANT_GRATUIT:
        return Icons.favorite;
    }
  }
}

class TimeoutException implements Exception {
  final String message;
  const TimeoutException(this.message);
}

class UsersPage extends StatefulWidget {
  const UsersPage({super.key});

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> with TickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final FirestoreService _firestoreService;
  late final AnimationController _animationController;
  late final ScrollController _scrollController;

  List<UserModel> _users = [];
  List<UserModel> _filteredUsers = [];
  final Map<String, List<Map<String, dynamic>>> _userApartments = {};
  // ignore: unused_field
  final Map<String, Map<String, dynamic>> _buildingsCache = {};

  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';

  String _searchQuery = '';
  bool _showSearchBar = false;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  String? _selectedRole;
  String? _selectedResidence;
  String? _selectedStatus;
  String? _selectedBuilding;

  // ignore: unused_field
  List<String> _searchSuggestions = [];

  late final Map<String, Color> _roleColors;
  Map<String, int> _roleStats = {};
  // ignore: unused_field
  List<String> _availableResidences = [];
  // ignore: unused_field
  List<String> _availableBuildings = [];
  // ignore: unused_field
  int _usersWithParking = 0;
  // ignore: unused_field
  double _averageFloor = 0;
  // ignore: unused_field
  int _totalUsers = 0;
  // ignore: unused_field
  int _activeUsers = 0;

  @override
  void initState() {
    super.initState();
    _initializeControllers();
    _initializeRoleColors();
    _loadUsers();

    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text;
        _updateSearchSuggestions();
        _applyFilters();
      });
    });
  }

  void _initializeControllers() {
    _firestoreService = FirestoreService();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scrollController = ScrollController();
  }

  void _initializeRoleColors() {
    _roleColors = {
      'Administrateur': AppColors.roleAdmin,
      'Coproprietaire': AppColors.roleCoproprietaire,
      'Locataire': AppColors.roleLocataire,
    };
  }

  @override
  void dispose() {
    _animationController.dispose();
    _scrollController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final users = await _firestoreService.getAllUsers().timeout(
            const Duration(seconds: 10),
            onTimeout: () => throw const TimeoutException('Délai dépassé'),
          );

      if (!mounted) return;

      await _loadApartmentsForUsers(users);

      setState(() {
        _users = users;
        _filteredUsers = users;
        _isLoading = false;
        _calculateStatistics();
        _animationController.forward();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _hasError = true;
        _isLoading = false;
        _errorMessage = _getUserFriendlyError(e);
      });
    }
  }

  Future<void> _loadApartmentsForUsers(List<UserModel> users) async {
    for (var user in users) {
      try {
        final apartments = await _getUserApartmentsFromLinks(user.uid);
        _userApartments[user.uid] = apartments;
      } catch (e) {
        _userApartments[user.uid] = [];
      }
    }
  }

  Future<List<Map<String, dynamic>>> _getUserApartmentsFromLinks(
      String userId) async {
    final List<Map<String, dynamic>> apartments = [];

    try {
      final firestore = FirebaseFirestore.instance;

      final linksQuery = await firestore
          .collection('user_appartements')
          .where('userId', isEqualTo: userId)
          .where('actif', isEqualTo: true)
          .get();

      for (var linkDoc in linksQuery.docs) {
        final linkData = linkDoc.data();

        final appartementId = linkData['appartementId'];
        final appartementNumero = linkData['appartementNumero'];
        final batimentId = linkData['batimentId'];
        final batimentName = linkData['batimentName'];
        final residenceId = linkData['residenceId'];
        final residenceName = linkData['residenceName'];
        final roleOccupation = linkData['roleOccupation'] as String?;
        final dateDebut = linkData['dateDebut'];

        if (appartementId != null && appartementId.isNotEmpty) {
          final Map<String, dynamic> apartmentData = {};

          apartmentData['id'] = appartementId;
          apartmentData['numero'] = appartementNumero ?? 'N°$appartementId';
          apartmentData['batimentDocId'] = batimentId;
          apartmentData['building'] = {
            'id': batimentId,
            'name': batimentName ?? 'Bâtiment inconnu',
          };
          apartmentData['residenceDocId'] = residenceId;
          apartmentData['residenceName'] =
              residenceName ?? 'Résidence inconnue';

          RoleOccupation role;
          switch (roleOccupation) {
            case 'COPROPRIETAIRE_OCCUPANT':
              role = RoleOccupation.COPROPRIETAIRE_OCCUPANT;
              break;
            case 'COPROPRIETAIRE_BAILLEUR':
              role = RoleOccupation.COPROPRIETAIRE_BAILLEUR;
              break;
            case 'LOCATAIRE':
              role = RoleOccupation.LOCATAIRE;
              break;
            case 'OCCUPANT_GRATUIT':
              role = RoleOccupation.OCCUPANT_GRATUIT;
              break;
            default:
              role = RoleOccupation.COPROPRIETAIRE_OCCUPANT;
          }

          apartmentData['relation'] = role.shortLabel;
          apartmentData['roleOccupation'] = role.name;
          apartmentData['relationIcon'] = role.icon.codePoint;
          apartmentData['relationColor'] = role.color.value;
          apartmentData['dateDebut'] = dateDebut;
          apartmentData['linkId'] = linkDoc.id;

          apartments.add(apartmentData);
        }
      }
    } catch (e) {
      print('Erreur getAppartementsFromLinks: $e');
    }

    return apartments;
  }

  void _calculateStatistics() {
    _totalUsers = _users.length;
    _activeUsers = _users.where((u) => u.isActive).length;

    _roleStats = {
      'Administrateur': _users.where((u) => u.selectedRole == 'ADMIN').length,
      'Coproprietaire':
          _users.where((u) => u.selectedRole == 'COPROPRIETAIRE').length,
      'Locataire': _users.where((u) => u.selectedRole == 'LOCATAIRE').length,
    };

    _availableResidences = _users
        .map((u) => u.residence)
        .where((r) => r.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    _availableBuildings = _users
        .map((u) => u.building)
        .where((b) => b != null && b.isNotEmpty)
        .toSet()
        .map((b) => b!)
        .toList()
      ..sort();

    _usersWithParking = _users.where((u) => u.hasParking).length;

    final usersWithFloor = _users.where((u) => u.floor > 0);
    _averageFloor = usersWithFloor.isNotEmpty
        ? usersWithFloor.map((u) => u.floor).reduce((a, b) => a + b) /
            usersWithFloor.length
        : 0;

    _applyFilters();
  }

  void _updateSearchSuggestions() {
    if (_searchQuery.isEmpty) {
      _searchSuggestions = [];
      return;
    }

    final query = _searchQuery.toLowerCase();
    final suggestions = <String>{};

    for (var user in _users) {
      if (user.fullName?.toLowerCase().contains(query) ?? false) {
        suggestions.add(user.fullName!);
      }
      if (user.email.toLowerCase().contains(query)) {
        suggestions.add(user.email);
      }
      if (user.phone?.toLowerCase().contains(query) ?? false) {
        suggestions.add(user.phone!);
      }
      if (user.residence.toLowerCase().contains(query)) {
        suggestions.add(user.residence);
      }
      if (user.building?.toLowerCase().contains(query) ?? false) {
        suggestions.add('Bâtiment ${user.building}');
      }
    }

    _searchSuggestions = suggestions.take(5).toList();
  }

  void _applyFilters() {
    setState(() {
      _filteredUsers = _users.where((user) {
        final matchesSearch = _searchQuery.isEmpty ||
            [
              user.email.toLowerCase(),
              user.fullName?.toLowerCase() ?? '',
              user.phone?.toLowerCase() ?? '',
              user.residence.toLowerCase(),
              user.building?.toLowerCase() ?? '',
            ].any((field) => field.contains(_searchQuery.toLowerCase()));

        final matchesRole =
            _selectedRole == null || user.selectedRole == _selectedRole;
        final matchesResidence =
            _selectedResidence == null || user.residence == _selectedResidence;
        final matchesBuilding =
            _selectedBuilding == null || user.building == _selectedBuilding;
        final matchesStatus = _selectedStatus == null ||
            (_selectedStatus == 'Actif' ? user.isActive : !user.isActive);

        return matchesSearch &&
            matchesRole &&
            matchesResidence &&
            matchesBuilding &&
            matchesStatus;
      }).toList();
    });
  }

  String _getUserFriendlyError(dynamic error) {
    if (error.toString().contains('timeout')) {
      return 'La connexion a pris trop de temps. Vérifiez votre réseau.';
    }
    if (error.toString().contains('network')) {
      return 'Problème de connexion internet.';
    }
    return 'Une erreur est survenue. Veuillez réessayer.';
  }

  bool get _hasActiveFilters =>
      _searchQuery.isNotEmpty ||
      _selectedRole != null ||
      _selectedResidence != null ||
      _selectedBuilding != null ||
      _selectedStatus != null;

  void _toggleSearchBar() {
    setState(() {
      _showSearchBar = !_showSearchBar;
      if (!_showSearchBar) {
        _searchController.clear();
        _searchQuery = '';
        _applyFilters();
      } else {
        _searchFocusNode.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    if (_isLoading) {
      return const LoadingScreen(message: 'Chargement des utilisateurs...');
    }

    if (_hasError) {
      return ErrorScreen(
        message: _errorMessage,
        onRetry: _loadUsers,
      );
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: AppDrawer(
        userName: '',
        userEmail: '',
        userRole: '',
        onLogout: () {
          Navigator.pushReplacementNamed(context, '/login');
        },
        adminMode: true,
      ),
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(_showSearchBar ? 120 : kToolbarHeight),
        child: Column(
          children: [
            CustomAppBar(
              title: 'Gestion des utilisateurs',
              backgroundColor: AppColors.primaryDark,
              centerTitle: true,
              leading: IconButton(
                icon: const Icon(Icons.menu, color: Colors.white),
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              ),
              titleStyle: const TextStyle(
                color: AppColors.background,
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
              actions: [
                if (_users.isNotEmpty) ...[
                  IconButton(
                    icon: Icon(_showSearchBar ? Icons.close : Icons.search),
                    onPressed: _toggleSearchBar,
                    color: AppColors.background,
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    onPressed: _loadUsers,
                    color: AppColors.background,
                  ),
                ],
              ],
            ),
            if (_showSearchBar)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                color: AppColors.background,
                child: Column(
                  children: [
                    TextField(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      autofocus: true,
                      decoration: InputDecoration(
                        hintText: 'Rechercher par nom, email, téléphone...',
                        prefixIcon: const Icon(Icons.search,
                            color: AppColors.primaryDark),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchController.clear();
                                  _searchQuery = '';
                                  _applyFilters();
                                },
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor: AppColors.background,
                        contentPadding: const EdgeInsets.symmetric(vertical: 0),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      body: _users.isEmpty
          ? _buildEmptyState(size)
          : Column(
              children: [
                _buildStatisticsHeader(),
                _buildResultsSummary(),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _loadUsers,
                    color: AppColors.background,
                    child: _filteredUsers.isEmpty
                        ? _buildNoResultsState(size)
                        : _buildUsersList(),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildStatisticsHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.background,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Aperçu',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildStatCard(
                  label: 'Total',
                  value: _users.length,
                  icon: Icons.people,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: 8),
                _buildStatCard(
                  label: 'Admins',
                  value: _roleStats['Administrateur'] ?? 0,
                  icon: Icons.admin_panel_settings,
                  color: AppColors.roleAdmin,
                ),
                const SizedBox(width: 8),
                _buildStatCard(
                  label: 'Copropriétaires',
                  value: _roleStats['Coproprietaire'] ?? 0,
                  icon: Icons.home,
                  color: AppColors.roleCoproprietaire,
                ),
                const SizedBox(width: 8),
                _buildStatCard(
                  label: 'Locataires',
                  value: _roleStats['Locataire'] ?? 0,
                  icon: Icons.key,
                  color: AppColors.roleLocataire,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required String label,
    required dynamic value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      width: 100,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withOpacity(0.7), color],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.white, size: 20),
          const SizedBox(height: 4),
          Text(
            value.toString(),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              color: Colors.white70,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildResultsSummary() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '${_filteredUsers.length} utilisateur${_filteredUsers.length > 1 ? 's' : ''}',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          if (_hasActiveFilters)
            TextButton(
              onPressed: _clearAllFilters,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Effacer', style: TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }

  Widget _buildUsersList() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(12),
      itemCount: _filteredUsers.length,
      itemBuilder: (context, index) {
        final user = _filteredUsers[index];
        return _buildUserCard(user);
      },
    );
  }

  Widget _buildUserCard(UserModel user) {
    final roleColor = _roleColors[user.selectedRole] ?? AppColors.primaryDark;
    final apartments = _userApartments[user.uid] ?? [];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showUserDetailsDialog(user, apartments),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: roleColor.withOpacity(0.15),
                      child: Text(
                        (user.fullName ?? user.email)[0].toUpperCase(),
                        style: TextStyle(
                          color: roleColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.fullName ?? 'Utilisateur',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: roleColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        user.selectedRole,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: roleColor,
                        ),
                      ),
                    ),
                  ],
                ),
                if (apartments.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Divider(height: 1),
                  const SizedBox(height: 8),
                  _buildApartmentsCompact(apartments),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildApartmentsCompact(List<Map<String, dynamic>> apartments) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: apartments.map((apt) {
        final roleColor = apt.containsKey('relationColor')
            ? Color(apt['relationColor'])
            : AppColors.primaryDark;

        final buildingName =
            apt['building']?['name'] ?? apt['batimentName'] ?? '';

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: roleColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                apt['relation'] == 'Copropriétaire occupant'
                    ? Icons.home
                    : apt['relation'] == 'Copropriétaire bailleur'
                        ? Icons.key
                        : apt['relation'] == 'Locataire'
                            ? Icons.receipt
                            : Icons.favorite,
                size: 10,
                color: roleColor,
              ),
              const SizedBox(width: 4),
              Text(
                apt['numero'] ?? 'N°${apt['id']}',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: roleColor,
                ),
              ),
              if (buildingName.isNotEmpty) ...[
                const SizedBox(width: 2),
                Text(
                  '• $buildingName',
                  style: TextStyle(
                    fontSize: 9,
                    color: roleColor.withOpacity(0.7),
                  ),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildEmptyState(Size size) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.people_outline,
            size: size.width * 0.15,
            color: AppColors.textSecondary.withOpacity(0.3),
          ),
          SizedBox(height: size.height * 0.02),
          Text(
            'Aucun utilisateur',
            style: TextStyle(
              fontSize: size.width * 0.045,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Les utilisateurs apparaîtront ici\nune fois ajoutés',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: size.width * 0.035,
              color: AppColors.textSecondary,
            ),
          ),
          SizedBox(height: size.height * 0.03),
          ElevatedButton.icon(
            onPressed: _loadUsers,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Rafraîchir'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryDark,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResultsState(Size size) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off,
            size: size.width * 0.12,
            color: AppColors.textSecondary.withOpacity(0.5),
          ),
          SizedBox(height: size.height * 0.02),
          Text(
            'Aucun résultat',
            style: TextStyle(
              fontSize: size.width * 0.045,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Aucun utilisateur ne correspond à vos critères',
            style: TextStyle(
              fontSize: size.width * 0.035,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: _clearAllFilters,
            icon: const Icon(Icons.clear, size: 16),
            label: const Text('Effacer les filtres'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
          ),
        ],
      ),
    );
  }

  void _clearAllFilters() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _selectedRole = null;
      _selectedResidence = null;
      _selectedBuilding = null;
      _selectedStatus = null;
      _applyFilters();
    });
  }

  void _showUserDetailsDialog(
      UserModel user, List<Map<String, dynamic>> apartments) {
    final roleColor = _roleColors[user.selectedRole] ?? AppColors.primaryDark;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        titlePadding: EdgeInsets.zero,
        contentPadding: EdgeInsets.zero,
        actionsPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        content: Container(
          width: MediaQuery.of(context).size.width * 0.9,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // En-tête avec dégradé
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [roleColor.withOpacity(0.8), roleColor],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                  ),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: Colors.white,
                      child: Text(
                        (user.fullName ?? user.email)[0].toUpperCase(),
                        style: TextStyle(
                          color: roleColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            user.fullName ?? 'Nom non défini',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            user.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.9),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),
              // Corps
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildModernDetailSection(user, roleColor),
                      const SizedBox(height: 8),
                      Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Divider(
                                color: Colors.grey.shade200,
                                thickness: 0.5,
                              ),
                            ),
                            Container(
                              margin: const EdgeInsets.symmetric(horizontal: 8),
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: AppColors.primaryDark.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.apartment,
                                size: 10,
                                color: AppColors.primaryDark,
                              ),
                            ),
                            Expanded(
                              child: Divider(
                                color: Colors.grey.shade200,
                                thickness: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      _buildModernApartmentsSection(apartments, roleColor),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(
              foregroundColor: roleColor,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Fermer', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildModernDetailSection(UserModel user, Color roleColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 3,
              height: 14,
              decoration: BoxDecoration(
                color: roleColor,
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'Informations générales',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final isSmallScreen = constraints.maxWidth < 400;

            if (isSmallScreen) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildCompactDetailRow(Icons.admin_panel_settings, 'Rôle',
                      user.selectedRole, roleColor),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(Icons.phone, 'Téléphone',
                      user.phone ?? 'Non renseigné', roleColor),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(
                      Icons.apartment, 'Résidence', user.residence, roleColor),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(
                      Icons.local_parking,
                      'Parking',
                      user.hasParking ? 'Oui' : 'Non',
                      user.hasParking ? AppColors.primaryDark : Colors.grey),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(
                      Icons.info,
                      'Statut',
                      user.isActive ? 'Actif' : 'Inactif',
                      user.isActive ? Colors.green : Colors.grey),
                ],
              );
            } else {
              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 6,
                crossAxisSpacing: 12,
                childAspectRatio: 4,
                children: [
                  _buildCompactDetailRow(Icons.admin_panel_settings, 'Rôle',
                      user.selectedRole, roleColor),
                  _buildCompactDetailRow(Icons.phone, 'Téléphone',
                      user.phone ?? 'Non renseigné', roleColor),
                  _buildCompactDetailRow(
                      Icons.apartment, 'Résidence', user.residence, roleColor),
                  _buildCompactDetailRow(
                      Icons.local_parking,
                      'Parking',
                      user.hasParking ? 'Oui' : 'Non',
                      user.hasParking ? AppColors.primaryDark : Colors.grey),
                  _buildCompactDetailRow(
                      Icons.info,
                      'Statut',
                      user.isActive ? 'Actif' : 'Inactif',
                      user.isActive ? Colors.green : Colors.grey),
                ],
              );
            }
          },
        ),
      ],
    );
  }

  Widget _buildCompactDetailRow(
      IconData icon, String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200, width: 0.5),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, size: 12, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 9,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModernApartmentsSection(
      List<Map<String, dynamic>> apartments, Color roleColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primaryDark, AppColors.primaryLight],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Icon(
                Icons.apartment,
                size: 10,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'Appartements liés',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: AppColors.primaryDark.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${apartments.length}',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (apartments.isEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade200, width: 0.5),
            ),
            child: Center(
              child: Text(
                'Aucun appartement lié',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade500,
                ),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: apartments.length,
            separatorBuilder: (context, index) => const SizedBox(height: 6),
            itemBuilder: (context, index) {
              final apt = apartments[index];
              return _buildCompactApartmentCard(apt);
            },
          ),
      ],
    );
  }

  Widget _buildCompactApartmentCard(Map<String, dynamic> apartment) {
    final roleColor = apartment.containsKey('relationColor')
        ? Color(apartment['relationColor'])
        : AppColors.primaryDark;

    final buildingName =
        apartment['building']?['name'] ?? apartment['batimentName'] ?? '';
    final residenceName = apartment['residenceName'] ?? '';

    IconData roleIcon;
    String roleText;

    switch (apartment['relation']) {
      case 'Copropriétaire occupant':
        roleIcon = Icons.home;
        roleText = 'Propriétaire occupant';
        break;
      case 'Copropriétaire bailleur':
        roleIcon = Icons.key;
        roleText = 'Propriétaire bailleur';
        break;
      case 'Locataire':
        roleIcon = Icons.receipt;
        roleText = 'Locataire';
        break;
      case 'Occupant gratuit':
        roleIcon = Icons.favorite;
        roleText = 'Occupant gratuit';
        break;
      default:
        roleIcon = Icons.person;
        roleText = apartment['relation'] ?? 'Non spécifié';
    }

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: roleColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(roleIcon, size: 12, color: roleColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Appartement ${apartment['numero']}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (buildingName.isNotEmpty || residenceName.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 29),
              child: Row(
                children: [
                  Icon(Icons.location_on, size: 8, color: Colors.grey.shade500),
                  const SizedBox(width: 3),
                  Expanded(
                    child: Text(
                      buildingName.isNotEmpty ? buildingName : residenceName,
                      style: TextStyle(
                        fontSize: 9,
                        color: Colors.grey.shade600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 29),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: roleColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    roleText,
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w500,
                      color: roleColor,
                    ),
                  ),
                ),
                if (apartment['dateDebut'] != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
