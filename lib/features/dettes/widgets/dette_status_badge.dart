// lib/features/dettes/widgets/dette_status_badge.dart

import 'package:flutter/material.dart';
import 'package:copro_mobile_app/data/models/dette_model.dart';

class DetteStatusBadge extends StatelessWidget {
  final DetteStatut statut;
  final bool showIcon;

  const DetteStatusBadge({
    super.key,
    required this.statut,
    this.showIcon = true,
  });

  @override
  Widget build(BuildContext context) {
    final color = statut.color;
    final label = statut.label;
    final icon = _getIconForStatus(statut);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showIcon) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  IconData _getIconForStatus(DetteStatut statut) {
    switch (statut) {
      case DetteStatut.impayee:
        return Icons.warning;
      case DetteStatut.partielle:
        return Icons.pending;
      case DetteStatut.payee:
        return Icons.check_circle;
    }
  }
}