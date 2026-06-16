// lib/features/paiements/widgets/payment_status_badge.dart

import 'package:flutter/material.dart';
import '../../../data/models/paiement_model.dart';

class PaymentStatusBadge extends StatelessWidget {
  final PaymentStatus status;
  final bool showIcon;
  final double size;

  const PaymentStatusBadge({
    super.key,
    required this.status,
    this.showIcon = true,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: status.color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showIcon) ...[
            Icon(
              status == PaymentStatus.paid ? Icons.check_circle :
              (status == PaymentStatus.partial ? Icons.warning : Icons.pending),
              size: 12,
              color: status.color,
            ),
            const SizedBox(width: 4),
          ],
          Text(
            status.label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: status.color,
            ),
          ),
        ],
      ),
    );
  }
}