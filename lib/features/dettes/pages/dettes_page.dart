import 'package:copro_mobile_app/features/dettes/services/dette_service.dart';
import 'package:copro_mobile_app/features/dettes/widgets/dette_detail_modal.dart';
import 'package:copro_mobile_app/features/dettes/widgets/dette_priority_badge.dart';
import 'package:copro_mobile_app/features/dettes/widgets/dette_status_badge.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/app_drawer.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/data/models/dette_model.dart';

class DettesPage extends StatefulWidget {
  const DettesPage({super.key});

  @override
  State<DettesPage> createState() => _DettesPageState();
}

class _DettesPageState extends State<DettesPage> with SingleTickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final DettesService _service;

  @override
  void initState() {
    super.initState();
    _service = DettesService();
    _initService();
  }

  Future<void> _initService() async {
    try {
      final userModel = await AuthService().getCurrentUserModel();
      final isAdmin = userModel != null &&
          (userModel.roles.map((r) => r.toUpperCase()).contains('ADMIN') ||
              userModel.selectedRole.toUpperCase() == 'ADMIN');
      await _service.loadDettes();
      if (!isAdmin && userModel != null) {
        _service.setSelectedCoproprietaire(userModel.uid);
      } else if (isAdmin) {
        _service.setSelectedCoproprietaire(null);
      }
    } catch (e) {
      await _service.loadDettes();
    }
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _service,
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
          title: 'Dettes',
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.menu, color: Colors.white),
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh, color: Colors.white),
              onPressed: () => _service.refresh(),
            ),
          ],
        ),
        body: Consumer<DettesService>(
          builder: (context, service, child) {
            if (service.isLoading) {
              return const LoadingScreen(message: 'Chargement des dettes...');
            }

            return CustomScrollView(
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
                          child: const Icon(Icons.warning_amber, color: Colors.white, size: 28),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Gestion des dettes',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${service.filteredVues.length} débiteurs',
                                style: const TextStyle(color: Colors.white70, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        _buildCompactStat('Arriérés', service.kpiArrieresAnneePrec.toInt(), Colors.orange),
                        _buildCompactStat('Courant', service.kpiCourantAnneeCourante.toInt(), Colors.blue),
                        _buildCompactStat('Total', service.kpiTotalDu.toInt(), Colors.red),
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
                        hintText: 'Rechercher un copropriétaire...',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        suffixIcon: service.searchTerm.isNotEmpty
                            ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () => service.setSearchTerm(''),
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
                      onChanged: service.setSearchTerm,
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
                          _buildFilterChip('Tous', 'toutes', service.filteredVues.length, service),
                          const SizedBox(width: 8),
                          _buildFilterChip('🔴 Impayés', 'impayees', service.dettesImpayeesCount, service),
                          const SizedBox(width: 8),
                          _buildFilterChip('🟡 Partiels', 'partielles', service.dettesPartiellesCount, service),
                          const SizedBox(width: 8),
                          _buildFilterChip('✅ À jour', 'payees', service.dettesPayeesCount, service),
                        ],
                      ),
                    ),
                  ),
                ),

                if (service.searchTerm.isNotEmpty ||
                    service.selectedAnnee != null ||
                    service.selectedCoproprietaire != null)
                  SliverToBoxAdapter(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: service.resetFilters,
                        icon: const Icon(Icons.clear, size: 16),
                        label: const Text('Réinitialiser', style: TextStyle(fontSize: 12)),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        ),
                      ),
                    ),
                  ),

                const SliverToBoxAdapter(child: SizedBox(height: 8)),

                // Liste des dettes
                if (service.filteredVues.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.receipt_outlined, size: 64, color: Colors.grey.shade300),
                          const SizedBox(height: 16),
                          Text(
                            'Aucune dette trouvée',
                            style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
                          ),
                          if (service.searchTerm.isNotEmpty ||
                              service.selectedAnnee != null ||
                              service.selectedCoproprietaire != null)
                            TextButton.icon(
                              onPressed: service.resetFilters,
                              icon: const Icon(Icons.clear, size: 16),
                              label: const Text('Effacer les filtres'),
                            ),
                        ],
                      ),
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                          (context, index) {
                        final vue = service.pagedVues[index];
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: _buildVueCard(vue, service),
                        );
                      },
                      childCount: service.pagedVues.length,
                    ),
                  ),

                if (service.totalPages > 1)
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
                                  value: service.pageSize,
                                  underline: const SizedBox(),
                                  items: const [
                                    DropdownMenuItem(value: 10, child: Text('10')),
                                    DropdownMenuItem(value: 20, child: Text('20')),
                                    DropdownMenuItem(value: 50, child: Text('50')),
                                  ],
                                  onChanged: (value) {
                                    if (value != null) service.setPageSize(value);
                                  },
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.chevron_left),
                                onPressed: service.currentPage > 1 ? service.prevPage : null,
                              ),
                              Text(
                                'Page ${service.currentPage} / ${service.totalPages}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              IconButton(
                                icon: const Icon(Icons.chevron_right),
                                onPressed: service.currentPage < service.totalPages ? service.nextPage : null,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                const SliverToBoxAdapter(child: SizedBox(height: 80)),
              ],
            );
          },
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

  Widget _buildFilterChip(String label, String value, int count, DettesService service) {
    final isSelected = service.selectedTab == value;
    final color = isSelected ? AppColors.primaryDark : AppColors.textSecondary;

    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => service.setSelectedTab(value),
      backgroundColor: Colors.white,
      selectedColor: AppColors.primaryDark.withOpacity(0.1),
      checkmarkColor: AppColors.primaryDark,
      labelStyle: TextStyle(
        color: color,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        fontSize: 13,
      ),
      shape: StadiumBorder(
        side: BorderSide(color: isSelected ? AppColors.primaryDark : Colors.grey.shade300, width: 1),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    );
  }

  Widget _buildVueCard(VueCoproprietaire vue, DettesService service) {
    return Container(
      decoration: BoxDecoration(
        color: vue.isCritical ? Colors.red.shade50 : Colors.white,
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
          onTap: () => _showVueDetail(vue, service),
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
                        color: vue.statutColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          service.getInitiales(
                            service.getCoproprietaireNom(vue.coproprietaireId),
                          ),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryDark,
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
                            service.getCoproprietaireNom(vue.coproprietaireId),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            service.getAppartementLabel(vue.appartementId),
                            style: const TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: vue.statutColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        vue.statutLabel,
                        style: TextStyle(
                          fontSize: 10,
                          color: vue.statutColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildStatColumn(
                        'Arriérés ${service.currentYear - 1}',
                        vue.arrieresAnneePrec,
                        vue.arrieresAnneePrec > 0 ? Colors.red : Colors.green,
                      ),
                    ),
                    Expanded(
                      child: _buildStatColumn(
                        'Courant ${service.currentYear}',
                        vue.courantAnneeCourante,
                        vue.courantAnneeCourante > 0 ? Colors.red : Colors.green,
                      ),
                    ),
                    Expanded(
                      child: _buildStatColumn(
                        'Total dû',
                        vue.totalDu,
                        Colors.red,
                        isBold: true,
                      ),
                    ),
                  ],
                ),
                if (vue.isHighArrears)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.warning, size: 12, color: Colors.orange),
                          SizedBox(width: 4),
                          Text(
                            'Arriéré prioritaire',
                            style: TextStyle(fontSize: 10, color: Colors.orange),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatColumn(String label, double value, Color color, {bool isBold = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: Colors.grey),
        ),
        const SizedBox(height: 2),
        Text(
          '${value.toStringAsFixed(2)} DT',
          style: TextStyle(
            fontSize: isBold ? 15 : 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            color: color,
          ),
        ),
      ],
    );
  }

  void _showVueDetail(VueCoproprietaire vue, DettesService service) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titlePadding: EdgeInsets.zero,
        contentPadding: EdgeInsets.zero,
        content: Container(
          width: MediaQuery.of(context).size.width * 0.9,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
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
                        child: Text(
                          service.getInitiales(
                            service.getCoproprietaireNom(vue.coproprietaireId),
                          ),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryDark,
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
                            service.getCoproprietaireNom(vue.coproprietaireId),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            service.getAppartementLabel(vue.appartementId),
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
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
                      Row(
                        children: [
                          Expanded(
                            child: _buildDetailCard(
                              'Arriérés ${service.currentYear - 1}',
                              vue.arrieresAnneePrec,
                              vue.arrieresAnneePrec > 0 ? Colors.red : Colors.green,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildDetailCard(
                              'Courant ${service.currentYear}',
                              vue.courantAnneeCourante,
                              vue.courantAnneeCourante > 0 ? Colors.red : Colors.green,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildDetailCard(
                              'Total dû',
                              vue.totalDu,
                              Colors.red,
                              isBold: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 8),
                      const Text(
                        'Détail des dettes',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...vue.dettes.map((dette) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _buildDetteRow(dette, vue, service),
                      )),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailCard(String label, double value, Color color, {bool isBold = false}) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: Colors.grey),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            '${value.toStringAsFixed(2)} DT',
            style: TextStyle(
              fontSize: isBold ? 14 : 12,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetteRow(DetteModel dette, VueCoproprietaire vue, DettesService service) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: dette.prioriteColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(dette.prioriteIcon, color: dette.prioriteColor, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dette.periodeLabel,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        DetteStatusBadge(statut: dette.statut),
                        const SizedBox(width: 8),
                        DettePriorityBadge(priorite: dette.priorite),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    dette.formattedMontantRestant,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: dette.montantRestant > 0 ? Colors.red : Colors.green,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Reste',
                    style: TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildMiniMetric('Dû', dette.formattedMontantOriginal, AppColors.primaryDark),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMiniMetric('Payé', dette.formattedMontantPaye, Colors.green),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMiniMetric('Taux', '${dette.tauxPaiement.toStringAsFixed(0)}%', AppColors.accentBlue),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniMetric(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 9, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }
}