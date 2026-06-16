import 'package:flutter/material.dart';

import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/data/models/travail_model.dart';
import 'package:copro_mobile_app/features/travaux/pages/nouveau_travail_page.dart';
import 'package:copro_mobile_app/features/travaux/pages/travail_detail_page.dart';
import 'package:copro_mobile_app/features/travaux/services/travail_service.dart';
import 'package:copro_mobile_app/features/travaux/widgets/travail_card.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/app_drawer.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';

class TravauxPage extends StatefulWidget {
  const TravauxPage({super.key});

  @override
  State<TravauxPage> createState() => _TravauxPageState();
}

class _TravauxPageState extends State<TravauxPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TravailService _service = TravailService();
  final AuthService _authService = AuthService();
  final TextEditingController _searchController = TextEditingController();

  List<TravailModel> _travaux = [];
  Map<String, dynamic> _stats = {};
  bool _isLoading = true;
  String? _errorMessage;

  bool _isAdmin = false;
  String? _userId;

  String _searchQuery = '';
  TravailStatut? _selectedStatut;
  TravailCategorie? _selectedCategorie;

  // Scope params, stored for refresh
  String? _scopeResidenceId;
  String? _scopeDemandeurId;

  bool _isAdminRole(List<String> roles) =>
      roles.any((r) => r == 'admin' || r == 'administrateur');

  bool _isResidenceManagerRole(List<String> roles) => roles.any((r) =>
  r == 'president' ||
      r == 'président' ||
      r == 'tresorier' ||
      r == 'trésorier');

  bool _isCoproOrTenantRole(List<String> roles) => roles.any((r) =>
  r == 'copropriétaire' || r == 'coproprietaire' || r == 'locataire');

  @override
  void initState() {
    super.initState();
    _loadContextAndData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadContextAndData() async {
    try {
      final user = await _authService.getCurrentUserModel();
      final roles =
          user?.roles.map((role) => role.toLowerCase()).toList() ?? [];

      if (!mounted) return;

      final isAdmin = _isAdminRole(roles);
      final residenceId =
      user?.residence.isNotEmpty == true ? user!.residence : null;
      final shouldScopeToUser = !isAdmin && _isCoproOrTenantRole(roles);
      final shouldScopeToResidence =
          !isAdmin && !shouldScopeToUser && _isResidenceManagerRole(roles);

      setState(() {
        _userId = user?.uid;
        _isAdmin = isAdmin;
        _scopeResidenceId = shouldScopeToResidence ? residenceId : null;
        _scopeDemandeurId = shouldScopeToUser ? user?.uid : null;
      });

      await _loadTravaux();
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Erreur chargement contexte: $e';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadTravaux() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final travaux = await _service.getAllTravaux(
        residenceId: _scopeResidenceId,
        demandeurId: _scopeDemandeurId,
      );
      final stats = await _service.getStats(residenceId: _scopeResidenceId);
      if (!mounted) return;
      setState(() {
        _travaux = travaux;
        _stats = stats;
      });
    } catch (e) {
      if (mounted) setState(() => _errorMessage = 'Erreur chargement: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _refresh() => _loadTravaux();

  Future<void> _openNewWorkRequest() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const NouveauTravailPage()),
    );
    if (created == true) await _refresh();
  }

  List<TravailModel> get _filteredTravaux {
    return _travaux.where((travail) {
      final search = _searchQuery.toLowerCase();
      final matchesSearch = _searchQuery.isEmpty ||
          travail.titre.toLowerCase().contains(search) ||
          travail.description.toLowerCase().contains(search) ||
          (travail.demandeurNom?.toLowerCase().contains(search) ?? false) ||
          (travail.residenceNom?.toLowerCase().contains(search) ?? false);
      final matchesStatut =
          _selectedStatut == null || travail.statut == _selectedStatut;
      final matchesCategorie =
          _selectedCategorie == null || travail.categorie == _selectedCategorie;
      return matchesSearch && matchesStatut && matchesCategorie;
    }).toList();
  }

  bool get _hasFilters =>
      _searchQuery.isNotEmpty ||
          _selectedStatut != null ||
          _selectedCategorie != null;

  void _clearFilters() {
    setState(() {
      _searchQuery = '';
      _selectedStatut = null;
      _selectedCategorie = null;
      _searchController.clear();
    });
  }

  bool _canDelete(TravailModel travail) {
    final isOwner = _userId != null && travail.demandeurId == _userId;
    return _isAdmin || (isOwner && travail.statut == TravailStatut.enAttente);
  }

  // ── Dialogs ──────────────────────────────────────────────────────────────

  Future<void> _showApproveDialog(TravailModel travail) async {
    final coutController = TextEditingController(
      text: travail.coutEstime?.toStringAsFixed(0) ?? '',
    );
    DateTime? datePrevue = travail.dateSouhaitee ?? DateTime.now();

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('Approuver le travail'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: coutController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Coût estimé (DT)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Date prévue'),
                  subtitle: Text(_formatDate(datePrevue)),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: datePrevue ?? DateTime.now(),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (date != null) setStateDialog(() => datePrevue = date);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final user = await _authService.getCurrentUserModel();
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  await _service.approuverTravail(
                    id: travail.id,
                    approbateurId: user?.uid ?? '',
                    approbateurNom: user?.fullName ?? 'Administrateur',
                    coutEstime: double.tryParse(coutController.text),
                    datePrevue: datePrevue,
                  );
                  await _refresh();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Approuver'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showRejectDialog(TravailModel travail) async {
    final motifController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Rejeter le travail'),
        content: TextField(
          controller: motifController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Motif du rejet',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (motifController.text.trim().isEmpty) return;
              final user = await _authService.getCurrentUserModel();
              if (!context.mounted) return;
              Navigator.pop(context);
              await _service.rejeterTravail(
                id: travail.id,
                approbateurId: user?.uid ?? '',
                approbateurNom: user?.fullName ?? 'Administrateur',
                motif: motifController.text.trim(),
              );
              await _refresh();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Rejeter'),
          ),
        ],
      ),
    );
  }

  Future<void> _showFinishDialog(TravailModel travail) async {
    final coutController = TextEditingController(
      text: travail.coutEstime?.toStringAsFixed(0) ?? '',
    );
    final notesController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Terminer le travail'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: coutController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Coût réel (DT)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notes (optionnel)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              final cout = double.tryParse(coutController.text);
              if (cout == null || cout <= 0) return;
              Navigator.pop(context);
              await _service.terminerTravail(
                id: travail.id,
                coutReel: cout,
                notes: notesController.text.trim().isEmpty
                    ? null
                    : notesController.text.trim(),
              );
              await _refresh();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: const Text('Terminer'),
          ),
        ],
      ),
    );
  }

  Future<void> _showCancelDialog(TravailModel travail) async {
    final motifController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Annuler le travail'),
        content: TextField(
          controller: motifController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: "Motif de l'annulation",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (motifController.text.trim().isEmpty) return;
              Navigator.pop(context);
              await _service.annulerTravail(
                  travail.id, motifController.text.trim());
              await _refresh();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteWork(TravailModel travail) async {
    await _service.deleteTravail(travail.id);
    await _refresh();
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '—';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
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
        title: 'Gestion des travaux',
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _refresh,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openNewWorkRequest,
        backgroundColor: AppColors.primaryDark,
        icon: const Icon(Icons.add),
        label: const Text('Demander'),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const LoadingScreen(message: 'Chargement des travaux...');
    }

    if (_errorMessage != null && _travaux.isEmpty) {
      return ErrorScreen(
        message: _errorMessage!,
        onRetry: _refresh,
      );
    }

    final travaux = _filteredTravaux;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: CustomScrollView(
        slivers: [
          // ── Header compact avec stats sur une ligne ──
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primaryDark, AppColors.primaryLight],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.construction,
                        color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Gestion des travaux',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_stats['total'] ?? 0} demandes',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // ✅ Statistiques sur une seule ligne (compact)
                  ..._buildCompactStats(),
                ],
              ),
            ),
          ),

          // ── Recherche ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Rechercher un travail...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: _clearFilters,
                  )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (value) => setState(() => _searchQuery = value),
              ),
            ),
          ),

          // ── Filtres (Statut et Catégorie) ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: _buildFilterDropdown<TravailStatut?>(
                      value: _selectedStatut,
                      hint: 'Statut',
                      items: [
                        const DropdownMenuItem<TravailStatut?>(
                          value: null,
                          child: Text('Tous'),
                        ),
                        ...TravailStatut.values.map(
                              (statut) => DropdownMenuItem<TravailStatut?>(
                            value: statut,
                            child: Text(travailStatutLabels[statut]!),
                          ),
                        ),
                      ],
                      onChanged: (value) =>
                          setState(() => _selectedStatut = value),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildFilterDropdown<TravailCategorie?>(
                      value: _selectedCategorie,
                      hint: 'Catégorie',
                      items: [
                        const DropdownMenuItem<TravailCategorie?>(
                          value: null,
                          child: Text('Toutes'),
                        ),
                        ...TravailCategorie.values.map(
                              (categorie) => DropdownMenuItem<TravailCategorie?>(
                            value: categorie,
                            child: Text(travailCategorieLabels[categorie]!),
                          ),
                        ),
                      ],
                      onChanged: (value) =>
                          setState(() => _selectedCategorie = value),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_hasFilters)
            SliverToBoxAdapter(
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _clearFilters,
                  icon: const Icon(Icons.clear, size: 16),
                  label: const Text('Réinitialiser', style: TextStyle(fontSize: 12)),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  ),
                ),
              ),
            ),

          const SliverToBoxAdapter(child: SizedBox(height: 8)),

          // ── Liste ──
          if (travaux.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.construction_outlined,
                      size: 64,
                      color: AppColors.textSecondary.withOpacity(0.3),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Aucun travail trouvé',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                    (context, index) {
                  final travail = travaux[index];
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: TravailCard(
                      travail: travail,
                      isAdmin: _isAdmin,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TravailDetailPage(
                              travailId: travail.id,
                              isAdmin: _isAdmin,
                              userId: _userId,
                            ),
                          ),
                        );
                      },
                      onApprouver:
                      _isAdmin && travail.statut == TravailStatut.enAttente
                          ? () => _showApproveDialog(travail)
                          : null,
                      onRejeter:
                      _isAdmin && travail.statut == TravailStatut.enAttente
                          ? () => _showRejectDialog(travail)
                          : null,
                      onDemarrer:
                      _isAdmin && travail.statut == TravailStatut.approuve
                          ? () async {
                        await _service.demarrerTravail(travail.id);
                        await _refresh();
                      }
                          : null,
                      onTerminer:
                      _isAdmin && travail.statut == TravailStatut.enCours
                          ? () => _showFinishDialog(travail)
                          : null,
                      onAnnuler: _isAdmin &&
                          (travail.statut == TravailStatut.enAttente ||
                              travail.statut == TravailStatut.approuve)
                          ? () => _showCancelDialog(travail)
                          : null,
                      onSupprimer: _canDelete(travail)
                          ? () => _deleteWork(travail)
                          : null,
                    ),
                  );
                },
                childCount: travaux.length,
              ),
            ),

          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
    );
  }

  // ✅ Widget pour les filtres dropdown
  Widget _buildFilterDropdown<T>({
    required T value,
    required String hint,
    required List<DropdownMenuItem<T>> items,
    required void Function(T?) onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(10),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          hint: Text(hint, style: const TextStyle(fontSize: 13)),
          items: items,
          onChanged: onChanged,
          style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
        ),
      ),
    );
  }

  // ✅ Statistiques compactes sur une seule ligne
  List<Widget> _buildCompactStats() {
    final statsItems = [
      {'label': 'Attente', 'value': _stats['enAttente'] ?? 0, 'color': Colors.orange},
      {'label': 'Cours', 'value': _stats['enCours'] ?? 0, 'color': Colors.purple},
      {'label': 'Terminé', 'value': _stats['termine'] ?? 0, 'color': Colors.green},
    ];

    return statsItems.map((stat) {
      return Container(
        margin: const EdgeInsets.only(left: 8),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: (stat['color'] as Color).withOpacity(0.2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${stat['value']}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: stat['color'] as Color,
              ),
            ),
            Text(
              stat['label'] as String,
              style: const TextStyle(fontSize: 8, color: Colors.white70),
            ),
          ],
        ),
      );
    }).toList();
  }
}