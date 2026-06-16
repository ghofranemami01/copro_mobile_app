import 'package:copro_mobile_app/features/paiements/pages/payment_fifo_dialog.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/app_drawer.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';
import 'package:copro_mobile_app/core/permissions/role_permissions.dart' hide AppColors;
import 'package:copro_mobile_app/core/services/auth_service.dart';

import '../../../data/models/paiement_model.dart';
import '../providers/paiements_provider.dart';
import 'historique_paiements_page.dart';

class PaiementsPage extends StatefulWidget {
  const PaiementsPage({super.key});

  @override
  State<PaiementsPage> createState() => _PaiementsPageState();
}

class _PaiementsPageState extends State<PaiementsPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final PaymentProvider _provider;
  bool _showForm = false;
  bool _isCoproprietaireRole = false;
  String _searchQuery = '';
  bool _isMounted = false;

  @override
  void initState() {
    super.initState();
    _isMounted = true;
    _provider = PaymentProvider();
    _initialize();
  }

  @override
  void dispose() {
    _isMounted = false;
    _provider.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    if (!_isMounted) return;

    debugPrint('🚀 _initialize: Début de l\'initialisation');

    final userModel = await AuthService().getCurrentUserModel();
    if (!_isMounted) return;

    debugPrint('👤 Utilisateur récupéré: ${userModel?.uid}');

    final normalizedRole = RolePermissions.normalize(
      userModel?.selectedRole ?? '',
    );
    final isCoproprietaireRole = normalizedRole.contains('copro') ||
        normalizedRole.contains('proprietaire') ||
        normalizedRole.contains('resident');

    debugPrint('📋 Rôle normalisé: $normalizedRole, isCoproprietaireRole: $isCoproprietaireRole');

    if (!_isMounted) return;

    setState(() => _isCoproprietaireRole = isCoproprietaireRole);

    _provider.setCurrentUser(
      userId: userModel?.uid ?? '',
      userName: userModel?.fullName ?? userModel?.email?.split('@').first ?? 'Utilisateur',
      userRole: userModel?.selectedRole ?? 'COPROPRIETAIRE',
    );

    if (_isMounted) {
      debugPrint('✅ _initialize terminé');
    }
  }

  Future<void> _forceRefresh() async {
    if (!_isMounted) return;

    await _provider.refresh();
    if (_isMounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Données rafraîchies'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Scaffold(
        key: _scaffoldKey,
        drawer: AppDrawer(
          userName: _provider.currentUserName,
          userEmail: '',
          userRole: _provider.currentUserRole,
          onLogout: () {
            if (_isMounted) {
              Navigator.pushReplacementNamed(context, '/login');
            }
          },
          adminMode: _provider.currentUserRole != 'COPROPRIETAIRE',
        ),
        // ✅ UTILISATION DE CUSTOM_APP_BAR
        appBar: CustomAppBar(
          title: 'Paiements',
          backgroundColor: AppColors.primaryDark,
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh, color: Colors.white),
              onPressed: _forceRefresh,
              tooltip: 'Rafraîchir',
            ),
          ],
        ),
        backgroundColor: AppColors.background,
        body: Consumer<PaymentProvider>(
          builder: (context, provider, child) {
            if (provider.isLoading && provider.appartements.isEmpty) {
              return const LoadingScreen(message: 'Chargement des paiements...');
            }

            if (provider.error != null && provider.appartements.isEmpty) {
              return ErrorScreen(
                message: provider.error!,
                onRetry: () => provider.refresh(),
              );
            }

            return RefreshIndicator(
              onRefresh: () => provider.refresh(),
              child: Column(
                children: [
                  _buildSearchBar(provider),
                  Expanded(
                    child: _buildAppartementsList(provider),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSearchBar(PaymentProvider provider) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: TextField(
        onChanged: (value) {
          setState(() => _searchQuery = value);
          provider.setSearchQuery(value);
        },
        decoration: InputDecoration(
          hintText: 'Rechercher par appartement ou copropriétaire...',
          prefixIcon: const Icon(Icons.search, size: 18),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
            icon: const Icon(Icons.clear, size: 18),
            onPressed: () {
              setState(() => _searchQuery = '');
              provider.clearSearch();
            },
          )
              : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          isDense: true,
          filled: true,
          fillColor: Colors.white,
        ),
      ),
    );
  }

  Widget _buildAppartementsList(PaymentProvider provider) {
    final filteredAppartements = provider.filteredAppartements;

    if (filteredAppartements.isEmpty && !provider.isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.receipt_long, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            const Text(
              'Aucune donnée',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            Text(
              provider.searchQuery.isNotEmpty
                  ? 'Aucun résultat pour "${provider.searchQuery}"'
                  : 'Aucun appartement trouvé',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => provider.refresh(),
              icon: const Icon(Icons.refresh),
              label: const Text('Actualiser'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 12),
      itemCount: filteredAppartements.length,
      itemBuilder: (context, index) => _buildAppartementCard(
        filteredAppartements[index],
        provider,
      ),
    );
  }

  Widget _buildAppartementCard(AppartementWithDebt apt, PaymentProvider provider) {
    final totalDu = apt.totalDu;
    final totalPaye = apt.totalPaye;
    final reste = apt.totalRestant;
    final avance = apt.avance;
    final estAJour = apt.estAJour;
    final taux = apt.tauxRecouvrement;

    Color getStatusColor() {
      if (avance > 0) return Colors.blue;
      if (totalDu <= 0) return Colors.green;
      if (totalPaye >= totalDu) return Colors.green;
      if (totalPaye > 0) return Colors.orange;
      return Colors.red;
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: getStatusColor(),
                  child: Text(
                    apt.numero.replaceAll(RegExp(r'[^0-9]'), ''),
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Appartement ${apt.numero}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        apt.coproprietaireNom,
                        style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 20),
                  onSelected: (value) {
                    switch (value) {
                      case 'details':
                        _showDebtsStatusDialog(apt, provider);
                        break;
                      case 'add_payment':
                        _showAddPaymentDialog(apt);
                        break;
                      case 'history':
                        _showPaymentHistoryDialog(apt, provider);
                        break;
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'details',
                      child: Row(
                        children: [
                          Icon(Icons.receipt, size: 18, color: AppColors.primaryDark),
                          SizedBox(width: 8),
                          Text('État des dettes'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'add_payment',
                      child: Row(
                        children: [
                          Icon(Icons.payment, size: 18, color: Colors.green),
                          SizedBox(width: 8),
                          Text('Ajouter paiement'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'history',
                      child: Row(
                        children: [
                          Icon(Icons.history, size: 18, color: Colors.blue),
                          SizedBox(width: 8),
                          Text('Historique'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _buildStatColumn(
                    label: 'Total dû',
                    value: provider.formatCurrency(totalDu),
                    color: totalDu > 0 ? Colors.red : Colors.green,
                  ),
                ),
                Expanded(
                  child: _buildStatColumn(
                    label: 'Total payé',
                    value: provider.formatCurrency(totalPaye),
                    color: Colors.green,
                  ),
                ),
                Expanded(
                  child: _buildStatColumn(
                    label: avance > 0 ? 'Avance' : 'Reste',
                    value: provider.formatCurrency(avance > 0 ? avance : reste),
                    color: avance > 0 ? Colors.blue : (reste > 0 ? Colors.red : Colors.green),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            LinearProgressIndicator(
              value: (taux / 100).clamp(0.0, 1.0),
              backgroundColor: Colors.grey.shade200,
              color: estAJour ? Colors.green : Colors.orange,
              borderRadius: BorderRadius.circular(4),
              minHeight: 6,
            ),

            const SizedBox(height: 6),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Taux: ${taux.toStringAsFixed(1)}%',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
                if (avance > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.credit_score, size: 12, color: Colors.blue),
                        const SizedBox(width: 2),
                        Text(
                          'Avance: ${provider.formatCurrency(avance)}',
                          style: const TextStyle(fontSize: 10, color: Colors.blue),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatColumn({
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  void _showAddPaymentDialog(AppartementWithDebt appartement) {
    if (!_isMounted) return;

    FIFOPaymentDialog.show(
      context: context,
      appartementId: appartement.id,
      appartementNumero: appartement.numero,
      coproprietaireId: appartement.coproprietaireId,
      coproprietaireNom: appartement.coproprietaireNom,
      onSuccess: () {
        if (_isMounted) {
          _provider.refresh();
        }
      },
    );
  }

  Future<void> _showPaymentHistoryDialog(AppartementWithDebt appartement, PaymentProvider provider) async {
    if (!_isMounted) return;

    try {
      final payments = await provider.getPaymentsForAppartement(appartement.id);

      if (!_isMounted) return;

      if (payments.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Aucun paiement enregistré pour cet appartement')),
        );
        return;
      }

      showPaymentHistoryDialog(
        context: context,
        row: {
          'id': appartement.id,
          'numero': appartement.numero,
          'coproprietaire': appartement.coproprietaireNom,
          'apartment': appartement.numero,
          'residenceName': 'Résidence',
        },
        payments: payments,
        formatCurrency: provider.formatCurrency,
        getMonthName: provider.getMonthName,
      );
    } catch (e) {
      if (!_isMounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _showDebtsStatusDialog(AppartementWithDebt appartement, PaymentProvider provider) async {
    if (!_isMounted) return;

    final monthsStatus = await provider.getMonthsStatusForAppartement(appartement.id);
    final totalDu = appartement.totalDu;
    final totalPaye = appartement.totalPaye;
    final reste = appartement.totalRestant;
    final avance = appartement.avance;

    if (!_isMounted) return;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Container(
          width: 550,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                decoration: BoxDecoration(
                  color: AppColors.primaryDark,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        avance > 0 ? Icons.credit_score : (reste <= 0.01 ? Icons.check_circle : Icons.warning),
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Appartement ${appartement.numero}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            appartement.coproprietaireNom,
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.white.withOpacity(0.7),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: const Icon(Icons.close, color: Colors.white, size: 14),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    _buildMiniStat('Payé', provider.formatCurrency(totalPaye), Colors.green),
                    const SizedBox(width: 8),
                    _buildMiniStat('Dû', provider.formatCurrency(totalDu), totalDu > 0 ? AppColors.primaryDark : Colors.grey),
                    const SizedBox(width: 8),
                    _buildMiniStat(
                      avance > 0 ? 'Avance' : (reste > 0 ? 'Reste' : 'Soldé'),
                      provider.formatCurrency(avance > 0 ? avance : reste),
                      avance > 0 ? Colors.blue : (reste > 0 ? Colors.red : Colors.green),
                    ),
                  ],
                ),
              ),
              if (monthsStatus.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('Aucune dette associée', style: TextStyle(color: Colors.grey)),
                )
              else
                Expanded(
                  child: _buildMonthsList(monthsStatus, provider),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniStat(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
            ),
            Text(
              label,
              style: TextStyle(fontSize: 9, color: Colors.grey.shade500),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthsList(List<Map<String, dynamic>> months, PaymentProvider provider) {
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: months.length,
      itemBuilder: (context, index) => _buildMonthCard(months[index], provider),
    );
  }

  Widget _buildMonthCard(Map<String, dynamic> month, PaymentProvider provider) {
    final mois = month['mois'] as int;
    final annee = month['annee'] as int;
    final montantPaye = (month['montantPaye'] as num?)?.toDouble() ?? 0;
    final montantDu = (month['montantDu'] as num?)?.toDouble() ?? 0;
    final estComplet = month['estComplet'] as bool;
    final ordre = month['ordre'] as int;
    final paiementsDetails = month['paiementsDetails'] as List<Map<String, dynamic>>? ?? [];

    String statusText;
    Color statusColor;
    IconData statusIcon;

    if (montantPaye <= 0.01) {
      statusText = 'IMP';
      statusColor = Colors.red;
      statusIcon = Icons.cancel;
    } else if (estComplet && montantPaye >= montantDu - 0.01) {
      statusText = 'PAYÉ';
      statusColor = Colors.green;
      statusIcon = Icons.check_circle;
    } else if (montantPaye > 0 && montantPaye < montantDu - 0.01) {
      statusText = 'PARTIEL';
      statusColor = Colors.orange;
      statusIcon = Icons.warning;
    } else {
      statusText = 'IMP';
      statusColor = Colors.red;
      statusIcon = Icons.cancel;
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade200, width: 0.5),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        childrenPadding: const EdgeInsets.all(12),
        backgroundColor: Colors.white,
        leading: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Text(
              '$ordre',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: statusColor,
              ),
            ),
          ),
        ),
        title: Text(
          '${provider.getMonthName(mois)} $annee',
          style: const TextStyle(fontSize: 13),
        ),
        subtitle: Row(
          children: [
            Text(
              '${provider.formatCurrency(montantPaye)} / ${provider.formatCurrency(montantDu)}',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(statusIcon, size: 10, color: statusColor),
                  const SizedBox(width: 2),
                  Text(
                    statusText,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: statusColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        trailing: paiementsDetails.isNotEmpty
            ? Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.primaryDark.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '${paiementsDetails.length}',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryDark,
            ),
          ),
        )
            : null,
        children: [
          if (paiementsDetails.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: Text(
                  'Aucun paiement associé',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ),
            )
          else
            Column(
              children: paiementsDetails.map((paiement) {
                final montant = paiement['montant'] as double? ?? 0;
                final reference = paiement['reference'] as String? ?? 'N/R';
                final date = paiement['date'] as String? ?? '';

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: AppColors.primaryDark.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Center(
                          child: Icon(Icons.payment, size: 14, color: AppColors.primaryDark),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              provider.formatCurrency(montant),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                            if (date.isNotEmpty)
                              Text(
                                date,
                                style: TextStyle(fontSize: 9, color: Colors.grey.shade500),
                              ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          reference,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}