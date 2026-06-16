import 'package:copro_mobile_app/data/models/charge_model.dart';
import 'package:flutter/material.dart';

class ChargeCard extends StatelessWidget {
  final ChargeModel charge;
  final VoidCallback onTap;

  const ChargeCard({
    super.key,
    required this.charge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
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
                    // Icône type
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: charge.typeColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(charge.typeIcon, color: charge.typeColor),
                    ),
                    const SizedBox(width: 12),
                    // Libellé et montant
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            charge.libelle,
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${charge.formattedMontant} / ${charge.uniteMontant.toLowerCase()}',
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                    // Badge statut
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: charge.statutColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        charge.statutLabel,
                        style: TextStyle(
                            fontSize: 10,
                            color: charge.statutColor,
                            fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Tags
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _buildTag(Icons.category, charge.categorie, Colors.blue),
                    _buildTag(Icons.calendar_today, charge.formattedDateDebut,
                        Colors.grey),
                    if (charge.dateFin != null)
                      _buildTag(
                          Icons.event, charge.formattedDateFin, Colors.grey),
                    if (charge.scopeLabel != 'Toute la résidence')
                      _buildTag(
                          Icons.location_on, charge.scopeLabel, Colors.purple),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTag(IconData icon, String label, Color color) {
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
          Text(label, style: TextStyle(fontSize: 10, color: color)),
        ],
      ),
    );
  }
}
