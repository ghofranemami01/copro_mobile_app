import 'package:copro_mobile_app/data/models/charge_model.dart';
import 'package:flutter/material.dart';

class ChargeDetailSheet extends StatelessWidget {
  final ChargeModel charge;

  const ChargeDetailSheet({super.key, required this.charge});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          // En-tête
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: charge.typeColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(charge.typeIcon, color: charge.typeColor, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(charge.libelle,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(charge.formattedMontant,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: Colors.green)),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 24),
          _buildDetailRow('Type', charge.typeLabel),
          _buildDetailRow('Catégorie', charge.categorie),
          _buildDetailRow('Fréquence', charge.frequence),
          _buildDetailRow('Mode de répartition', charge.modeRepartition),
          _buildDetailRow('Période', charge.periodeLabel),
          _buildDetailRow('Statut', charge.statutLabel),
          _buildDetailRow('Périmètre', charge.scopeLabel),
          if (charge.description != null)
            _buildDetailRow('Description', charge.description!),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label,
                style: const TextStyle(
                    fontWeight: FontWeight.w500, color: Colors.grey)),
          ),
          Expanded(
              child: Text(value,
                  style: const TextStyle(fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }
}
