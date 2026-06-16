import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/data/models/reunion_model.dart';
import 'package:copro_mobile_app/data/models/user_model.dart';
import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:copro_mobile_app/features/reunions/services/reunion_service.dart';
import 'package:copro_mobile_app/features/reunions/widgets/reunion_card.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/app_drawer.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

enum ReunionSortOption {
  dateDesc,
  dateAsc,
  titleAsc,
  titleDesc,
  participantsDesc,
  statut,
}

enum ParticipantScope {
  all,
  building,
}

class ReunionsPage extends StatefulWidget {
  const ReunionsPage({super.key});

  @override
  State<ReunionsPage> createState() => _ReunionsPageState();
}

class _ReunionsPageState extends State<ReunionsPage>
    with TickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final ReunionService _reunionService;
  late final FirestoreService _firestoreService;
  late final AuthService _authService;
  late final AnimationController _animationController;

  List<ReunionModel> _reunions = [];
  List<ReunionModel> _filteredReunions = [];

  bool _isLoading = true;
  bool _hasError = false;
  bool _isAdmin = false;

  Map<String, dynamic> _stats = {
    'aVenir': 0,
    'enCours': 0,
    'terminees': 0,
    'annulees': 0,
  };

  ReunionStatut? _selectedStatut;
  String _searchQuery = '';
  ReunionSortOption _sortOption = ReunionSortOption.dateDesc;

  int _currentPage = 1;
  int _pageSize = 10;

  bool _showCreateForm = false;
  String? _editingReunionId;

  final _formKey = GlobalKey<FormState>();
  final _titreController = TextEditingController();
  final _lieuController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _quorumController = TextEditingController();

  ReunionType _selectedType = ReunionType.agOrdinaire;
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedHeureDebut = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _selectedHeureFin = const TimeOfDay(hour: 11, minute: 0);

  final List<PointOdjModel> _ordreDuJour = [];
  final _pointTitreController = TextEditingController();
  int? _pointDuree;
  bool _pointVote = false;

  List<UserModel> _users = [];
  final List<String> _selectedParticipants = [];

  ParticipantScope _participantScope = ParticipantScope.all;
  String? _selectedBuildingFilter;
  String _participantSearch = '';
  bool _showParticipantList = true;

  @override
  void initState() {
    super.initState();
    _reunionService = ReunionService();
    _firestoreService = FirestoreService();
    _authService = AuthService();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _bootstrap();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _titreController.dispose();
    _lieuController.dispose();
    _descriptionController.dispose();
    _quorumController.dispose();
    _pointTitreController.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    await Future.wait([
      _checkUserRole(),
      _loadUsers(),
      _loadReunions(),
    ]);
  }

  Future<void> _checkUserRole() async {
    final user = await _authService.getCurrentUserModel();
    if (!mounted) return;
    setState(() {
      _isAdmin = user?.selectedRole == 'ADMIN' ||
          user?.selectedRole == 'Administrateur';
    });
  }

  Future<void> _loadReunions() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _hasError = false;
      });
    }

    try {
      final reunions = await _reunionService.getAllReunions();
      final stats = await _reunionService.getReunionStats();
      if (!mounted) return;
      setState(() {
        _reunions = reunions;
        _stats = stats;
      });
      _applyFiltersAndSorting();
      _animationController.forward(from: 0);
    } catch (_) {
      if (!mounted) return;
      setState(() => _hasError = true);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadUsers() async {
    try {
      final users = await _firestoreService.getAllUsers();
      if (!mounted) return;
      setState(() => _users = users);
    } catch (_) {
      // Keep silent: user list is optional for display mode.
    }
  }

  List<String> get _availableBuildings {
    final values = _users
        .map((u) => (u.building ?? '').trim())
        .where((b) => b.isNotEmpty)
        .toSet()
        .toList();
    values.sort();
    return values;
  }

  List<UserModel> get _visibleParticipants {
    Iterable<UserModel> list = _users;

    if (_participantScope == ParticipantScope.building &&
        (_selectedBuildingFilter ?? '').trim().isNotEmpty) {
      final selected = _selectedBuildingFilter!.trim();
      list = list.where((u) => (u.building ?? '').trim() == selected);
    }

    final search = _participantSearch.trim().toLowerCase();
    if (search.isNotEmpty) {
      list = list.where((u) {
        final name = (u.fullName ?? '').toLowerCase();
        final mail = u.email.toLowerCase();
        final role = u.selectedRole.toLowerCase();
        final apt = (u.apartmentNumber ?? '').toLowerCase();
        final building = (u.building ?? '').toLowerCase();
        return name.contains(search) ||
            mail.contains(search) ||
            role.contains(search) ||
            apt.contains(search) ||
            building.contains(search);
      });
    }

    return list.toList();
  }

  bool get _allVisibleSelected {
    final visible = _visibleParticipants;
    if (visible.isEmpty) return false;
    return visible.every((u) => _selectedParticipants.contains(u.uid));
  }

  ReunionModel? get _nextReunion {
    final now = DateTime.now();
    final next = _reunions
        .where((r) =>
            r.statut == ReunionStatut.planifiee &&
            r.date.isAfter(now.subtract(const Duration(days: 1))))
        .toList();
    if (next.isEmpty) return null;
    next.sort((a, b) => a.date.compareTo(b.date));
    return next.first;
  }

  int get _totalPages {
    if (_filteredReunions.isEmpty) return 1;
    return ((_filteredReunions.length - 1) ~/ _pageSize) + 1;
  }

  List<ReunionModel> get _pagedReunions {
    final start = (_currentPage - 1) * _pageSize;
    if (start >= _filteredReunions.length) return [];
    final end = (start + _pageSize).clamp(0, _filteredReunions.length);
    return _filteredReunions.sublist(start, end);
  }

  void _applyFiltersAndSorting() {
    final filtered = _reunions.where((reunion) {
      final query = _searchQuery.toLowerCase();
      final matchesSearch = query.isEmpty ||
          reunion.titre.toLowerCase().contains(query) ||
          reunion.lieu.toLowerCase().contains(query) ||
          reunion.typeLabel.toLowerCase().contains(query);

      final matchesStatut =
          _selectedStatut == null || reunion.statut == _selectedStatut;
      return matchesSearch && matchesStatut;
    }).toList();

    filtered.sort((a, b) {
      switch (_sortOption) {
        case ReunionSortOption.dateDesc:
          return b.date.compareTo(a.date);
        case ReunionSortOption.dateAsc:
          return a.date.compareTo(b.date);
        case ReunionSortOption.titleAsc:
          return a.titre.toLowerCase().compareTo(b.titre.toLowerCase());
        case ReunionSortOption.titleDesc:
          return b.titre.toLowerCase().compareTo(a.titre.toLowerCase());
        case ReunionSortOption.participantsDesc:
          return b.participants.length.compareTo(a.participants.length);
        case ReunionSortOption.statut:
          return a.statut.index.compareTo(b.statut.index);
      }
    });

    if (!mounted) return;
    setState(() {
      _filteredReunions = filtered;
      if (_currentPage > _totalPages) {
        _currentPage = _totalPages;
      }
    });
  }

  void _setPage(int page) {
    if (page < 1 || page > _totalPages) return;
    setState(() => _currentPage = page);
  }

  void _setPageSize(int size) {
    setState(() {
      _pageSize = size;
      _currentPage = 1;
    });
  }

  void _addOdjPoint() {
    final title = _pointTitreController.text.trim();
    if (title.isEmpty) return;

    setState(() {
      _ordreDuJour.add(
        PointOdjModel(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          titre: title,
          dureeMinutes: _pointDuree,
          necessiteVote: _pointVote,
        ),
      );
      _pointTitreController.clear();
      _pointDuree = null;
      _pointVote = false;
    });
  }

  void _removeOdjPoint(String id) {
    setState(() {
      _ordreDuJour.removeWhere((p) => p.id == id);
    });
  }

  void _toggleParticipant(String userId) {
    setState(() {
      if (_selectedParticipants.contains(userId)) {
        _selectedParticipants.remove(userId);
      } else {
        _selectedParticipants.add(userId);
      }
    });
  }

  void _toggleAllVisibleParticipants() {
    final visibleIds = _visibleParticipants.map((u) => u.uid).toSet();
    if (visibleIds.isEmpty) return;

    setState(() {
      if (_allVisibleSelected) {
        _selectedParticipants.removeWhere(visibleIds.contains);
      } else {
        for (final id in visibleIds) {
          if (!_selectedParticipants.contains(id)) {
            _selectedParticipants.add(id);
          }
        }
      }
    });
  }

  void _startCreateForm() {
    setState(() {
      _editingReunionId = null;
      _selectedType = ReunionType.agOrdinaire;
      _selectedDate = DateTime.now();
      _selectedHeureDebut = const TimeOfDay(hour: 9, minute: 0);
      _selectedHeureFin = const TimeOfDay(hour: 11, minute: 0);
      _titreController.clear();
      _lieuController.clear();
      _descriptionController.clear();
      _quorumController.text = '50';
      _ordreDuJour.clear();
      _selectedParticipants.clear();
      _pointTitreController.clear();
      _pointDuree = null;
      _pointVote = false;
      _participantScope = ParticipantScope.all;
      _selectedBuildingFilter = null;
      _participantSearch = '';
      _showParticipantList = true;
      _showCreateForm = true;
    });
  }

  void _startEditForm(ReunionModel reunion) {
    setState(() {
      _editingReunionId = reunion.id;
      _selectedType = reunion.type;
      _selectedDate = reunion.date;
      _selectedHeureDebut =
          _parseTime(reunion.heureDebut) ?? const TimeOfDay(hour: 9, minute: 0);
      _selectedHeureFin =
          _parseTime(reunion.heureFin) ?? const TimeOfDay(hour: 11, minute: 0);
      _titreController.text = reunion.titre;
      _lieuController.text = reunion.lieu;
      _descriptionController.text = reunion.description ?? '';
      _quorumController.text = (reunion.quorum ?? 50).toString();
      _ordreDuJour
        ..clear()
        ..addAll(reunion.ordreDuJour);
      _selectedParticipants
        ..clear()
        ..addAll(reunion.participants.map((p) => p.userId));
      _participantScope = ParticipantScope.all;
      _selectedBuildingFilter = null;
      _participantSearch = '';
      _showParticipantList = true;
      _showCreateForm = true;
    });
  }

  Future<void> _saveReunion() async {
    if (!_formKey.currentState!.validate()) return;

    final startDate = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedHeureDebut.hour,
      _selectedHeureDebut.minute,
    );

    final heureDebut =
        '${_selectedHeureDebut.hour.toString().padLeft(2, '0')}:${_selectedHeureDebut.minute.toString().padLeft(2, '0')}';
    final heureFin =
        '${_selectedHeureFin.hour.toString().padLeft(2, '0')}:${_selectedHeureFin.minute.toString().padLeft(2, '0')}';

    final participants = _users
        .where((u) => _selectedParticipants.contains(u.uid))
        .map(
          (u) => ParticipantReunionModel(
            userId: u.uid,
            nom: u.fullName ?? u.email.split('@').first,
            role: u.selectedRole,
            present: false,
          ),
        )
        .toList();

    final quorum = int.tryParse(_quorumController.text.trim());

    setState(() => _isLoading = true);

    try {
      if (_editingReunionId == null) {
        final reunion = ReunionModel(
          titre: _titreController.text.trim(),
          type: _selectedType,
          statut: ReunionStatut.planifiee,
          date: startDate,
          heureDebut: heureDebut,
          heureFin: heureFin,
          lieu: _lieuController.text.trim(),
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          ordreDuJour: List<PointOdjModel>.from(_ordreDuJour),
          participants: participants,
          quorum: quorum,
          createdAt: DateTime.now(),
        );
        await _reunionService.createReunion(reunion);
        _showSnackBar('Réunion créée avec succès', Colors.green);
      } else {
        await _reunionService.updateReunion(_editingReunionId!, {
          'titre': _titreController.text.trim(),
          'type': _selectedType.name == 'agOrdinaire'
              ? 'AG_ORDINAIRE'
              : _selectedType.name == 'agExtraordinaire'
                  ? 'AG_EXTRAORDINAIRE'
                  : _selectedType.name.toUpperCase(),
          'date': Timestamp.fromDate(startDate),
          'heureDebut': heureDebut,
          'heureFin': heureFin,
          'lieu': _lieuController.text.trim(),
          'description': _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          'ordre_du_jour': _ordreDuJour.map((p) => p.toMap()).toList(),
          'participants': participants.map((p) => p.toMap()).toList(),
          'quorum': quorum,
        });
        _showSnackBar('Réunion modifiée avec succès', Colors.blue);
      }

      setState(() {
        _showCreateForm = false;
      });
      await _loadReunions();
    } catch (_) {
      _showSnackBar('Erreur lors de l enregistrement', Colors.red);
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteReunion(ReunionModel reunion) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la réunion'),
        content: Text('Voulez-vous vraiment supprimer "${reunion.titre}" ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirmed != true || reunion.id == null) return;

    setState(() => _isLoading = true);
    try {
      await _reunionService.supprimerReunion(reunion.id!);
      _showSnackBar('Réunion supprimée', Colors.red);
      await _loadReunions();
    } catch (_) {
      _showSnackBar('Erreur lors de la suppression', Colors.red);
      setState(() => _isLoading = false);
    }
  }

  TimeOfDay? _parseTime(String? value) {
    if (value == null || !value.contains(':')) return null;
    final parts = value.split(':');
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  String _formatDate(DateTime date) => DateFormat('dd/MM/yyyy').format(date);

  String _sortLabel(ReunionSortOption option) {
    switch (option) {
      case ReunionSortOption.dateDesc:
        return 'Date (récentes)';
      case ReunionSortOption.dateAsc:
        return 'Date (anciennes)';
      case ReunionSortOption.titleAsc:
        return 'Titre (A-Z)';
      case ReunionSortOption.titleDesc:
        return 'Titre (Z-A)';
      case ReunionSortOption.participantsDesc:
        return 'Participants';
      case ReunionSortOption.statut:
        return 'Statut';
    }
  }

  String _getTypeLabel(ReunionType type) {
    switch (type) {
      case ReunionType.agOrdinaire:
        return 'AG Ordinaire';
      case ReunionType.agExtraordinaire:
        return 'AG Extraordinaire';
      case ReunionType.conseil:
        return 'Conseil Syndical';
      case ReunionType.technique:
        return 'Réunion Technique';
      case ReunionType.autre:
        return 'Autre';
    }
  }

  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const LoadingScreen(message: 'Chargement des réunions...');
    }

    if (_hasError) {
      return ErrorScreen(
        message: 'Erreur de chargement des réunions',
        onRetry: _loadReunions,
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
      appBar: CustomAppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        title: 'Gestion des réunions',
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _loadReunions,
          ),
          if (_isAdmin)
            IconButton(
              icon: Icon(
                _showCreateForm ? Icons.close : Icons.add,
                color: Colors.white,
              ),
              onPressed: () {
                if (_showCreateForm) {
                  setState(() => _showCreateForm = false);
                } else {
                  _startCreateForm();
                }
              },
            ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        child: _showCreateForm ? _buildCreateEditForm() : _buildListView(),
      ),
    );
  }

  Widget _buildListView() {
    return RefreshIndicator(
      onRefresh: _loadReunions,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
        children: [
          _buildKpiSection(),
          const SizedBox(height: 12),
          _buildFilterSection(),
          const SizedBox(height: 12),
          if (_filteredReunions.isEmpty)
            _buildEmptyState()
          else ...[
            Text(
              '${_filteredReunions.length} réunion(s) trouvée(s)',
              style: TextStyle(
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            ..._pagedReunions.map(
              (reunion) => ReunionCard(
                reunion: reunion,
                onTap: () async {
                  if (reunion.id == null) return;
                  await Navigator.pushNamed(context, '/reunions/${reunion.id}');
                  await _loadReunions();
                },
                onEdit: _isAdmin ? () => _startEditForm(reunion) : null,
                onDelete: _isAdmin ? () => _deleteReunion(reunion) : null,
              ),
            ),
            _buildPaginationControls(),
          ],
        ],
      ),
    );
  }

  Widget _buildKpiSection() {
    final prochaine = _nextReunion;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              _buildStatCard(
                'Planifiées',
                '${_stats['aVenir'] ?? 0}',
                Icons.schedule,
                Colors.blue,
              ),
              _buildStatCard(
                'En cours',
                '${_stats['enCours'] ?? 0}',
                Icons.play_circle,
                Colors.orange,
              ),
              _buildStatCard(
                'Terminées',
                '${_stats['terminees'] ?? 0}',
                Icons.check_circle,
                Colors.green,
              ),
              _buildStatCard(
                'Annulées',
                '${_stats['annulees'] ?? 0}',
                Icons.cancel,
                Colors.red,
              ),
            ],
          ),
          const SizedBox(height: 10),
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: prochaine == null
                  ? Colors.grey.shade100
                  : AppColors.primaryDark.withOpacity(0.07),
              borderRadius: BorderRadius.circular(12),
            ),
            child: prochaine == null
                ? const Text(
                    'Aucune prochaine réunion planifiée',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Prochaine réunion',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        prochaine.titre,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_formatDate(prochaine.date)} • ${prochaine.heureDebut} • ${prochaine.lieu}',
                        style: TextStyle(
                          color: Colors.grey.shade700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterSection() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          TextField(
            decoration: InputDecoration(
              hintText: 'Rechercher une réunion...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        setState(() => _searchQuery = '');
                        _applyFiltersAndSorting();
                      },
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              filled: true,
              fillColor: Colors.grey.shade100,
            ),
            onChanged: (value) {
              setState(() => _searchQuery = value);
              _applyFiltersAndSorting();
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<ReunionSortOption>(
                  value: _sortOption,
                  decoration: InputDecoration(
                    labelText: 'Tri',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  items: ReunionSortOption.values
                      .map(
                        (option) => DropdownMenuItem(
                          value: option,
                          child: Text(
                            _sortLabel(option),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _sortOption = value);
                    _applyFiltersAndSorting();
                  },
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 110,
                child: DropdownButtonFormField<int>(
                  value: _pageSize,
                  decoration: InputDecoration(
                    labelText: 'Page',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  items: const [5, 10, 20, 50]
                      .map(
                        (size) => DropdownMenuItem(
                          value: size,
                          child: Text('$size'),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      _setPageSize(value);
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildStatusFilterChip(
                  label: 'Toutes',
                  selected: _selectedStatut == null,
                  onTap: () {
                    setState(() => _selectedStatut = null);
                    _applyFiltersAndSorting();
                  },
                ),
                _buildStatusFilterChip(
                  label: 'Planifiées',
                  selected: _selectedStatut == ReunionStatut.planifiee,
                  onTap: () {
                    setState(() => _selectedStatut = ReunionStatut.planifiee);
                    _applyFiltersAndSorting();
                  },
                ),
                _buildStatusFilterChip(
                  label: 'En cours',
                  selected: _selectedStatut == ReunionStatut.enCours,
                  onTap: () {
                    setState(() => _selectedStatut = ReunionStatut.enCours);
                    _applyFiltersAndSorting();
                  },
                ),
                _buildStatusFilterChip(
                  label: 'Terminées',
                  selected: _selectedStatut == ReunionStatut.terminee,
                  onTap: () {
                    setState(() => _selectedStatut = ReunionStatut.terminee);
                    _applyFiltersAndSorting();
                  },
                ),
                _buildStatusFilterChip(
                  label: 'Annulées',
                  selected: _selectedStatut == ReunionStatut.annulee,
                  onTap: () {
                    setState(() => _selectedStatut = ReunionStatut.annulee);
                    _applyFiltersAndSorting();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(Icons.event_busy, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 12),
          Text(
            'Aucune réunion trouvée',
            style: TextStyle(
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Ajustez les filtres, le tri ou créez une nouvelle réunion.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade500),
          ),
          if (_isAdmin) ...[
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _startCreateForm,
              icon: const Icon(Icons.add),
              label: const Text('Créer une réunion'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPaginationControls() {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Text(
            'Page $_currentPage/$_totalPages',
            style: TextStyle(
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          IconButton(
            onPressed:
                _currentPage > 1 ? () => _setPage(_currentPage - 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            onPressed: _currentPage < _totalPages
                ? () => _setPage(_currentPage + 1)
                : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }

  Widget _buildCreateEditForm() {
    final isEditing = _editingReunionId != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => setState(() => _showCreateForm = false),
                ),
                const SizedBox(width: 6),
                Text(
                  isEditing ? 'Modifier la réunion' : 'Nouvelle réunion',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildFormSection(
              icon: Icons.info_outline,
              title: 'Informations générales',
              child: Column(
                children: [
                  TextFormField(
                    controller: _titreController,
                    decoration: const InputDecoration(
                      labelText: 'Titre *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) =>
                        (value == null || value.trim().isEmpty)
                            ? 'Champ requis'
                            : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<ReunionType>(
                    value: _selectedType,
                    decoration: const InputDecoration(
                      labelText: 'Type de réunion *',
                      border: OutlineInputBorder(),
                    ),
                    items: ReunionType.values
                        .map(
                          (type) => DropdownMenuItem(
                            value: type,
                            child: Text(_getTypeLabel(type)),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedType = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _lieuController,
                    decoration: const InputDecoration(
                      labelText: 'Lieu *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) =>
                        (value == null || value.trim().isEmpty)
                            ? 'Champ requis'
                            : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descriptionController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _buildFormSection(
              icon: Icons.schedule,
              title: 'Planification',
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _pickerTile(
                          icon: Icons.calendar_today,
                          label: 'Date',
                          value: _formatDate(_selectedDate),
                          onTap: () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: _selectedDate,
                              firstDate: DateTime.now()
                                  .subtract(const Duration(days: 1)),
                              lastDate:
                                  DateTime.now().add(const Duration(days: 730)),
                            );
                            if (date != null) {
                              setState(() => _selectedDate = date);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _pickerTile(
                          icon: Icons.access_time,
                          label: 'Début',
                          value: _selectedHeureDebut.format(context),
                          onTap: () async {
                            final time = await showTimePicker(
                              context: context,
                              initialTime: _selectedHeureDebut,
                            );
                            if (time != null) {
                              setState(() => _selectedHeureDebut = time);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _pickerTile(
                          icon: Icons.timelapse,
                          label: 'Fin',
                          value: _selectedHeureFin.format(context),
                          onTap: () async {
                            final time = await showTimePicker(
                              context: context,
                              initialTime: _selectedHeureFin,
                            );
                            if (time != null) {
                              setState(() => _selectedHeureFin = time);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _quorumController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Quorum (%)',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) return null;
                      final parsed = int.tryParse(value.trim());
                      if (parsed == null || parsed < 0 || parsed > 100) {
                        return 'Valeur entre 0 et 100';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _buildFormSection(
              icon: Icons.list_alt,
              title: 'Ordre du jour',
              child: Column(
                children: [
                  if (_ordreDuJour.isEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Aucun point ajouté',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ),
                  ..._ordreDuJour.map(
                    (point) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  point.titre,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${point.dureeMinutes ?? 0} min${point.necessiteVote ? ' • Vote' : ''}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _removeOdjPoint(point.id),
                            color: Colors.red,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _pointTitreController,
                          decoration: const InputDecoration(
                            hintText: 'Nouveau point',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 72,
                        child: TextField(
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            hintText: 'min',
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (value) {
                            _pointDuree = int.tryParse(value);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: _pointVote,
                          title: const Text('Nécessite un vote'),
                          onChanged: (value) {
                            setState(() => _pointVote = value ?? false);
                          },
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: _addOdjPoint,
                        icon: const Icon(Icons.add),
                        label: const Text('Ajouter'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _buildFormSection(
              icon: Icons.people_alt,
              title: 'Participants (${_selectedParticipants.length})',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Tous'),
                          selected: _participantScope == ParticipantScope.all,
                          onSelected: (_) {
                            setState(() {
                              _participantScope = ParticipantScope.all;
                              _selectedBuildingFilter = null;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Par bâtiment'),
                          selected:
                              _participantScope == ParticipantScope.building,
                          onSelected: (_) {
                            setState(
                              () =>
                                  _participantScope = ParticipantScope.building,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  if (_participantScope == ParticipantScope.building)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: DropdownButtonFormField<String>(
                        value: _selectedBuildingFilter,
                        decoration: const InputDecoration(
                          labelText: 'Bâtiment',
                          border: OutlineInputBorder(),
                        ),
                        items: _availableBuildings
                            .map(
                              (building) => DropdownMenuItem(
                                value: building,
                                child: Text(building),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          setState(() => _selectedBuildingFilter = value);
                        },
                      ),
                    ),
                  const SizedBox(height: 8),
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Rechercher participant...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onChanged: (value) {
                      setState(() => _participantSearch = value);
                    },
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        '${_visibleParticipants.length} visible(s)',
                        style: TextStyle(
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: _toggleAllVisibleParticipants,
                        icon: Icon(
                          _allVisibleSelected
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                        ),
                        label: Text(
                          _allVisibleSelected
                              ? 'Tout désélectionner'
                              : 'Tout sélectionner',
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          _showParticipantList
                              ? Icons.expand_less
                              : Icons.expand_more,
                        ),
                        onPressed: () {
                          setState(
                            () => _showParticipantList = !_showParticipantList,
                          );
                        },
                      ),
                    ],
                  ),
                  if (_showParticipantList)
                    Container(
                      constraints: const BoxConstraints(maxHeight: 260),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _visibleParticipants.length,
                        itemBuilder: (context, index) {
                          final user = _visibleParticipants[index];
                          final selected =
                              _selectedParticipants.contains(user.uid);
                          return CheckboxListTile(
                            value: selected,
                            dense: true,
                            title: Text(
                              user.fullName ?? user.email.split('@').first,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${user.selectedRole}${(user.building ?? '').isEmpty ? '' : ' • ${user.building}'}${(user.apartmentNumber ?? '').isEmpty ? '' : ' • Apt ${user.apartmentNumber}'}',
                            ),
                            onChanged: (_) => _toggleParticipant(user.uid),
                          );
                        },
                      ),
                    ),
                  if (_selectedParticipants.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _users
                            .where((u) => _selectedParticipants.contains(u.uid))
                            .map(
                              (u) => Chip(
                                label: Text(
                                  u.fullName ?? u.email.split('@').first,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onDeleted: () => _toggleParticipant(u.uid),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _showCreateForm = false),
                    child: const Text('Annuler'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _saveReunion,
                    icon: Icon(isEditing ? Icons.save : Icons.add_circle),
                    label: Text(isEditing ? 'Mettre à jour' : 'Créer'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryDark,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildFormSection({
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppColors.primaryDark),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _pickerTile({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade400),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: Colors.grey.shade700),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.grey.shade700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusFilterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: AppColors.primaryDark.withOpacity(0.15),
        checkmarkColor: AppColors.primaryDark,
      ),
    );
  }

  Widget _buildStatCard(
      String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                color: Colors.grey,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
