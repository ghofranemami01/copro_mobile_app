import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/app_drawer.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:flutter/material.dart';

class ResidencesPage extends StatefulWidget {
  const ResidencesPage({super.key});

  @override
  State<ResidencesPage> createState() => _ResidencesPageState();
}

class _ResidencesPageState extends State<ResidencesPage>
    with TickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final FirestoreService _firestoreService;
  late final AnimationController _animationController;
  late final ScrollController _scrollController;

  List<Map<String, dynamic>> _residences = [];
  List<Map<String, dynamic>> _filteredResidences = [];

  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';

  String _searchQuery = '';
  bool _showSearchBar = false;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  String? _selectedStatus;
  String? _selectedCity;

  // ignore: unused_field
  List<String> _searchSuggestions = [];
  List<String> _availableCities = [];
  Map<String, int> _statusStats = {};

  @override
  void initState() {
    super.initState();
    _initializeControllers();
    _loadResidences();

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

  Future<void> _loadResidences() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final residences = await _firestoreService.getAllResidences().timeout(
            const Duration(seconds: 10),
            onTimeout: () => throw const TimeoutException('Délai dépassé'),
          );

      if (!mounted) return;

      setState(() {
        _residences = residences;
        _filteredResidences = residences;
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

  void _calculateStatistics() {
    _availableCities = _residences
        .map((r) => r['city'] as String?)
        .nonNulls // Filtre les null (nécessite package:collection)
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    _statusStats = {
      'Actif': _residences.where((r) => r['status'] == 'Actif').length,
      'Inactif': _residences.where((r) => r['status'] == 'Inactif').length,
    };
  }

  void _updateSearchSuggestions() {
    if (_searchQuery.isEmpty) {
      _searchSuggestions = [];
      return;
    }

    final query = _searchQuery.toLowerCase();
    final suggestions = <String>{};

    for (var residence in _residences) {
      final name = residence['name'] as String?;
      final address = residence['address'] as String?;
      final city = residence['city'] as String?;
      final manager = residence['manager'] as String?;

      if (name?.toLowerCase().contains(query) ?? false) {
        suggestions.add(name!);
      }
      if (address?.toLowerCase().contains(query) ?? false) {
        suggestions.add(address!);
      }
      if (city?.toLowerCase().contains(query) ?? false) {
        suggestions.add(city!);
      }
      if (manager?.toLowerCase().contains(query) ?? false) {
        suggestions.add(manager!);
      }
    }

    _searchSuggestions = suggestions.take(5).toList();
  }

  void _applyFilters() {
    setState(() {
      _filteredResidences = _residences.where((residence) {
        final matchesSearch = _searchQuery.isEmpty ||
            [
              residence['name']?.toLowerCase() ?? '',
              residence['address']?.toLowerCase() ?? '',
              residence['city']?.toLowerCase() ?? '',
              residence['manager']?.toLowerCase() ?? '',
            ].any((field) => field.contains(_searchQuery.toLowerCase()));

        final matchesStatus =
            _selectedStatus == null || residence['status'] == _selectedStatus;
        final matchesCity =
            _selectedCity == null || residence['city'] == _selectedCity;

        return matchesSearch && matchesStatus && matchesCity;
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
      _selectedStatus != null ||
      _selectedCity != null;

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
      _selectedStatus = null;
      _selectedCity = null;
      _applyFilters();
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    if (_isLoading) {
      return const LoadingScreen(message: 'Chargement des résidences...');
    }

    if (_hasError) {
      return ErrorScreen(
        message: _errorMessage,
        onRetry: _loadResidences,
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
              title: 'Résidences',
              backgroundColor: AppColors.primaryDark,
              centerTitle: true,
              titleStyle: const TextStyle(
                color: AppColors.background,
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
              leading: IconButton(
                icon: const Icon(Icons.menu, color: Colors.white),
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              ),
              actions: [
                if (_residences.isNotEmpty) ...[
                  IconButton(
                    icon: Icon(_showSearchBar ? Icons.close : Icons.search),
                    onPressed: _toggleSearchBar,
                    color: AppColors.background,
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    onPressed: _loadResidences,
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
                            'Rechercher par nom, adresse, ville, gestionnaire...',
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
      body: _residences.isEmpty
          ? _buildEmptyState(size)
          : Column(
              children: [
                _buildStatisticsHeader(),
                _buildResultsSummary(),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _loadResidences,
                    color: AppColors.background,
                    child: _filteredResidences.isEmpty
                        ? _buildNoResultsState(size)
                        : _buildResidencesList(),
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
                  value: _residences.length,
                  icon: Icons.apartment,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: 8),
                _buildStatCard(
                  label: 'Actives',
                  value: _statusStats['Actif'] ?? 0,
                  icon: Icons.check_circle,
                  color: AppColors.success,
                ),
                const SizedBox(width: 8),
                _buildStatCard(
                  label: 'Inactives',
                  value: _statusStats['Inactif'] ?? 0,
                  icon: Icons.cancel,
                  color: AppColors.error,
                ),
                const SizedBox(width: 8),
                _buildStatCard(
                  label: 'Villes',
                  value: _availableCities.length,
                  icon: Icons.location_city,
                  color: AppColors.accentBlue,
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
            '${_filteredResidences.length} résidence${_filteredResidences.length > 1 ? 's' : ''}',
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

  Widget _buildResidencesList() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(12),
      itemCount: _filteredResidences.length,
      itemBuilder: (context, index) {
        final residence = _filteredResidences[index];
        return _buildResidenceCard(residence);
      },
    );
  }

  Widget _buildResidenceCard(Map<String, dynamic> residence) {
    final status = residence['status'] ?? 'Actif';
    final statusColor = status == 'Actif' ? AppColors.success : AppColors.error;
    final statusIcon = status == 'Actif' ? Icons.check_circle : Icons.cancel;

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
          onTap: () => _showResidenceDetailsDialog(residence),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    // Avatar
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
                          Icons.apartment,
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
                            residence['name'] ?? 'Nom non défini',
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
                              Icon(Icons.location_on,
                                  size: 10, color: Colors.grey.shade500),
                              const SizedBox(width: 2),
                              Expanded(
                                child: Text(
                                  residence['city'] ?? 'Ville non définie',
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
                        ],
                      ),
                    ),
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
                            status,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Stats rapides
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _buildStatChip(
                        Icons.person,
                        residence['manager'] ?? 'Non défini',
                        'Syndic',
                        AppColors.warning),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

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
            Icons.apartment_outlined,
            size: size.width * 0.15,
            color: AppColors.textSecondary.withOpacity(0.3),
          ),
          SizedBox(height: size.height * 0.02),
          Text(
            'Aucune résidence',
            style: TextStyle(
              fontSize: size.width * 0.045,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Les résidences apparaîtront ici\nune fois ajoutées',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: size.width * 0.035,
              color: AppColors.textSecondary,
            ),
          ),
          SizedBox(height: size.height * 0.03),
          ElevatedButton.icon(
            onPressed: _loadResidences,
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
            'Aucune résidence ne correspond à vos critères',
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

  void _showResidenceDetailsDialog(Map<String, dynamic> residence) {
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
                          Icons.apartment,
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
                            residence['name'] ?? 'Nom non défini',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(Icons.location_on,
                                  size: 10, color: Colors.white70),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  residence['city'] ?? 'Ville non définie',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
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
                      _buildModernDetailSection(residence),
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
                                Icons.business,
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
                      _buildModernStatsSection(residence),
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

  Widget _buildModernDetailSection(Map<String, dynamic> residence) {
    final status = residence['status'] ?? 'Actif';
    final statusColor = status == 'Actif' ? AppColors.success : AppColors.error;
    final statusIcon = status == 'Actif' ? Icons.check_circle : Icons.cancel;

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
                  _buildCompactDetailRow(Icons.apartment, 'Nom',
                      residence['name'] ?? 'Non défini', AppColors.primaryDark),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(
                      Icons.location_on,
                      'Adresse',
                      residence['address'] ?? 'Non définie',
                      AppColors.accentBlue),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(Icons.location_city, 'Ville',
                      residence['city'] ?? 'Non définie', AppColors.warning),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(Icons.person, 'Gérant',
                      residence['manager'] ?? 'Non défini', AppColors.info),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(
                      statusIcon, 'Statut', status, statusColor),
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
                  _buildCompactDetailRow(Icons.apartment, 'Nom',
                      residence['name'] ?? 'Non défini', AppColors.primaryDark),
                  _buildCompactDetailRow(
                      Icons.location_on,
                      'Adresse',
                      residence['address'] ?? 'Non définie',
                      AppColors.accentBlue),
                  _buildCompactDetailRow(Icons.location_city, 'Ville',
                      residence['city'] ?? 'Non définie', AppColors.warning),
                  _buildCompactDetailRow(Icons.person, 'Gérant',
                      residence['manager'] ?? 'Non défini', AppColors.info),
                  _buildCompactDetailRow(
                      statusIcon, 'Statut', status, statusColor),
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

  Widget _buildModernStatsSection(Map<String, dynamic> residence) {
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
                Icons.bar_chart,
                size: 10,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 6),
            const Text(
              'Statistiques',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _buildStatBadge(Icons.business, 'Bâtiments',
                '${residence['buildings'] ?? 0}', AppColors.accentBlue),
            _buildStatBadge(Icons.home, 'Appartements',
                '${residence['apartments'] ?? 0}', AppColors.primaryDark),
            _buildStatBadge(Icons.attach_money, 'Fonds',
                '${residence['fund'] ?? 0} DT', AppColors.success),
            _buildStatBadge(Icons.account_balance, 'Charges annuelles',
                '${residence['annualCharges'] ?? 0} DT', AppColors.warning),
          ],
        ),
      ],
    );
  }

  Widget _buildStatBadge(
      IconData icon, String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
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
              fontSize: 8,
              color: color.withOpacity(0.8),
            ),
          ),
        ],
      ),
    );
  }
}

class TimeoutException implements Exception {
  final String message;
  const TimeoutException(this.message);
}
