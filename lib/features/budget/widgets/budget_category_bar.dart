import 'package:copro_mobile_app/features/budget/widgets/budget_progress_bar.dart';
import 'package:flutter/material.dart';
import 'package:copro_mobile_app/data/models/budget_model.dart';

class BudgetCategoryBar extends StatelessWidget {
  final BudgetCategorie categorie;
  final double prevu;
  final double reel;
  final int count;

  const BudgetCategoryBar({
    super.key,
    required this.categorie,
    required this.prevu,
    required this.reel,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    final double pourcentage =
        prevu > 0 ? ((reel / prevu) * 100).toDouble() : 0.0;
    final color = BUDGET_CATEGORIE_COLORS[categorie]!;
    final icon = BUDGET_CATEGORIE_ICONS[categorie]!;
    final label = BUDGET_CATEGORIE_LABELS[categorie]!;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Text(
                '${reel.toStringAsFixed(0)} / ${prevu.toStringAsFixed(0)} DT',
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          BudgetProgressBar(
            value: pourcentage,
            height: 6,
            color: color,
          ),
        ],
      ),
    );
  }
}
