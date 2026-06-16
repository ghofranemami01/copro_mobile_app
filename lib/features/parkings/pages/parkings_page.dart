import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/app_drawer.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class ParkingsPage extends StatefulWidget {
  const ParkingsPage({super.key});

  @override
  State<ParkingsPage> createState() => _ParkingsPageState();
}

class _ParkingsPageState extends State<ParkingsPage>
    with TickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  // ignore: unused_field
  late final FirestoreService _firestoreService;
  late final AnimationController _animationController;
  late final ScrollController _scrollController;

  List<Map<String, dynamic>> _parkings = [];
  List<Map<String, dynamic>> _filteredParkings = [];

  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';

  String _searchQuery = '';
  bool _showSearchBar = false;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  String? _selectedResidence;
  String? _selectedBatiment;
  String? _selectedStatus;
  String? _selectedType;

  // ignore: unused_field
  List<String> _searchSuggestions = [];
  // ignore: unused_field
  List<String> _availableResidences = [];
  // ignore: unused_field
  List<String> _availableBatiments = [];
  // ignore: unused_field
  final List<String> _availableTypes = [
    'STANDARD',
    'VIP',
    'HANDICAP',
    'ELECTRIQUE'
  ];
  Map<String, int> _statusStats = {};

  @override
  void initState() {
    super.initState();
    _initializeControllers();
    _loadParkings();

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

  @override
  void dispose() {
    _animationController.dispose();
    _scrollController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadParkings() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final parkings = await _getAllParkings().timeout(
        const Duration(seconds: 10),
        onTimeout: () => throw const TimeoutException('Délai dépassé'),
      );

      if (!mounted) return;

      setState(() {
        _parkings = parkings;
        _filteredParkings = parkings;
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

  Future<List<Map<String, dynamic>>> _getAllParkings() async {
    try {
      final firestore = FirebaseFirestore.instance;
      final query = await firestore.collection('parkings').get();

      return query.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      print('Erreur chargement parkings: $e');
      return [];
    }
  }

  void _calculateStatistics() {
    // Récupérer les résidences uniques
    _availableResidences = _parkings
        .map((p) => p['residenceId'] as String?)
        .whereType<String>()
        .where((r) => r.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    // Récupérer les bâtiments uniques
    _availableBatiments = _parkings
        .map((p) => p['batimentId'] as String?)
        .whereType<String>()
        .where((b) => b.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    // Statistiques par statut
    _statusStats = {
      'OCCUPEE': _parkings.where((p) => p['status'] == 'OCCUPEE').length,
      'LIBRE': _parkings.where((p) => p['status'] == 'LIBRE').length,
      'RESERVEE': _parkings.where((p) => p['status'] == 'RESERVEE').length,
    };
  }

  void _updateSearchSuggestions() {
    if (_searchQuery.isEmpty) {
      _searchSuggestions = [];
      return;
    }

    final query = _searchQuery.toLowerCase();
    final suggestions = <String>{};

    for (var parking in _parkings) {
      final code = parking['code'] as String?;
      final residenceName = parking['residenceName'] as String?;
      final batimentName = parking['batimentName'] as String?;
      final userName = (parking['occupant'] as Map?)?['userName'] as String?;

      if (code?.toLowerCase().contains(query) ?? false) {
        suggestions.add(code!);
      }
      if (residenceName?.toLowerCase().contains(query) ?? false) {
        suggestions.add(residenceName!);
      }
      if (batimentName?.toLowerCase().contains(query) ?? false) {
        suggestions.add(batimentName!);
      }
      if (userName?.toLowerCase().contains(query) ?? false) {
        suggestions.add(userName!);
      }
    }

    _searchSuggestions = suggestions.take(5).toList();
  }

  void _applyFilters() {
    setState(() {
      _filteredParkings = _parkings.where((parking) {
        final matchesSearch = _searchQuery.isEmpty ||
            [
              parking['code']?.toLowerCase() ?? '',
              parking['residenceName']?.toLowerCase() ?? '',
              parking['batimentName']?.toLowerCase() ?? '',
              (parking['occupant'] as Map?)?['userName']?.toLowerCase() ?? '',
            ].any((field) => field.contains(_searchQuery.toLowerCase()));

        final matchesResidence = _selectedResidence == null ||
            parking['residenceId'] == _selectedResidence;
        final matchesBatiment = _selectedBatiment == null ||
            parking['batimentId'] == _selectedBatiment;
        final matchesStatus =
            _selectedStatus == null || parking['status'] == _selectedStatus;
        final matchesType =
            _selectedType == null || parking['type'] == _selectedType;

        return matchesSearch &&
            matchesResidence &&
            matchesBatiment &&
            matchesStatus &&
            matchesType;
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
      _selectedResidence != null ||
      _selectedBatiment != null ||
      _selectedStatus != null ||
      _selectedType != null;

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

  void _clearAllFilters() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _selectedResidence = null;
      _selectedBatiment = null;
      _selectedStatus = null;
      _selectedType = null;
      _applyFilters();
    });
  }

  String _getStatusLabel(String status) {
    switch (status) {
      case 'OCCUPEE':
        return 'Occupée';
      case 'LIBRE':
        return 'Libre';
      case 'RESERVEE':
        return 'Réservée';
      default:
        return status;
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'OCCUPEE':
        return AppColors.success;
      case 'LIBRE':
        return AppColors.warning;
      case 'RESERVEE':
        return AppColors.accentBlue;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'OCCUPEE':
        return Icons.check_circle;
      case 'LIBRE':
        return Icons.circle_outlined;
      case 'RESERVEE':
        return Icons.lock_outline;
      default:
        return Icons.help_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    if (_isLoading) {
      return const LoadingScreen(message: 'Chargement des parkings...');
    }

    if (_hasError) {
      return ErrorScreen(
        message: _errorMessage,
        onRetry: _loadParkings,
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
              title: 'Gestion des parkings',
              backgroundColor: AppColors.primaryDark,
              centerTitle: true,
              leading: IconButton(
                icon: const Icon(Icons.menu, color: Colors.white),
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              ),
              titleStyle: const TextStyle(
                color: AppColors.background,
                fontSize: 20,
                letterSpacing: 0.5,
              ),
              actions: [
                if (_parkings.isNotEmpty) ...[
                  IconButton(
                    icon: Icon(_showSearchBar ? Icons.close : Icons.search),
                    onPressed: _toggleSearchBar,
                    color: AppColors.background,
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    onPressed: _loadParkings,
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
                        hintText:
                            'Rechercher par code, résidence, bâtiment, occupant...',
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
      body: _parkings.isEmpty
          ? _buildEmptyState(size)
          : Column(
              children: [
                _buildStatisticsHeader(),
                _buildResultsSummary(),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _loadParkings,
                    color: AppColors.background,
                    child: _filteredParkings.isEmpty
                        ? _buildNoResultsState(size)
                        : _buildParkingsList(),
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
                  value: _parkings.length,
                  icon: Icons.local_parking,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: 8),
                _buildStatCard(
                  label: 'Occupées',
                  value: _statusStats['OCCUPEE'] ?? 0,
                  icon: Icons.check_circle,
                  color: AppColors.success,
                ),
                const SizedBox(width: 8),
                _buildStatCard(
                  label: 'Libres',
                  value: _statusStats['LIBRE'] ?? 0,
                  icon: Icons.circle_outlined,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 8),
                _buildStatCard(
                  label: 'Réservées',
                  value: _statusStats['RESERVEE'] ?? 0,
                  icon: Icons.lock_outline,
                  color: AppColors.accentBlue,
                ),
                const SizedBox(width: 8),
                _buildStatCard(
                  label: 'Résidences',
                  value: _availableResidences.length,
                  icon: Icons.apartment,
                  color: AppColors.roleCoproprietaire,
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
            '${_filteredParkings.length} parking${_filteredParkings.length > 1 ? 's' : ''}',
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

  Widget _buildParkingsList() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(12),
      itemCount: _filteredParkings.length,
      itemBuilder: (context, index) {
        final parking = _filteredParkings[index];
        return _buildParkingCard(parking);
      },
    );
  }

  Widget _buildParkingCard(Map<String, dynamic> parking) {
    final status = parking['status'] ?? 'LIBRE';
    final statusColor = _getStatusColor(status);
    final statusIcon = _getStatusIcon(status);
    final statusLabel = _getStatusLabel(status);
    final occupant = parking['occupant'] as Map?;
    final occupantName = occupant?['userName'] ?? 'Non attribué';
    final type = parking['type'] ?? 'STANDARD';

    Color typeColor;
    switch (type) {
      case 'VIP':
        typeColor = Colors.amber;
        break;
      case 'HANDICAP':
        typeColor = Colors.blue;
        break;
      case 'ELECTRIQUE':
        typeColor = Colors.green;
        break;
      default:
        typeColor = AppColors.textSecondary;
    }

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
          onTap: () => _showParkingDetailsDialog(parking),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            AppColors.primaryDark,
                            AppColors.primaryLight
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.local_parking,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Place ${parking['code']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(Icons.person,
                                  size: 10, color: Colors.grey.shade500),
                              const SizedBox(width: 2),
                              Expanded(
                                child: Text(
                                  occupantName,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.grey.shade600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(Icons.apartment,
                                  size: 8, color: Colors.grey.shade400),
                              const SizedBox(width: 2),
                              Expanded(
                                child: Text(
                                  parking['residenceName'] ??
                                      'Résidence inconnue',
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: Colors.grey.shade500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(statusIcon, size: 10, color: statusColor),
                              const SizedBox(width: 2),
                              Text(
                                statusLabel,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w500,
                                  color: statusColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: typeColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            type,
                            style: TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.w500,
                              color: typeColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _buildStatChip(
      IconData icon, String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(width: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              color: color.withOpacity(0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(Size size) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.local_parking_outlined,
            size: size.width * 0.15,
            color: AppColors.textSecondary.withOpacity(0.3),
          ),
          SizedBox(height: size.height * 0.02),
          Text(
            'Aucun parking',
            style: TextStyle(
              fontSize: size.width * 0.045,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Les parkings apparaîtront ici\nune fois ajoutés',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: size.width * 0.035,
              color: AppColors.textSecondary,
            ),
          ),
          SizedBox(height: size.height * 0.03),
          ElevatedButton.icon(
            onPressed: _loadParkings,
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
            'Aucun parking ne correspond à vos critères',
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

  void _showParkingDetailsDialog(Map<String, dynamic> parking) {
    final status = parking['status'] ?? 'LIBRE';
    final statusColor = _getStatusColor(status);
    final statusIcon = _getStatusIcon(status);
    final statusLabel = _getStatusLabel(status);
    final occupant = parking['occupant'] as Map?;
    final occupantName = occupant?['userName'] ?? 'Non attribué';
    final occupantEmail = occupant?['userEmail'] ?? 'Email non renseigné';
    final occupantPhone = occupant?['phone'] ?? 'Téléphone non renseigné';
    final startedAt = occupant?['startedAt'] ?? 'Date non renseignée';
    final assignedToAppartementNumero = parking['assignedToAppartementNumero'];
    final type = parking['type'] ?? 'STANDARD';
    final level = parking['level'] ?? 0;
    final spotNumber = parking['spotNumber'] ?? 0;
    final bloc = parking['bloc'] ?? '';

    String typeLabel;
    Color typeColor;
    switch (type) {
      case 'VIP':
        typeLabel = 'VIP ⭐';
        typeColor = Colors.amber;
        break;
      case 'HANDICAP':
        typeLabel = 'Handicapé ♿';
        typeColor = Colors.blue;
        break;
      case 'ELECTRIQUE':
        typeLabel = 'Électrique ⚡';
        typeColor = Colors.green;
        break;
      default:
        typeLabel = 'Standard';
        typeColor = AppColors.textSecondary;
    }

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
                  gradient: const LinearGradient(
                    colors: [AppColors.primaryDark, AppColors.primaryLight],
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
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.local_parking,
                          color: AppColors.primaryDark,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Place ${parking['code']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            parking['residenceName'] ?? 'Résidence inconnue',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white70,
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
                      _buildParkingDetailSection(
                          parking,
                          level,
                          spotNumber,
                          bloc,
                          typeLabel,
                          typeColor,
                          statusLabel,
                          statusColor,
                          statusIcon),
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
                              child: const Icon(
                                Icons.person,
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
                      _buildOccupantSection(occupantName, occupantEmail,
                          occupantPhone, startedAt),
                      if (assignedToAppartementNumero != null) ...[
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
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryDark.withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.home,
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
                        _buildAppartementSection(assignedToAppartementNumero),
                      ],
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
              foregroundColor: AppColors.primaryDark,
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

  Widget _buildParkingDetailSection(
      Map<String, dynamic> parking,
      int level,
      int spotNumber,
      String bloc,
      String typeLabel,
      Color typeColor,
      String statusLabel,
      Color statusColor,
      IconData statusIcon) {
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
                color: AppColors.primaryDark,
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
            const SizedBox(width: 6),
            const Text(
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
                  _buildCompactDetailRow(Icons.code, 'Code',
                      parking['code'] ?? 'N/A', AppColors.primaryDark),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(
                      Icons.apartment,
                      'Résidence',
                      parking['residenceName'] ?? 'Non définie',
                      AppColors.accentBlue),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(
                      Icons.business,
                      'Bâtiment',
                      parking['batimentName'] ?? 'Non défini',
                      AppColors.warning),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(
                      Icons.location_on,
                      'Bloc',
                      bloc.isNotEmpty ? 'Bloc $bloc' : 'Non défini',
                      AppColors.info),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(
                      Icons.stairs, 'Niveau', '$level', AppColors.primaryLight),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(Icons.pin_drop, 'Place N°',
                      '$spotNumber', AppColors.roleCoproprietaire),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(
                      Icons.category, 'Type', typeLabel, typeColor),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(
                      statusIcon, 'Statut', statusLabel, statusColor),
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
                  _buildCompactDetailRow(Icons.code, 'Code',
                      parking['code'] ?? 'N/A', AppColors.primaryDark),
                  _buildCompactDetailRow(
                      Icons.apartment,
                      'Résidence',
                      parking['residenceName'] ?? 'Non définie',
                      AppColors.accentBlue),
                  _buildCompactDetailRow(
                      Icons.business,
                      'Bâtiment',
                      parking['batimentName'] ?? 'Non défini',
                      AppColors.warning),
                  _buildCompactDetailRow(
                      Icons.location_on,
                      'Bloc',
                      bloc.isNotEmpty ? 'Bloc $bloc' : 'Non défini',
                      AppColors.info),
                  _buildCompactDetailRow(
                      Icons.stairs, 'Niveau', '$level', AppColors.primaryLight),
                  _buildCompactDetailRow(Icons.pin_drop, 'Place N°',
                      '$spotNumber', AppColors.roleCoproprietaire),
                  _buildCompactDetailRow(
                      Icons.category, 'Type', typeLabel, typeColor),
                  _buildCompactDetailRow(
                      statusIcon, 'Statut', statusLabel, statusColor),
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

  Widget _buildOccupantSection(
      String name, String email, String phone, String startedAt) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primaryDark, AppColors.primaryLight],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Icon(
                Icons.person,
                size: 10,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 6),
            const Text(
              'Occupant actuel',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _buildCompactDetailRow(
            Icons.person, 'Nom', name, AppColors.primaryDark),
        const SizedBox(height: 4),
        _buildCompactDetailRow(
            Icons.email, 'Email', email, AppColors.accentBlue),
        const SizedBox(height: 4),
        _buildCompactDetailRow(
            Icons.phone, 'Téléphone', phone, AppColors.warning),
        const SizedBox(height: 4),
        _buildCompactDetailRow(Icons.calendar_today, 'Depuis le',
            startedAt.substring(0, 10), AppColors.info),
      ],
    );
  }

  Widget _buildAppartementSection(String appartementNumero) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primaryDark, AppColors.primaryLight],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Icon(
                Icons.home,
                size: 10,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 6),
            const Text(
              'Appartement associé',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _buildCompactDetailRow(Icons.home, 'Appartement',
            'Appartement $appartementNumero', AppColors.primaryDark),
      ],
    );
  }
}

class TimeoutException implements Exception {
  final String message;
  const TimeoutException(this.message);
}
