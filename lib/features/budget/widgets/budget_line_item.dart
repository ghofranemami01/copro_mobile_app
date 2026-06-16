import 'package:copro_mobile_app/features/budget/widgets/budget_progress_bar.dart';
import 'package:flutter/material.dart';
import 'package:copro_mobile_app/data/models/budget_model.dart';

class BudgetLineItem extends StatelessWidget {
  final LigneBudgetModel ligne;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const BudgetLineItem({
    super.key,
    required this.ligne,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final double pourcentage =
        ligne.montantPrevu > 0 && ligne.montantReel != null
            ? ((ligne.montantReel! / ligne.montantPrevu) * 100).toDouble()
            : 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  ligne.libelle,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: ligne.type == LigneType.depense
                      ? Colors.red.withOpacity(0.1)
                      : Colors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  ligne.typeLabel,
                  style: TextStyle(
                    fontSize: 10,
                    color: ligne.type == LigneType.depense
                        ? Colors.red
                        : Colors.green,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Prévu: ${ligne.montantPrevu.toStringAsFixed(2)} DT',
                style: const TextStyle(fontSize: 12),
              ),
              if (ligne.montantReel != null)
                Text(
                  'Réel: ${ligne.montantReel!.toStringAsFixed(2)} DT',
                  style: TextStyle(
                    fontSize: 12,
                    color: pourcentage > 100 ? Colors.red : Colors.green,
                  ),
                ),
            ],
          ),
          if (ligne.montantReel != null) ...[
            const SizedBox(height: 8),
            BudgetProgressBar(value: pourcentage, height: 4),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _buildInfoChip(
                  Icons.category, ligne.categorieLabel, ligne.categorieColor),
              _buildInfoChip(
                  Icons.calendar_today, ligne.periodeLabel, Colors.grey),
              _buildInfoChip(
                  Icons.person, ligne.statutLabel, ligne.statutColor),
              if (ligne.fournisseur != null)
                _buildInfoChip(
                    Icons.business, ligne.fournisseur!, Colors.orange),
            ],
          ),
          if (onEdit != null || onDelete != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (onEdit != null)
                    _buildActionButton(
                        Icons.edit, 'Modifier', Colors.blue, onEdit!),
                  if (onDelete != null)
                    _buildActionButton(
                        Icons.delete, 'Supprimer', Colors.red, onDelete!),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 10, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(
      IconData icon, String label, Color color, VoidCallback onPressed) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Text(label, style: TextStyle(fontSize: 11, color: color)),
            ],
          ),
        ),
      ),
    );
  }
}
