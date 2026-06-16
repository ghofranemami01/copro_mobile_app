import 'package:flutter/material.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import '../../../shared/widgets/custom_app_bar.dart';
import '../../../shared/widgets/loading_screen.dart';
import '../../../shared/widgets/error_screen.dart';

class ChargeRepartitionPage extends StatefulWidget {
  final String chargeId;

  const ChargeRepartitionPage({
    super.key,
    required this.chargeId,
  });

  @override
  State<ChargeRepartitionPage> createState() => _ChargeRepartitionPageState();
}

class _ChargeRepartitionPageState extends State<ChargeRepartitionPage> {
  bool _isLoading = true;
  bool _hasError = false;
  List<RepartitionData> _repartitions = [];

  @override
  void initState() {
    super.initState();
    _loadRepartitions();
  }

  Future<void> _loadRepartitions() async {
    setState(() => _isLoading = true);
    try {
      // TODO: Fetch repartitions from service based on chargeId
      // For now, showing mock data structure
      await Future.delayed(const Duration(seconds: 1));
      setState(() {
        _repartitions = [
          RepartitionData(
            coproprietaire: 'Copropriétaire 1',
            tantiemes: 250,
            montantDu: 150.00,
            montantPaye: 75.00,
            montantRestant: 75.00,
          ),
          RepartitionData(
            coproprietaire: 'Copropriétaire 2',
            tantiemes: 350,
            montantDu: 210.00,
            montantPaye: 210.00,
            montantRestant: 0.00,
          ),
          RepartitionData(
            coproprietaire: 'Copropriétaire 3',
            tantiemes: 400,
            montantDu: 240.00,
            montantPaye: 0.00,
            montantRestant: 240.00,
          ),
        ];
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const LoadingScreen(
        message: 'Chargement des répartitions...',
      );
    }

    if (_hasError) {
      return ErrorScreen(
        message: 'Erreur de chargement des répartitions',
        onRetry: _loadRepartitions,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const CustomAppBar(
        title: 'Répartition de la charge',
        centerTitle: true,
      ),
      body: _repartitions.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.table_chart_outlined,
                    size: 64,
                    color: Colors.grey.shade300,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Aucune répartition trouvée',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                _buildSummaryStats(),
                const SizedBox(height: 16),
                _buildRepartitionsList(),
              ],
            ),
    );
  }

  Widget _buildSummaryStats() {
    double totalDu = 0;
    double totalPaye = 0;
    double totalRestant = 0;

    for (var rep in _repartitions) {
      totalDu += rep.montantDu;
      totalPaye += rep.montantPaye;
      totalRestant += rep.montantRestant;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryDark, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.bar_chart,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Synthèse de répartition',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildStatItem('Montant dû', '${totalDu.toStringAsFixed(2)} DT',
                  Colors.white),
              const SizedBox(width: 8),
              _buildStatItem('Payé', '${totalPaye.toStringAsFixed(2)} DT',
                  Colors.greenAccent),
              const SizedBox(width: 8),
              _buildStatItem('Restant', '${totalRestant.toStringAsFixed(2)} DT',
                  Colors.yellowAccent),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                color: Colors.white.withOpacity(0.8),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRepartitionsList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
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
                'Détail par copropriétaire',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _repartitions.length,
          itemBuilder: (context, index) {
            final rep = _repartitions[index];
            return _buildRepartitionCard(rep);
          },
        ),
      ],
    );
  }

  Widget _buildRepartitionCard(RepartitionData rep) {
    final tauxPaiement = rep.montantDu > 0
        ? ((rep.montantPaye / rep.montantDu) * 100).toStringAsFixed(0)
        : '0';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.grey.shade200,
        ),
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rep.coproprietaire,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(
                          Icons.percent,
                          size: 10,
                          color: Colors.grey,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          'Tantièmes: ${rep.tantiemes}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: rep.montantRestant > 0
                      ? AppColors.warning.withOpacity(0.1)
                      : AppColors.success.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  rep.montantRestant > 0 ? 'Impayé' : 'Payé',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: rep.montantRestant > 0
                        ? AppColors.warning
                        : AppColors.success,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(2),
            ),
            child: FractionallySizedBox(
              widthFactor:
                  rep.montantDu > 0 ? rep.montantPaye / rep.montantDu : 0,
              alignment: Alignment.centerLeft,
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primaryDark, AppColors.primaryLight],
                  ),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildAmountBadge('Dû', rep.montantDu, Colors.blue),
              _buildAmountBadge('Payé', rep.montantPaye, Colors.green),
              _buildAmountBadge('Restant', rep.montantRestant, Colors.orange),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primaryDark.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '$tauxPaiement%',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAmountBadge(String label, double amount, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 8,
              color: color,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            '${amount.toStringAsFixed(2)} DT',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class RepartitionData {
  final String coproprietaire;
  final int tantiemes;
  final double montantDu;
  final double montantPaye;
  final double montantRestant;

  RepartitionData({
    required this.coproprietaire,
    required this.tantiemes,
    required this.montantDu,
    required this.montantPaye,
    required this.montantRestant,
  });
}
