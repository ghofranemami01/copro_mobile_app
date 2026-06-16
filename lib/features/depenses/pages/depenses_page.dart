import 'package:copro_mobile_app/data/models/depense_model.dart';
import 'package:flutter/material.dart';
import 'package:copro_mobile_app/features/depenses/services/depense_service.dart';
import 'package:copro_mobile_app/features/depenses/widgets/depense_card.dart';
import 'package:copro_mobile_app/features/depenses/widgets/depense_form.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/app_drawer.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';

class DepensesPage extends StatefulWidget {
  const DepensesPage({super.key});

  @override
  State<DepensesPage> createState() => _DepensesPageState();
}

class _DepensesPageState extends State<DepensesPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final DepenseService _service = DepenseService();

  // État
  List<DepenseModel> _depenses = [];
  bool _isLoading = true;
  String? _errorMessage;
  double _soldeCaisse = 0;
  double _montantEncaisse = 0;

  // Filtres
  String _searchQuery = '';
  DepenseStatut? _selectedStatut;
  DepenseCategorie? _selectedCategorie;
  int? _selectedAnnee;
  List<int> _availableYears = [];

  // Pagination
  int _currentPage = 1;
  int _pageSize = 10;

  // UI
  bool _showForm = false;
  DepenseModel? _editingDepense;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final depenses = await _service.getAll(
        statut: _selectedStatut,
        categorie: _selectedCategorie,
        annee: _selectedAnnee,
        search: _searchQuery,
      );
      final solde = await _service.getSoldeCaisse();

      if (!mounted) return;
      setState(() {
        _depenses = depenses;
        _soldeCaisse = solde.soldeCaisse;
        _montantEncaisse = solde.montantEncaisse;
        _availableYears = _service.computeAvailableYears(depenses);
        _currentPage = 1;
      });
    } catch (e) {
      if (mounted) setState(() => _errorMessage = 'Erreur chargement: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _refresh() => _loadAll();

  List<DepenseModel> get _filteredDepenses {
    var list = _depenses;
    if (_selectedStatut != null) {
      list = list.where((d) => d.statut == _selectedStatut).toList();
    }
    if (_selectedCategorie != null) {
      list = list.where((d) => d.categorie == _selectedCategorie).toList();
    }
    if (_searchQuery.isNotEmpty) {
      final term = _searchQuery.toLowerCase();
      list = list.where((d) =>
      d.libelle.toLowerCase().contains(term) ||
          (d.description?.toLowerCase().contains(term) ?? false) ||
          (d.beneficiaire?.toLowerCase().contains(term) ?? false)).toList();
    }
    return list;
  }

  List<DepenseModel> get _pagedDepenses {
    final filtered = _filteredDepenses;
    final start = (_currentPage - 1) * _pageSize;
    final end = start + _pageSize;
    if (filtered.length <= start) return [];
    return filtered.sublist(start, end > filtered.length ? filtered.length : end);
  }

  int get _totalPages {
    final count = _filteredDepenses.length;
    return count == 0 ? 1 : ((count - 1) ~/ _pageSize) + 1;
  }

  DepenseStats get _stats => _service.computeStats(_depenses);

  // Actions
  Future<void> _showDeleteConfirmation(DepenseModel depense) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la dépense'),
        content: Text('Voulez-vous vraiment supprimer "${depense.libelle}" ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _service.delete(depense.id!);
      await _refresh();
    }
  }

  Future<void> _showMarquerPayeeDialog(DepenseModel depense) async {
    DateTime selectedDate = DateTime.now();
    DepenseModePaiement selectedMode = DepenseModePaiement.virement;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            title: const Text('Marquer comme payée'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: const Text('Date de paiement'),
                  subtitle: Text('${selectedDate.day}/${selectedDate.month}/${selectedDate.year}'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (date != null) setStateDialog(() => selectedDate = date);
                  },
                ),
                DropdownButtonFormField<DepenseModePaiement>(
                  value: selectedMode,
                  decoration: const InputDecoration(
                    labelText: 'Mode de paiement',
                    border: OutlineInputBorder(),
                  ),
                  items: DepenseModePaiement.values.map((mode) {
                    return DropdownMenuItem(
                      value: mode,
                      child: Text(DEPENSE_MODE_PAIEMENT_LABELS[mode]!),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) setStateDialog(() => selectedMode = value);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(context);
                  try {
                    await _service.marquerPayee(
                      id: depense.id!,
                      dateReelle: selectedDate,
                      modePaiement: selectedMode,
                    );
                    await _refresh();
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(e.toString())),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                child: const Text('Confirmer'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showAnnulerDialog(DepenseModel depense) async {
    final motifController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Annuler la dépense'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Motif de l'annulation :"),
            const SizedBox(height: 8),
            TextField(
              controller: motifController,
              decoration: const InputDecoration(
                hintText: 'Expliquez pourquoi...',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          ElevatedButton(
            onPressed: () async {
              if (motifController.text.isNotEmpty) {
                Navigator.pop(context);
                await _service.annuler(id: depense.id!, motif: motifController.text);
                await _refresh();
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
  }

  Future<void> _showDetailDialog(DepenseModel depense) async {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Container(
          width: MediaQuery.of(context).size.width * 0.9,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.75,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primaryDark, AppColors.primaryLight],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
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
                      child: Center(
                        child: Icon(
                          depense.categorieIcon,
                          color: AppColors.primaryDark,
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
                            depense.libelle,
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
                              const Icon(Icons.category, size: 10, color: Colors.white70),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  depense.categorieLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white70, fontSize: 11),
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
              // Content
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Montant principal
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.primaryDark.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            const Text(
                              'Montant',
                              style: TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              depense.formattedMontant,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Informations
                      _buildInfoSection(depense),
                      const SizedBox(height: 16),
                      // Dates
                      _buildDatesSection(depense),
                      const SizedBox(height: 16),
                      // Description
                      if (depense.description != null && depense.description!.isNotEmpty)
                        _buildDescriptionSection(depense),
                    ],
                  ),
                ),
              ),
              // Actions
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: Colors.grey.shade200)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Fermer'),
                    ),
                    const SizedBox(width: 8),
                    if (_editingDepense == null)
                      TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                          setState(() {
                            _editingDepense = depense;
                            _showForm = true;
                          });
                        },
                        child: const Text('Modifier'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoSection(DepenseModel depense) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primaryDark.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.info_outline, size: 16, color: AppColors.primaryDark),
              ),
              const SizedBox(width: 8),
              const Text(
                'Informations',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildInfoRow('Statut', depense.statutLabel, depense.statutColor),
          _buildInfoRow('Bénéficiaire', depense.beneficiaire ?? '—'),
          _buildInfoRow('Mode de paiement', depense.modePaiementLabel ?? '—'),
        ],
      ),
    );
  }

  Widget _buildDatesSection(DepenseModel depense) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primaryDark.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.calendar_today, size: 16, color: AppColors.primaryDark),
              ),
              const SizedBox(width: 8),
              const Text(
                'Dates',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildInfoRow('Date prévue', depense.formattedDatePrevue),
          if (depense.dateReelle != null)
            _buildInfoRow('Date réelle', depense.formattedDateReelle, Colors.green),
        ],
      ),
    );
  }

  Widget _buildDescriptionSection(DepenseModel depense) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primaryDark.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.description, size: 16, color: AppColors.primaryDark),
              ),
              const SizedBox(width: 8),
              const Text(
                'Description',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            depense.description!,
            style: const TextStyle(fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, [Color? color]) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: (color ?? AppColors.primaryDark).withOpacity(0.05),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 12,
                  color: color ?? AppColors.textPrimary,
                  fontWeight: color != null ? FontWeight.w500 : FontWeight.normal,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const LoadingScreen(message: 'Chargement des dépenses...');
    }

    if (_errorMessage != null) {
      return ErrorScreen(message: _errorMessage!, onRetry: _refresh);
    }

    final stats = _stats;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: AppDrawer(
        userName: '',
        userEmail: '',
        userRole: '',
        onLogout: () => Navigator.pushReplacementNamed(context, '/login'),
        adminMode: true,
      ),
      appBar: CustomAppBar(
        title: 'Dépenses',
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _refresh,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            // Header avec gradient
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primaryDark, AppColors.primaryLight],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.receipt, color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Gestion des dépenses',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${_depenses.length} dépenses',
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    _buildCompactStat('Payé', stats.totalPaye.toInt(), Colors.green),
                    _buildCompactStat('Engagé', stats.totalEngage.toInt(), Colors.orange),
                    _buildCompactStat('Prévu', stats.totalPrevu.toInt(), Colors.blue),
                  ],
                ),
              ),
            ),

            // Solde de caisse
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: _soldeCaisse >= 0 ? Colors.green.shade50 : Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _soldeCaisse >= 0 ? Colors.green.shade200 : Colors.red.shade200,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Solde disponible', style: TextStyle(fontWeight: FontWeight.w500)),
                    Text(
                      '${_soldeCaisse.toStringAsFixed(2)} DT',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: _soldeCaisse >= 0 ? Colors.green.shade700 : Colors.red.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Barre de recherche
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: TextField(
                  decoration: InputDecoration(
                    hintText: 'Rechercher une dépense...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        setState(() {
                          _searchQuery = '';
                          _currentPage = 1;
                        });
                      },
                    )
                        : null,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onChanged: (value) => setState(() {
                    _searchQuery = value;
                    _currentPage = 1;
                  }),
                ),
              ),
            ),

            // Filtres
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip('Tous', null, _selectedStatut == null),
                      const SizedBox(width: 8),
                      ...DepenseStatut.values.map((statut) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _buildFilterChip(
                          DEPENSE_STATUT_LABELS[statut]!,
                          statut,
                          _selectedStatut == statut,
                        ),
                      )),
                    ],
                  ),
                ),
              ),
            ),

            if (_searchQuery.isNotEmpty || _selectedStatut != null || _selectedCategorie != null || _selectedAnnee != null)
              SliverToBoxAdapter(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => setState(() {
                      _searchQuery = '';
                      _selectedStatut = null;
                      _selectedCategorie = null;
                      _selectedAnnee = null;
                      _currentPage = 1;
                    }),
                    icon: const Icon(Icons.clear, size: 16),
                    label: const Text('Réinitialiser', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ),



            // Liste des dépenses
            if (_filteredDepenses.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.receipt_outlined, size: 64, color: Colors.grey.shade300),
                      const SizedBox(height: 16),
                      const Text('Aucune dépense', style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                      (context, index) {
                    final depense = _pagedDepenses[index];
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: DepenseCard(
                        depense: depense,
                        onTap: () => _showDetailDialog(depense),
                        onEdit: () {
                          setState(() {
                            _editingDepense = depense;
                            _showForm = true;
                          });
                        },
                        onDelete: () => _showDeleteConfirmation(depense),
                        onMarquerPayee: (depense.statut == DepenseStatut.engagee || depense.statut == DepenseStatut.prevue)
                            ? () => _showMarquerPayeeDialog(depense)
                            : null,
                        onAnnuler: (depense.statut != DepenseStatut.payee && depense.statut != DepenseStatut.annulee)
                            ? () => _showAnnulerDialog(depense)
                            : null,
                      ),
                    );
                  },
                  childCount: _pagedDepenses.length,
                ),
              ),

            if (_totalPages > 1)
              SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Text('Afficher', style: TextStyle(fontSize: 12)),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey.shade300),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: DropdownButton<int>(
                              value: _pageSize,
                              underline: const SizedBox(),
                              items: const [
                                DropdownMenuItem(value: 10, child: Text('10')),
                                DropdownMenuItem(value: 20, child: Text('20')),
                                DropdownMenuItem(value: 50, child: Text('50')),
                              ],
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() {
                                    _pageSize = value;
                                    _currentPage = 1;
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.chevron_left),
                            onPressed: _currentPage > 1 ? () => setState(() => _currentPage--) : null,
                          ),
                          Text(
                            'Page $_currentPage / $_totalPages',
                            style: const TextStyle(fontSize: 12),
                          ),
                          IconButton(
                            icon: const Icon(Icons.chevron_right),
                            onPressed: _currentPage < _totalPages ? () => setState(() => _currentPage++) : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

            const SliverToBoxAdapter(child: SizedBox(height: 80)),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactStat(String label, int value, Color color) {
    return Container(
      margin: const EdgeInsets.only(left: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value.toString(),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color),
          ),
          Text(label, style: const TextStyle(fontSize: 8, color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, dynamic value, bool isSelected) {
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setState(() {
        _selectedStatut = value;
        _currentPage = 1;
      }),
      backgroundColor: Colors.white,
      selectedColor: AppColors.primaryDark.withOpacity(0.1),
      checkmarkColor: AppColors.primaryDark,
      labelStyle: TextStyle(
        color: isSelected ? AppColors.primaryDark : AppColors.textSecondary,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        fontSize: 13,
      ),
      shape: StadiumBorder(
        side: BorderSide(
          color: isSelected ? AppColors.primaryDark : Colors.grey.shade300,
          width: 1,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    );
  }
}