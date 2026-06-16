// lib/features/dettes/widgets/dette_card.dart

import 'package:flutter/material.dart';
import 'package:copro_mobile_app/data/models/dette_model.dart';
import 'package:copro_mobile_app/features/dettes/widgets/dette_status_badge.dart';
import 'package:copro_mobile_app/features/dettes/widgets/dette_priority_badge.dart';

class DetteCard extends StatelessWidget {
  final DetteModel dette;
  final VoidCallback onTap;
  final VoidCallback? onPayer;
  final VoidCallback? onRelancer;

  const DetteCard({
    super.key,
    required this.dette,
    required this.onTap,
    this.onPayer,
    this.onRelancer,
  });

  @override
  Widget build(BuildContext context) {
    final estImpayee = dette.statut == DetteStatut.impayee;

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
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Icône priorité
                    Container(
                      width: 45,
                      height: 45,
                      decoration: BoxDecoration(
                        color: dette.prioriteColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        dette.prioriteIcon,
                        color: dette.prioriteColor,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Infos principales
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            dette.periodeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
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
                    // Montant
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          dette.formattedMontantRestant,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: dette.montantRestant > 0
                                ? Colors.red
                                : Colors.green,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'sur ${dette.formattedMontantOriginal}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Barre de progression
                if (dette.montantOriginal > 0)
                  Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Payé: ${dette.formattedMontantPaye}',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.green),
                          ),
                          Text(
                            'Reste: ${dette.formattedMontantRestant}',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.red),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(
                        value: dette.tauxPaiement / 100,
                        backgroundColor: Colors.grey.shade200,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          dette.tauxPaiement >= 100 ? Colors.green : Colors.red,
                        ),
                        minHeight: 4,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ],
                  ),
                // Actions
                if (onPayer != null || onRelancer != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (onRelancer != null && estImpayee)
                          _buildActionButton(
                            icon: Icons.email,
                            label: 'Relancer',
                            color: Colors.blue,
                            onPressed: onRelancer,
                          ),
                        if (onPayer != null && estImpayee)
                          _buildActionButton(
                            icon: Icons.payment,
                            label: 'Payer',
                            color: Colors.green,
                            onPressed: onPayer,
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback? onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(fontSize: 11, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}