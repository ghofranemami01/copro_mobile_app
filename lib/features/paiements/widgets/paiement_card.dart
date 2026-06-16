import 'package:copro_mobile_app/features/paiements/widgets/payment_status_badge.dart';
import 'package:flutter/material.dart';
import 'package:copro_mobile_app/data/models/paiement_model.dart' as paiement;
import 'package:copro_mobile_app/data/models/dette_model.dart' as dette;
class PaymentCard extends StatelessWidget {
  final paiement.PaymentModel payment;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onPrint;
  final String Function(double) formatCurrency;
  final String Function(int) getMonthName;

  const PaymentCard({
    super.key,
    required this.payment,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.onPrint,
    required this.formatCurrency,
    required this.getMonthName,
  });

  @override
  Widget build(BuildContext context) {
    final date = payment.datePaiement;
    final isCheckPayment = payment.isCheckPayment;
    // ✅ CORRIGÉ: Utiliser displayCheckNumber au lieu de checkNumber
    final checkNumber = payment.displayCheckNumber;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: payment.status.color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      payment.isPaid ? Icons.check_circle :
                      (payment.isPartial ? Icons.warning : Icons.pending),
                      size: 20,
                      color: payment.status.color,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatCurrency(payment.montant),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Ref: ${payment.reference}',
                          style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                        ),
                        if (isCheckPayment && checkNumber.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              'Chèque: $checkNumber',
                              style: TextStyle(fontSize: 10, color: Colors.blue.shade600),
                            ),
                          ),
                      ],
                    ),
                  ),
                  // ✅ CORRIGÉ: Utiliser PaymentStatusBadge correctement
                  PaymentStatusBadge(status: payment.status),
                  PopupMenuButton<String>(
                    icon: Icon(Icons.more_vert, size: 18, color: Colors.grey[500]),
                    onSelected: (value) {
                      switch (value) {
                        case 'edit':
                          onEdit?.call();
                          break;
                        case 'delete':
                          onDelete?.call();
                          break;
                        case 'print':
                          onPrint?.call();
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'print',
                        child: Row(
                          children: [
                            Icon(Icons.print, size: 18),
                            SizedBox(width: 12),
                            Text('Imprimer'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit, size: 18),
                            SizedBox(width: 12),
                            Text('Modifier'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete, size: 18, color: Colors.red),
                            SizedBox(width: 12),
                            Text('Supprimer', style: TextStyle(color: Colors.red)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.calendar_today, size: 12, color: Colors.grey[500]),
                  const SizedBox(width: 4),
                  Text(
                    '${date.day}/${date.month}/${date.year} • ${date.hour}:${date.minute.toString().padLeft(2, '0')}',
                    style: TextStyle(fontSize: 10, color: Colors.grey[500]),
                  ),
                  const SizedBox(width: 12),
                  Icon(Icons.payment, size: 12, color: Colors.grey[500]),
                  const SizedBox(width: 4),
                  Text(
                    _getModePaiementLabel(payment.modePaiement),
                    style: TextStyle(fontSize: 10, color: Colors.grey[500]),
                  ),
                ],
              ),
              if (payment.monthsCovered.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: payment.monthsCovered.take(3).map((mc) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: mc.isFull ? Colors.green.shade50 : Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${getMonthName(mc.month)} ${mc.year}',
                        style: TextStyle(
                          fontSize: 9,
                          color: mc.isFull ? Colors.green.shade700 : Colors.orange.shade700,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                if (payment.monthsCovered.length > 3)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '+${payment.monthsCovered.length - 3} mois',
                      style: TextStyle(fontSize: 9, color: Colors.grey[500]),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _getModePaiementLabel(String mode) {
    switch (mode) {
      case 'carte': return 'Carte';
      case 'cheque': return 'Chèque';
      case 'especes': return 'Espèces';
      case 'virement': return 'Virement';
      default: return mode;
    }
  }
}