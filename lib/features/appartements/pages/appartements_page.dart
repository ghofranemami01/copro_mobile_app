import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/app_drawer.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class AppartementsPage extends StatefulWidget {
  const AppartementsPage({super.key});

  @override
  State<AppartementsPage> createState() => _AppartementsPageState();
}

class _AppartementsPageState extends State<AppartementsPage>
    with TickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final FirestoreService _firestoreService;
  late final AuthService _authService;
  late final AnimationController _animationController;
  late final ScrollController _scrollController;

  List<Map<String, dynamic>> _appartements = [];
  List<Map<String, dynamic>> _filteredAppartements = [];
  final Map<String, Map<String, dynamic>> _userLinksCache = {};

  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';

  String _searchQuery = '';
  bool _showSearchBar = false;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  List<String> _searchSuggestions = [];
  List<String> _availableBatiments = [];

  String? _selectedResidence;
  String? _selectedBatiment;
  String? _selectedStatut;

  List<String> _availableResidences = [];
  Map<String, int> _statutStats = {};

  @override
  void initState() {
    super.initState();
    _initializeControllers();
    _loadAppartements();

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
    _authService = AuthService();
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

  Future<void> _loadAppartements() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final user = _authService.currentUser;
      final userModel = await _firestoreService.getUser(user!.uid);
      final normalizedRole = userModel?.selectedRole.toLowerCase() ?? '';
      final isAdmin =
          normalizedRole == 'admin' || normalizedRole == 'administrateur';

      List<Map<String, dynamic>> appartements;

      if (isAdmin) {
        // Admin voit tous les appartements
        appartements = await _firestoreService.getAllApartments();
      } else {
        // Copropriétaire voit uniquement SES appartements (via user_appartements)
        appartements = await _getUserAppartements(user!.uid);
      }

      if (!mounted) return;

      await _loadUserLinksForAppartements(appartements);

      setState(() {
        _appartements = appartements;
        _filteredAppartements = appartements;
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

  Future<List<Map<String, dynamic>>> _getUserAppartements(String userId) async {
    final List<Map<String, dynamic>> appartements = [];
    final firestore = FirebaseFirestore.instance;

    try {
      // Récupérer les liens user-appartements
      final linksQuery = await firestore
          .collection('user_appartements')
          .where('userId', isEqualTo: userId)
          .where('actif', isEqualTo: true)
          .get();

      for (final linkDoc in linksQuery.docs) {
        final linkData = linkDoc.data();
        final appartementId = linkData['appartementId'];

        if (appartementId != null && appartementId.toString().isNotEmpty) {
          final aptDoc = await firestore
              .collection('appartements')
              .doc(appartementId.toString())
              .get();

          if (aptDoc.exists) {
            final data = aptDoc.data()!;
            data['id'] = aptDoc.id;
            data['linkId'] = linkDoc.id;
            data['relation'] = _getRelationLabel(linkData['roleOccupation']);
            data['userName'] = linkData['userName'];
            data['userEmail'] = linkData['userEmail'];
            data['roleOccupation'] = linkData['roleOccupation'];
            data['dateDebut'] = linkData['dateDebut'];
            appartements.add(data);
          }
        }
      }
    } catch (e) {
      print('Erreur chargement appartements utilisateur: $e');
    }

    return appartements;
  }

  String _getRelationLabel(String? roleOccupation) {
    switch (roleOccupation) {
      case 'COPROPRIETAIRE_OCCUPANT':
        return 'Propriétaire occupant';
      case 'COPROPRIETAIRE_BAILLEUR':
        return 'Propriétaire bailleur';
      case 'LOCATAIRE':
        return 'Locataire';
      default:
        return 'Occupant';
    }
  }

  Future<void> _loadUserLinksForAppartements(
      List<Map<String, dynamic>> appartements) async {
    final firestore = FirebaseFirestore.instance;

    for (var appartement in appartements) {
      final appartementId = appartement['id'];
      if (appartementId != null &&
          !_userLinksCache.containsKey(appartementId)) {
        try {
          final linksQuery = await firestore
              .collection('user_appartements')
              .where('appartementId', isEqualTo: appartementId)
              .where('actif', isEqualTo: true)
              .get();

          if (linksQuery.docs.isNotEmpty) {
            final linkData = linksQuery.docs.first.data();
            _userLinksCache[appartementId] = linkData;

            appartement['userName'] = linkData['userName'];
            appartement['userEmail'] = linkData['userEmail'];
            appartement['roleOccupation'] = linkData['roleOccupation'];
            appartement['dateDebut'] = linkData['dateDebut'];
            appartement['relation'] =
                _getRelationLabel(linkData['roleOccupation']);
          }
        } catch (e) {
          print('Erreur chargement lien pour $appartementId: $e');
        }
      }
    }
  }

  void _calculateStatistics() {
    _availableResidences = _appartements
        .map((a) => a['residenceDocId'] as String?)
        .whereType<String>()
        .where((r) => r.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    _availableBatiments = _appartements
        .map((a) => a['batimentDocId'] as String?)
        .whereType<String>()
        .where((b) => b.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    _statutStats = {
      'occupé': _appartements.where((a) => a['statut'] == 'occupé').length,
      'vacant': _appartements.where((a) => a['statut'] == 'vacant').length,
      'en_renovation':
          _appartements.where((a) => a['statut'] == 'en_renovation').length,
    };
  }

  void _updateSearchSuggestions() {
    if (_searchQuery.isEmpty) {
      _searchSuggestions = [];
      return;
    }

    final query = _searchQuery.toLowerCase();
    final suggestions = <String>{};

    for (var appartement in _appartements) {
      final numero = appartement['numero'] as String?;
      final residenceName = appartement['residenceName'] as String?;
      final batimentName = appartement['batimentName'] as String?;
      final userName =
          _userLinksCache[appartement['id']]?['userName'] as String?;

      if (numero?.toLowerCase().contains(query) ?? false) {
        suggestions.add(numero!);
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
      _filteredAppartements = _appartements.where((appartement) {
        final matchesSearch = _searchQuery.isEmpty ||
            [
              appartement['numero']?.toLowerCase() ?? '',
              appartement['residenceName']?.toLowerCase() ?? '',
              appartement['batimentName']?.toLowerCase() ?? '',
              _userLinksCache[appartement['id']]?['userName']?.toLowerCase() ??
                  '',
            ].any((field) => field.contains(_searchQuery.toLowerCase()));

        final matchesResidence = _selectedResidence == null ||
            appartement['residenceDocId'] == _selectedResidence;
        final matchesBatiment = _selectedBatiment == null ||
            appartement['batimentDocId'] == _selectedBatiment;
        final matchesStatut =
            _selectedStatut == null || appartement['statut'] == _selectedStatut;

        return matchesSearch &&
            matchesResidence &&
            matchesBatiment &&
            matchesStatut;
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
      _selectedStatut != null;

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
      _selectedStatut = null;
      _applyFilters();
    });
  }

  String _getStatutLabel(String statut) {
    switch (statut) {
      case 'occupé':
        return 'Occupé';
      case 'vacant':
        return 'Vacant';
      case 'en_renovation':
        return 'En rénovation';
      default:
        return statut;
    }
  }

  Color _getStatutColor(String statut) {
    switch (statut) {
      case 'occupé':
        return AppColors.success;
      case 'vacant':
        return AppColors.warning;
      case 'en_renovation':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    if (_isLoading) {
      return const LoadingScreen(message: 'Chargement des appartements...');
    }

    if (_hasError) {
      return ErrorScreen(
        message: _errorMessage,
        onRetry: _loadAppartements,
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
              title: 'Appartements',
              backgroundColor: AppColors.primaryDark,
              centerTitle: true,
              leading: IconButton(
                icon: const Icon(Icons.menu, color: Colors.white),
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              ),
              titleStyle: const TextStyle(
                color: AppColors.background,
                fontSize: 18,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
              actions: [
                if (_appartements.isNotEmpty) ...[
                  IconButton(
                    icon: Icon(_showSearchBar ? Icons.close : Icons.search),
                    onPressed: _toggleSearchBar,
                    color: AppColors.background,
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    onPressed: _loadAppartements,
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
                            'Rechercher par numéro, résidence, bâtiment, propriétaire...',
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
      body: _appartements.isEmpty
          ? _buildEmptyState(size)
          : Column(
              children: [
                _buildStatisticsHeader(),
                _buildResultsSummary(),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _loadAppartements,
                    color: AppColors.background,
                    child: _filteredAppartements.isEmpty
                        ? _buildNoResultsState(size)
                        : _buildAppartementsList(),
                  ),
                ),
              ],
            ),
    );
  }

  // Le reste du code (statistics header, stat cards, list, etc.) reste identique
  // ... (garder tout le code existant pour _buildStatisticsHeader, _buildStatCard,
  // _buildResultsSummary, _buildAppartementsList, _buildAppartementCard, etc.)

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
                  value: _appartements.length,
                  icon: Icons.apartment,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: 8),
                _buildStatCard(
                  label: 'Occupés',
                  value: _statutStats['occupé'] ?? 0,
                  icon: Icons.home,
                  color: AppColors.success,
                ),
                const SizedBox(width: 8),
                _buildStatCard(
                  label: 'Vacants',
                  value: _statutStats['vacant'] ?? 0,
                  icon: Icons.home_outlined,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 8),
                _buildStatCard(
                  label: 'Rénovation',
                  value: _statutStats['en_renovation'] ?? 0,
                  icon: Icons.build,
                  color: AppColors.error,
                ),
                const SizedBox(width: 8),
                _buildStatCard(
                  label: 'Résidences',
                  value: _availableResidences.length,
                  icon: Icons.apartment,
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
            '${_filteredAppartements.length} appartement${_filteredAppartements.length > 1 ? 's' : ''}',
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

  Widget _buildAppartementsList() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(12),
      itemCount: _filteredAppartements.length,
      itemBuilder: (context, index) {
        final appartement = _filteredAppartements[index];
        return _buildAppartementCard(appartement);
      },
    );
  }

  Widget _buildAppartementCard(Map<String, dynamic> appartement) {
    final statut = appartement['statut'] ?? 'vacant';
    final statutColor = _getStatutColor(statut);
    final statutLabel = _getStatutLabel(statut);
    final userName = appartement['userName'] ??
        _userLinksCache[appartement['id']]?['userName'] ??
        'Aucun occupant';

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
          onTap: () => _showAppartementDetailsDialog(appartement),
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
                          Icons.home,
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
                            'Appartement ${appartement['numero']}',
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
                                  userName,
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
                                  appartement['residenceName'] ??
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: statutColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        statutLabel,
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w500,
                          color: statutColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _buildStatChip(
                        Icons.business,
                        appartement['batimentName'] ?? 'Bâtiment',
                        'Bâtiment',
                        AppColors.accentBlue),
                    _buildStatChip(Icons.stairs, '${appartement['etage'] ?? 0}',
                        'Étage', AppColors.warning),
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
            Icons.home_outlined,
            size: size.width * 0.15,
            color: AppColors.textSecondary.withOpacity(0.3),
          ),
          SizedBox(height: size.height * 0.02),
          Text(
            'Aucun appartement',
            style: TextStyle(
              fontSize: size.width * 0.045,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Les appartements apparaîtront ici\nune fois ajoutés',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: size.width * 0.035,
              color: AppColors.textSecondary,
            ),
          ),
          SizedBox(height: size.height * 0.03),
          ElevatedButton.icon(
            onPressed: _loadAppartements,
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
            'Aucun appartement ne correspond à vos critères',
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

  // Garder _showAppartementDetailsDialog, _buildModernDetailSection,
  // _buildCompactDetailRow, _buildOccupantSection, _buildFeaturesSection
  // tels quels dans votre code existant...

  void _showAppartementDetailsDialog(Map<String, dynamic> appartement) {
    final statut = appartement['statut'] ?? 'vacant';
    final statutColor = _getStatutColor(statut);
    final statutLabel = _getStatutLabel(statut);
    final hasParking = appartement['hasParking'] ?? false;
    final hasAscenseur = appartement['hasAscenseur'] ?? false;
    final etage = appartement['etage'] ?? 0;
    final parkingIds = appartement['parkingIds'] as List? ?? [];
    final userName = appartement['userName'] ??
        _userLinksCache[appartement['id']]?['userName'] ??
        'Aucun occupant';
    final userEmail = appartement['userEmail'] ??
        _userLinksCache[appartement['id']]?['userEmail'] ??
        'Email non renseigné';
    final roleOccupation = appartement['roleOccupation'] ??
        _userLinksCache[appartement['id']]?['roleOccupation'] ??
        'Non spécifié';
    final dateDebut = appartement['dateDebut'] ??
        _userLinksCache[appartement['id']]?['dateDebut'] ??
        'Date non renseignée';

    String roleLabel;
    switch (roleOccupation) {
      case 'COPROPRIETAIRE_OCCUPANT':
        roleLabel = '🏠 Propriétaire occupant';
        break;
      case 'COPROPRIETAIRE_BAILLEUR':
        roleLabel = '🔑 Propriétaire bailleur';
        break;
      case 'LOCATAIRE':
        roleLabel = '📄 Locataire';
        break;
      case 'OCCUPANT_GRATUIT':
        roleLabel = '🎁 Occupant gratuit';
        break;
      default:
        roleLabel = roleOccupation;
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
                          Icons.home,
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
                            'Appartement ${appartement['numero']}',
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
                            userName,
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
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildModernDetailSection(
                          appartement, etage, statutLabel, statutColor),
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
                      _buildOccupantSection(
                          userName, userEmail, roleLabel, dateDebut),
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
                                Icons.settings,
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
                      _buildFeaturesSection(
                          hasParking, hasAscenseur, parkingIds),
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

  Widget _buildModernDetailSection(Map<String, dynamic> appartement, int etage,
      String statutLabel, Color statutColor) {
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
                  _buildCompactDetailRow(Icons.home, 'Numéro',
                      appartement['numero'] ?? 'N/A', AppColors.primaryDark),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(
                      Icons.apartment,
                      'Résidence',
                      appartement['residenceName'] ?? 'Non définie',
                      AppColors.accentBlue),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(
                      Icons.business,
                      'Bâtiment',
                      appartement['batimentName'] ?? 'Non défini',
                      AppColors.warning),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(
                      Icons.stairs, 'Étage', '$etage', AppColors.info),
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(
                      Icons.info, 'Statut', statutLabel, statutColor),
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
                  _buildCompactDetailRow(Icons.home, 'Numéro',
                      appartement['numero'] ?? 'N/A', AppColors.primaryDark),
                  _buildCompactDetailRow(
                      Icons.apartment,
                      'Résidence',
                      appartement['residenceName'] ?? 'Non définie',
                      AppColors.accentBlue),
                  _buildCompactDetailRow(
                      Icons.business,
                      'Bâtiment',
                      appartement['batimentName'] ?? 'Non défini',
                      AppColors.warning),
                  _buildCompactDetailRow(
                      Icons.stairs, 'Étage', '$etage', AppColors.info),
                  _buildCompactDetailRow(
                      Icons.info, 'Statut', statutLabel, statutColor),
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
      String userName, String userEmail, String roleLabel, String dateDebut) {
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
            Icons.person, 'Nom', userName, AppColors.primaryDark),
        const SizedBox(height: 4),
        _buildCompactDetailRow(
            Icons.email, 'Email', userEmail, AppColors.accentBlue),
        const SizedBox(height: 4),
        _buildCompactDetailRow(
            Icons.admin_panel_settings, 'Rôle', roleLabel, AppColors.warning),
        const SizedBox(height: 4),
        _buildCompactDetailRow(
            Icons.calendar_today, 'Depuis le', dateDebut, AppColors.info),
      ],
    );
  }

  Widget _buildFeaturesSection(
      bool hasParking, bool hasAscenseur, List parkingIds) {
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
                Icons.settings,
                size: 10,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 6),
            const Text(
              'Caractéristiques',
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
            _buildFeatureBadge(
                Icons.local_parking,
                'Parking',
                hasParking ? 'Oui' : 'Non',
                hasParking ? AppColors.success : AppColors.error),
            _buildFeatureBadge(
                Icons.elevator,
                'Ascenseur',
                hasAscenseur ? 'Oui' : 'Non',
                hasAscenseur ? AppColors.success : AppColors.error),
            if (parkingIds.isNotEmpty)
              _buildFeatureBadge(Icons.local_parking, 'Places parking',
                  '${parkingIds.length}', AppColors.accentBlue),
          ],
        ),
      ],
    );
  }

  Widget _buildFeatureBadge(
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
