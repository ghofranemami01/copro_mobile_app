import 'package:flutter/material.dart';
import '../../../data/models/charge_model.dart';
import '../../../features/charges/services/charge_service.dart';
import '../../../core/constants/app_constants.dart';
import '../../../shared/widgets/custom_app_bar.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/loading_screen.dart';
import '../../../shared/widgets/error_screen.dart';
import '../widgets/charge_detail_modal.dart';
import 'charge_repartition_page.dart';

class ChargesPage extends StatefulWidget {
  const ChargesPage({super.key});

  @override
  State<ChargesPage> createState() => _ChargesPageState();
}

class _ChargesPageState extends State<ChargesPage> with TickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final ChargeService _chargeService;
  late final AnimationController _animationController;

  List<ChargeModel> _charges = [];
  List<ChargeModel> _filteredCharges = [];
  bool _isLoading = true;
  bool _hasError = false;
  String _searchQuery = '';
  ChargeType? _selectedType;

  @override
  void initState() {
    super.initState();
    _chargeService = ChargeService();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _loadCharges();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadCharges() async {
    setState(() => _isLoading = true);
    try {
      final charges = await _chargeService.getAllCharges();
      setState(() {
        _charges = charges;
        _filteredCharges = charges;
        _isLoading = false;
        _animationController.forward();
      });
    } catch (e) {
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  void _applyFilters() {
    setState(() {
      _filteredCharges = _charges.where((charge) {
        final matchesSearch = _searchQuery.isEmpty ||
            charge.libelle.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            (charge.description?.toLowerCase().contains(_searchQuery.toLowerCase()) ?? false);
        final matchesType = _selectedType == null || charge.type == _selectedType;
        return matchesSearch && matchesType;
      }).toList();
    });
  }

  void _clearFilters() {
    setState(() {
      _searchQuery = '';
      _selectedType = null;
      _applyFilters();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const LoadingScreen(message: 'Chargement des charges...');
    if (_hasError) return ErrorScreen(message: 'Erreur de chargement', onRetry: _loadCharges);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: AppDrawer(
        userName: '', userEmail: '', userRole: '',
        onLogout: () => Navigator.pushReplacementNamed(context, '/login'),
        adminMode: true,
      ),
      appBar: CustomAppBar(
        title: 'Charges',
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _loadCharges,
          ),
        ],
      ),
      body: CustomScrollView(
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
                          'Gestion des charges',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_charges.length} charges',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  // Stats compactes
                  _buildCompactStat('Fixes',
                      _charges.where((c) => c.type == ChargeType.fixe).length,
                      Colors.green),
                  _buildCompactStat('Travaux',
                      _charges.where((c) => c.type == ChargeType.travaux).length,
                      Colors.orange),
                  _buildCompactStat('Variables',
                      _charges.where((c) => c.type == ChargeType.variable).length,
                      Colors.cyan),
                ],
              ),
            ),
          ),

          // Barre de recherche
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Rechercher une charge...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: _clearFilters,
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
                onChanged: (v) {
                  _searchQuery = v;
                  _applyFilters();
                },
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
                    _buildFilterChip('Tous', null, AppColors.primaryDark),
                    const SizedBox(width: 8),
                    _buildFilterChip('Fixes', ChargeType.fixe, AppColors.success),
                    const SizedBox(width: 8),
                    _buildFilterChip('Travaux', ChargeType.travaux, AppColors.warning),
                    const SizedBox(width: 8),
                    _buildFilterChip('Variables', ChargeType.variable, AppColors.accentBlue),
                  ],
                ),
              ),
            ),
          ),

          if (_searchQuery.isNotEmpty || _selectedType != null)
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

          // Liste des charges
          if (_filteredCharges.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.receipt_outlined, size: 64, color: Colors.grey.shade300),
                    const SizedBox(height: 16),
                    Text(
                      _searchQuery.isNotEmpty ? 'Aucun résultat' : 'Aucune charge',
                      style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
                    ),
                    if (_searchQuery.isNotEmpty || _selectedType != null) ...[
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: _clearFilters,
                        icon: const Icon(Icons.clear, size: 16),
                        label: const Text('Effacer les filtres'),
                      ),
                    ],
                  ],
                ),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                    (context, index) {
                  final charge = _filteredCharges[index];
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: _buildChargeCard(charge),
                  );
                },
                childCount: _filteredCharges.length,
              ),
            ),

          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
    );
  }

  Widget _buildCompactStat(String label, int count, Color color) {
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
            count.toString(),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 8, color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, ChargeType? type, Color color) {
    final isSelected = _selectedType == type;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setState(() {
        _selectedType = type;
        _applyFilters();
      }),
      backgroundColor: Colors.white,
      selectedColor: color.withOpacity(0.1),
      checkmarkColor: color,
      labelStyle: TextStyle(
        color: isSelected ? color : AppColors.textSecondary,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        fontSize: 13,
      ),
      shape: StadiumBorder(
        side: BorderSide(color: isSelected ? color : Colors.grey.shade300, width: 1),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    );
  }

  Widget _buildChargeCard(ChargeModel charge) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showChargeDetails(charge),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: charge.typeColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(charge.typeIcon, color: charge.typeColor, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            charge.libelle,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${charge.montant.toStringAsFixed(2)} DT / ${charge.uniteMontant.toLowerCase()}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: charge.statutColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        charge.statutLabel,
                        style: TextStyle(
                          fontSize: 10,
                          color: charge.statutColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _buildInfoChip(Icons.category, charge.categorie, Colors.blue),
                    _buildInfoChip(Icons.calendar_today, charge.formattedDateDebut, Colors.grey),
                    if (charge.dateFin != null)
                      _buildInfoChip(Icons.event, 'Fin: ${charge.formattedDateFin}', Colors.grey),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 10, color: color),
          ),
        ],
      ),
    );
  }

  void _showChargeDetails(ChargeModel charge) {
    showDialog(
      context: context,
      builder: (context) => ChargeDetailModal(
        charge: charge,
        onViewRepartition: () {
          Navigator.pop(context);
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => ChargeRepartitionPage(chargeId: charge.id)),
          );
        },
      ),
    );
  }
}