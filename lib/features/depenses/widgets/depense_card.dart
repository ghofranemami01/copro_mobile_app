import 'package:flutter/material.dart';
import 'package:copro_mobile_app/data/models/depense_model.dart';
import 'depense_status_badge.dart';

class DepenseCard extends StatelessWidget {
  final DepenseModel depense;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onMarquerPayee;
  final VoidCallback? onAnnuler;

  const DepenseCard({
    super.key,
    required this.depense,
    required this.onTap,
    this.onEdit,
    this.onDelete,
    this.onMarquerPayee,
    this.onAnnuler,
  });

  @override
  Widget build(BuildContext context) {
    final isPayable = depense.statut == DepenseStatut.engagee ||
        depense.statut == DepenseStatut.prevue;
    final isCancellable = depense.statut != DepenseStatut.payee &&
        depense.statut != DepenseStatut.annulee;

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
                    // Icône catégorie
                    Container(
                      width: 45,
                      height: 45,
                      decoration: BoxDecoration(
                        color: _getCategoryColor(depense.categorie)
                            .withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        depense.categorieIcon,
                        color: _getCategoryColor(depense.categorie),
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
                            depense.libelle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            depense.categorieLabel,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Montant et statut
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          depense.formattedMontant,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: depense.statut == DepenseStatut.payee
                                ? Colors.green
                                : Colors.red.shade700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        DepenseStatusBadge(statut: depense.statut),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Détails supplémentaires
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    if (depense.dateReelle != null)
                      _buildDetailChip(
                        Icons.calendar_today,
                        'Payé le ${depense.formattedDateReelle}',
                        Colors.green,
                      ),
                    if (depense.datePrevue != null &&
                        depense.statut != DepenseStatut.payee)
                      _buildDetailChip(
                        Icons.schedule,
                        'Prévu le ${depense.formattedDatePrevue}',
                        Colors.blue,
                      ),
                    if (depense.beneficiaire != null)
                      _buildDetailChip(
                        Icons.business,
                        depense.beneficiaire!,
                        Colors.orange,
                      ),
                    if (depense.modePaiement != null)
                      _buildDetailChip(
                        Icons.payment,
                        depense.modePaiementLabel,
                        Colors.purple,
                      ),
                    if (depense.reference != null)
                      _buildDetailChip(
                        Icons.receipt,
                        'Réf: ${depense.reference}',
                        Colors.grey,
                      ),
                  ],
                ),
                // Actions
                if (onEdit != null ||
                    onDelete != null ||
                    onMarquerPayee != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (onMarquerPayee != null && isPayable)
                          _buildActionButton(
                            icon: Icons.check_circle,
                            label: 'Marquer payée',
                            color: Colors.green,
                            onPressed: onMarquerPayee,
                          ),
                        if (onAnnuler != null && isCancellable)
                          _buildActionButton(
                            icon: Icons.cancel,
                            label: 'Annuler',
                            color: Colors.red,
                            onPressed: onAnnuler,
                          ),
                        if (onEdit != null)
                          _buildActionButton(
                            icon: Icons.edit,
                            label: 'Modifier',
                            color: Colors.blue,
                            onPressed: onEdit,
                          ),
                        if (onDelete != null)
                          _buildActionButton(
                            icon: Icons.delete,
                            label: 'Supprimer',
                            color: Colors.red.shade700,
                            onPressed: onDelete,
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

  Widget _buildDetailChip(IconData icon, String label, Color color) {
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

  Color _getCategoryColor(DepenseCategorie categorie) {
    switch (categorie) {
      case DepenseCategorie.chargesCommunes:
        return Colors.blue;
      case DepenseCategorie.travaux:
        return Colors.orange;
      case DepenseCategorie.fournitures:
        return Colors.purple;
      case DepenseCategorie.assurance:
        return Colors.teal;
      case DepenseCategorie.administration:
        return Colors.indigo;
      default:
        return Colors.grey;
    }
  }
}
