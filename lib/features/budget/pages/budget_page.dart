import 'package:copro_mobile_app/data/models/budget_model.dart';
import 'package:copro_mobile_app/features/budget/providers/budget_provider.dart';
import 'package:copro_mobile_app/features/budget/widgets/budget_category_bar.dart';
import 'package:copro_mobile_app/features/budget/widgets/budget_line_item.dart';
import 'package:copro_mobile_app/features/budget/widgets/budget_monthly_table.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/app_drawer.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
class BudgetPage extends StatefulWidget {
  const BudgetPage({super.key});

  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> with TickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final BudgetProvider _provider;
  late final TabController _tabController;
  final _authService = AuthService();
  final _firestoreService = FirestoreService();

  @override
  void initState() {
    super.initState();
    _provider = BudgetProvider();
    _provider.debugDepenses();
    _loadBudgetWithResidence();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_onTabChanged);
  }

  Future<void> _loadBudgetWithResidence() async {
    try {
      final user = _authService.currentUser;
      if (user != null) {
        final userModel = await _firestoreService.getUser(user.uid);
        if (userModel != null && mounted) {
          await _provider.loadBudget(residenceId: userModel.residence);
        }
      }
    } catch (e) {
      debugPrint('Erreur lors du chargement du budget: $e');
      _provider.loadBudget();
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _provider.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) {
      final tab = _tabController.index == 0
          ? 'dashboard'
          : _tabController.index == 1
          ? 'mensuel'
          : 'lignes';
      _provider.setActiveTab(tab);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Scaffold(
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
          title: 'Budget',
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.menu, color: Colors.white),
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          ),
          actions: [
            Consumer<BudgetProvider>(
              builder: (context, provider, child) {
                return Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: provider.selectedYear,
                      dropdownColor: AppColors.primaryDark,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      icon: const Icon(Icons.arrow_drop_down, color: Colors.white),
                      items: provider.availableYears.map((year) {
                        return DropdownMenuItem(
                          value: year,
                          child: Text(year.toString()),
                        );
                      }).toList(),
                      onChanged: (year) {
                        if (year != null) provider.changeYear(year);
                      },
                    ),
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.refresh, color: Colors.white),
              onPressed: () => _provider.refresh(),
            ),
          ],
        ),
        body: Consumer<BudgetProvider>(
          builder: (context, provider, child) {
            if (provider.isLoading) {
              return const LoadingScreen(message: 'Chargement du budget...');
            }

            if (provider.errorMessage != null && provider.lignes.isEmpty) {
              return ErrorScreen(
                message: provider.errorMessage!,
                onRetry: () => provider.refresh(),
              );
            }

            return Column(
              children: [
                // Onglets
                Container(
                  color: Colors.white,
                  child: TabBar(
                    controller: _tabController,
                    labelColor: AppColors.primaryDark,
                    unselectedLabelColor: AppColors.textSecondary,
                    indicatorColor: AppColors.primaryDark,
                    indicatorSize: TabBarIndicatorSize.label,
                    tabs: const [
                      Tab(text: 'Tableau de bord', icon: Icon(Icons.dashboard, size: 18)),
                      Tab(text: 'Vue mensuelle', icon: Icon(Icons.calendar_month, size: 18)),
                      Tab(text: 'Lignes', icon: Icon(Icons.list, size: 18)),
                    ],
                  ),
                ),
                Expanded(
                  child: IndexedStack(
                    index: _tabController.index,
                    children: [
                      _buildDashboardTab(provider),
                      _buildMonthlyTab(provider),
                      _buildLinesTab(provider),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ==========================================================================
  // DASHBOARD TAB
  // ==========================================================================

  Widget _buildDashboardTab(BudgetProvider provider) {
    final summary = provider.resume;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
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
                  child: const Icon(Icons.trending_up, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Suivi budgétaire',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Année ${provider.selectedYear}',
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                _buildCompactStat('Recettes', summary.montantEncaisse.toInt(), Colors.green),
                _buildCompactStat('Dépenses', summary.depensesReelles.toInt(), Colors.red),
                _buildCompactStat('Solde', summary.soldeAvecReport.toInt(),
                    summary.soldeAvecReport >= 0 ? Colors.green : Colors.red),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Cartes KPI
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: MediaQuery.of(context).size.width < 700 ? 2 : 3,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.3,
            children: [
              _buildKpiCard(
                title: summary.excedentReporte > 0
                    ? 'Excédent N-1'
                    : summary.deficitReporte > 0
                    ? 'Déficit N-1'
                    : 'Report N-1',
                value: summary.excedentReporte > 0
                    ? '+${summary.excedentReporte.toStringAsFixed(0)} DT'
                    : summary.deficitReporte > 0
                    ? '-${summary.deficitReporte.toStringAsFixed(0)} DT'
                    : '0 DT',
                icon: Icons.assignment_returned,
                color: summary.excedentReporte > 0
                    ? Colors.green
                    : summary.deficitReporte > 0
                    ? Colors.red
                    : Colors.grey,
              ),
              _buildKpiCard(
                title: 'Budget prévu',
                value: '${summary.montantPrevu.toStringAsFixed(0)} DT',
                icon: Icons.account_balance,
                color: AppColors.primaryDark,
              ),
              _buildKpiCard(
                title: 'Encaissé',
                value: '${summary.montantEncaisse.toStringAsFixed(0)} DT',
                icon: Icons.payments,
                color: Colors.green,
                progress: summary.tauxEncaissement,
              ),
              _buildKpiCard(
                title: 'Reste à encaisser',
                value: '${summary.resteAEncaisser.toStringAsFixed(0)} DT',
                icon: Icons.hourglass_empty,
                color: Colors.orange,
              ),
              _buildKpiCard(
                title: 'Dépenses payées',
                value: '${summary.depensesReelles.toStringAsFixed(0)} DT',
                icon: Icons.trending_down,
                color: Colors.red,
                progress: summary.tauxConsommation,
              ),
              _buildKpiCard(
                title: 'Solde en caisse',
                value: summary.soldeAvecReport.toStringAsFixed(0),
                icon: Icons.account_balance_wallet,
                color: summary.soldeAvecReport >= 0 ? Colors.green : Colors.red,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Reports
          _buildReportsCard(provider, summary),
          const SizedBox(height: 16),

          // Flux
          _buildCashFlowCard(provider),
          const SizedBox(height: 16),

          // Catégories
          _buildCategoriesCard(provider),
          const SizedBox(height: 16),
        ],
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

  Widget _buildKpiCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    double? progress,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.15)),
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
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const Spacer(),
              if (progress != null)
                Text(
                  '${progress.toStringAsFixed(0)}%',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress / 100,
                backgroundColor: Colors.grey.shade200,
                color: color,
                minHeight: 4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReportsCard(BudgetProvider provider, dynamic  summary) {
    return Container(
      padding: const EdgeInsets.all(16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Reports d\'exercice',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildReportBadge(
                  label: 'Report N-1',
                  value: summary.excedentReporte > 0
                      ? '+${summary.excedentReporte.toStringAsFixed(0)} DT'
                      : summary.deficitReporte > 0
                      ? '-${summary.deficitReporte.toStringAsFixed(0)} DT'
                      : '0 DT',
                  color: summary.excedentReporte > 0
                      ? Colors.green
                      : summary.deficitReporte > 0
                      ? Colors.red
                      : Colors.grey,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildReportBadge(
                  label: 'Arriérés',
                  value: '${summary.resteAEncaisserN_1.toStringAsFixed(0)} DT',
                  color: Colors.orange,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildReportBadge(
                  label: 'À reporter',
                  value: '${summary.resteAReporter.toStringAsFixed(0)} DT',
                  color: Colors.blue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReportBadge({required String label, required String value, required Color color}) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Column(
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  Widget _buildCashFlowCard(BudgetProvider provider) {
    final summary = provider.resume;
    final isWide = MediaQuery.of(context).size.width > 700;

    if (isWide) {
      return Row(
        children: [
          Expanded(child: _buildCashFlowSection('Recettes', [
            _buildFlowItem('Cotisations attendues', summary.recettesAttendues, Colors.blue),
            _buildFlowItem('Encaissé', summary.montantEncaisse, Colors.green),
            _buildFlowItem('Reste à encaisser', summary.resteAEncaisser, Colors.orange),
            _buildProgressItem("Taux d'encaissement", summary.tauxEncaissement, Colors.green),
          ])),
          const SizedBox(width: 12),
          Expanded(child: _buildCashFlowSection('Dépenses', [
            _buildFlowItem('Budget prévu', summary.montantPrevu, Colors.blue),
            _buildFlowItem('Dépenses payées', summary.depensesReelles, Colors.red),
            _buildFlowItem('Écart budgétaire', summary.ecartBudgetaire,
                summary.ecartBudgetaire >= 0 ? Colors.green : Colors.red),
            _buildProgressItem('Taux de consommation', summary.tauxConsommation,
                summary.tauxConsommation <= 70 ? Colors.green : Colors.orange),
          ])),
        ],
      );
    }

    return Column(
      children: [
        _buildCashFlowSection('Recettes', [
          _buildFlowItem('Cotisations attendues', summary.recettesAttendues, Colors.blue),
          _buildFlowItem('Encaissé', summary.montantEncaisse, Colors.green),
          _buildFlowItem('Reste à encaisser', summary.resteAEncaisser, Colors.orange),
          _buildProgressItem("Taux d'encaissement", summary.tauxEncaissement, Colors.green),
        ]),
        const SizedBox(height: 12),
        _buildCashFlowSection('Dépenses', [
          _buildFlowItem('Budget prévu', summary.montantPrevu, Colors.blue),
          _buildFlowItem('Dépenses payées', summary.depensesReelles, Colors.red),
          _buildFlowItem('Écart budgétaire', summary.ecartBudgetaire,
              summary.ecartBudgetaire >= 0 ? Colors.green : Colors.red),
          _buildProgressItem('Taux de consommation', summary.tauxConsommation,
              summary.tauxConsommation <= 70 ? Colors.green : Colors.orange),
        ]),
      ],
    );
  }

  Widget _buildCashFlowSection(String title, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildFlowItem(String label, double value, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(fontSize: 12)),
            ],
          ),
          Text(
            '${value.toStringAsFixed(0)} DT',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressItem(String label, double value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
            Text('${value.toStringAsFixed(0)}%', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: value / 100,
            backgroundColor: Colors.grey.shade200,
            color: color,
            minHeight: 4,
          ),
        ),
      ],
    );
  }

  Widget _buildCategoriesCard(BudgetProvider provider) {
    return FutureBuilder<Map<BudgetCategorie, Map<String, double>>>(
      future: provider.getStatsByCategorie(),
      builder: (context, snap) {
        if (!snap.hasData || snap.data!.isEmpty) {
          return const SizedBox.shrink();
        }

        return Container(
          padding: const EdgeInsets.all(16),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Consommation par catégorie',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              ...snap.data!.entries.map((entry) => BudgetCategoryBar(
                categorie: entry.key,
                prevu: entry.value['prevu']!,
                reel: entry.value['reel']!,
                count: 0,
              )),
            ],
          ),
        );
      },
    );
  }

  // ==========================================================================
  // MONTHLY TAB
  // ==========================================================================

  Widget _buildMonthlyTab(BudgetProvider provider) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Container(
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
        child: BudgetMonthlyTable(data: provider.ventilation),
      ),
    );
  }

  // ==========================================================================
  // LINES TAB
  // ==========================================================================

  Widget _buildLinesTab(BudgetProvider provider) {
    return Column(
      children: [
        // Filtres
        Container(
          padding: const EdgeInsets.all(12),
          color: Colors.white,
          child: Column(
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildFilterChip('Tous', provider.typeFilter == null, () {
                    provider.setTypeFilter(null);
                  }),
                  _buildFilterChip('Dépenses', provider.typeFilter == LigneType.depense, () {
                    provider.setTypeFilter(LigneType.depense);
                  }),
                  _buildFilterChip('Recettes', provider.typeFilter == LigneType.recette, () {
                    provider.setTypeFilter(LigneType.recette);
                  }),
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildFilterChip('Toutes', provider.categorieFilter == null, () {
                      provider.setCategorieFilter(null);
                    }),
                    ...BudgetCategorie.values.map((cat) => _buildFilterChip(
                      BUDGET_CATEGORIE_LABELS[cat]!,
                      provider.categorieFilter == cat,
                          () => provider.setCategorieFilter(cat),
                    )),
                  ],
                ),
              ),
              if (provider.typeFilter != null || provider.categorieFilter != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextButton(
                    onPressed: provider.resetFilters,
                    child: const Text('Réinitialiser'),
                  ),
                ),
            ],
          ),
        ),

        // Liste
        Expanded(
          child: provider.filteredLignes.isEmpty
              ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.receipt_outlined, size: 64, color: Colors.grey.shade300),
                const SizedBox(height: 16),
                const Text('Aucune ligne budgétaire'),
              ],
            ),
          )
              : ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: provider.pagedLignes.length,
            itemBuilder: (context, index) {
              final ligne = provider.pagedLignes[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: BudgetLineItem(
                  ligne: ligne,
                  onEdit: null,
                  onDelete: null,
                ),
              );
            },
          ),
        ),

        // Pagination
        if (provider.totalPages > 1) _buildPagination(provider),
      ],
    );
  }

  Widget _buildFilterChip(String label, bool selected, VoidCallback onPressed) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onPressed(),
      backgroundColor: Colors.white,
      selectedColor: AppColors.primaryDark.withOpacity(0.1),
      checkmarkColor: AppColors.primaryDark,
      labelStyle: TextStyle(
        color: selected ? AppColors.primaryDark : AppColors.textSecondary,
        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
        fontSize: 13,
      ),
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppColors.primaryDark : Colors.grey.shade300,
          width: 1,
        ),
      ),
    );
  }

  Widget _buildPagination(BudgetProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
      ),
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
                  value: provider.pageSize,
                  underline: const SizedBox(),
                  items: const [
                    DropdownMenuItem(value: 10, child: Text('10')),
                    DropdownMenuItem(value: 20, child: Text('20')),
                    DropdownMenuItem(value: 50, child: Text('50')),
                  ],
                  onChanged: (value) {
                    if (value != null) provider.setPageSize(value);
                  },
                ),
              ),
            ],
          ),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: provider.currentPage > 1
                    ? () => provider.setPage(provider.currentPage - 1)
                    : null,
              ),
              Text(
                'Page ${provider.currentPage} / ${provider.totalPages}',
                style: const TextStyle(fontSize: 12),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: provider.currentPage < provider.totalPages
                    ? () => provider.setPage(provider.currentPage + 1)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}