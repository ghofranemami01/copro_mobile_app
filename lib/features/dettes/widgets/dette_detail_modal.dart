import 'package:flutter/material.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/data/models/dette_model.dart';
import 'package:copro_mobile_app/features/dettes/widgets/dette_priority_badge.dart';
import 'package:copro_mobile_app/features/dettes/widgets/dette_status_badge.dart';

class DetteDetailModal extends StatelessWidget {
  final DetteModel dette;
  final VoidCallback? onPayer;
  final VoidCallback? onRelancer;

  const DetteDetailModal({
    super.key,
    required this.dette,
    this.onPayer,
    this.onRelancer,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: EdgeInsets.zero,
      contentPadding: EdgeInsets.zero,
      actionsPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      content: Container(
        width: MediaQuery.of(context).size.width * 0.98,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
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
                    child: Center(
                      child: Icon(
                        dette.prioriteIcon,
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
                          dette.periodeLabel,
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
                            const Icon(
                              Icons.account_balance_wallet,
                              size: 10,
                              color: Colors.white70,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Dette de copropriété',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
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
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildModernDetailSection(),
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
                              Icons.bar_chart,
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
                    _buildModernStatsSection(),
                    const SizedBox(height: 12),
                    if (dette.breakdown != null &&
                        dette.breakdown!.isNotEmpty) ...[
                      _buildBreakdownSection(),
                      const SizedBox(height: 12),
                    ],
                    if (onPayer != null || onRelancer != null)
                      Row(
                        children: [
                          if (onRelancer != null && dette.estImpayee)
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: onRelancer,
                                icon: const Icon(Icons.email, size: 16),
                                label: const Text('Relancer'),
                              ),
                            ),
                          if (onRelancer != null && onPayer != null)
                            const SizedBox(width: 8),
                          if (onPayer != null && dette.estImpayee)
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: onPayer,
                                icon: const Icon(Icons.payment, size: 16),
                                label: const Text('Payer'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primaryDark,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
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
    );
  }

  Widget _buildModernDetailSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
            final fields = <Widget>[
              _buildCompactDetailRow(Icons.payments, 'Montant original',
                  dette.formattedMontantOriginal, AppColors.primaryDark),
              _buildCompactDetailRow(Icons.check_circle, 'Montant paye',
                  dette.formattedMontantPaye, Colors.green),
              _buildCompactDetailRow(
                  Icons.info,
                  'Montant restant',
                  dette.formattedMontantRestant,
                  dette.montantRestant > 0 ? Colors.red : Colors.green),
              _buildCompactDetailRow(Icons.calendar_today, 'Echeance',
                  _formatDate(dette.dateEcheance), AppColors.accentBlue),
              _buildCompactDetailRow(Icons.flag, 'Priorite',
                  dette.priorite.toString(), dette.prioriteColor),
            ];

            final detailsGrid = isSmallScreen
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int i = 0; i < fields.length; i++) ...[
                        fields[i],
                        if (i < fields.length - 1) const SizedBox(height: 6),
                      ],
                    ],
                  )
                : GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 12,
                    childAspectRatio: 4,
                    children: fields,
                  );

            final showExtra = dette.dateSolde != null ||
                dette.nbRelances > 0 ||
                (dette.notes != null && dette.notes!.isNotEmpty);

            if (!showExtra) return detailsGrid;

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                detailsGrid,
                if (dette.dateSolde != null) ...[
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(Icons.event_available, 'Date de solde',
                      _formatDate(dette.dateSolde!), AppColors.success),
                ],
                if (dette.nbRelances > 0) ...[
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(Icons.mark_email_read, 'Relances',
                      '${dette.nbRelances}', AppColors.warning),
                ],
                if (dette.notes != null && dette.notes!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  _buildCompactDetailRow(Icons.note, 'Notes', dette.notes!,
                      AppColors.textSecondary),
                ],
              ],
            );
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
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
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

  Widget _buildModernStatsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
            _buildStatBadge(Icons.payments, 'Original',
                dette.formattedMontantOriginal, AppColors.primaryDark),
            _buildStatBadge(Icons.check_circle, 'Paye',
                dette.formattedMontantPaye, Colors.green),
            _buildStatBadge(
                Icons.info,
                'Restant',
                dette.formattedMontantRestant,
                dette.montantRestant > 0 ? Colors.red : Colors.green),
            _buildStatBadge(
                Icons.percent,
                'Taux',
                '${dette.tauxPaiement.toStringAsFixed(0)}%',
                AppColors.accentBlue),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            DetteStatusBadge(statut: dette.statut),
            const SizedBox(width: 8),
            DettePriorityBadge(priorite: dette.priorite),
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
          Flexible(
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: color,
              ),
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

  Widget _buildBreakdownSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
              'Détail des charges',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...dette.breakdown!.entries.map(
          (entry) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _buildCompactDetailRow(
              Icons.receipt_long,
              entry.key,
              '${entry.value.toStringAsFixed(2)} DT',
              AppColors.primaryDark,
            ),
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}
