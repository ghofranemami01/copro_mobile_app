import 'package:flutter/material.dart';
import 'package:copro_mobile_app/data/models/travail_model.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';

class TravailCard extends StatelessWidget {
  final TravailModel travail;
  final VoidCallback? onTap;
  final VoidCallback? onApprouver;
  final VoidCallback? onRejeter;
  final VoidCallback? onDemarrer;
  final VoidCallback? onTerminer;
  final VoidCallback? onAnnuler;
  final VoidCallback? onSupprimer;
  final bool isAdmin;

  const TravailCard({
    super.key,
    required this.travail,
    this.onTap,
    this.onApprouver,
    this.onRejeter,
    this.onDemarrer,
    this.onTerminer,
    this.onAnnuler,
    this.onSupprimer,
    required this.isAdmin,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = travail.statutColor;
    final urgencyColor = travail.urgenceColor;
    final urgencyLabel = travail.urgenceLabel;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                        color: statusColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(travail.titre,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                        color: urgencyColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12)),
                    child: Text(urgencyLabel,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: urgencyColor)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(travail.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.grey, fontSize: 13)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildInfoChip(Icons.person,
                      travail.demandeurNom ?? 'Inconnu', Colors.blue),
                  _buildInfoChip(
                      Icons.category, travail.categorieLabel, Colors.purple),
                  _buildInfoChip(Icons.calendar_today,
                      travail.formattedDateDemande, Colors.grey),
                  if (travail.coutEstime != null)
                    _buildInfoChip(Icons.attach_money,
                        travail.formattedCoutEstime, AppColors.primaryDark),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12)),
                    child: Text(travail.statutLabel,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: statusColor)),
                  ),
                  if (isAdmin && travail.statut == TravailStatut.enAttente)
                    Row(
                      children: [
                        if (onApprouver != null)
                          IconButton(
                            icon: const Icon(Icons.check_circle,
                                color: Colors.green),
                            onPressed: onApprouver,
                            tooltip: 'Approuver',
                          ),
                        if (onRejeter != null)
                          IconButton(
                            icon: const Icon(Icons.cancel, color: Colors.red),
                            onPressed: onRejeter,
                            tooltip: 'Rejeter',
                          ),
                      ],
                    ),
                  if (isAdmin &&
                      travail.statut == TravailStatut.approuve &&
                      onDemarrer != null)
                    IconButton(
                      icon: const Icon(Icons.play_arrow, color: Colors.blue),
                      onPressed: onDemarrer,
                      tooltip: 'Démarrer',
                    ),
                  if (isAdmin &&
                      travail.statut == TravailStatut.enCours &&
                      onTerminer != null)
                    IconButton(
                      icon: const Icon(Icons.check_circle, color: Colors.green),
                      onPressed: onTerminer,
                      tooltip: 'Terminer',
                    ),
                  if (isAdmin &&
                      (travail.statut == TravailStatut.enAttente ||
                          travail.statut == TravailStatut.approuve) &&
                      onAnnuler != null)
                    IconButton(
                      icon: const Icon(Icons.cancel, color: Colors.orange),
                      onPressed: onAnnuler,
                      tooltip: 'Annuler',
                    ),
                  if (onSupprimer != null)
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: onSupprimer,
                      tooltip: 'Supprimer',
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 11, color: color)),
        ],
      ),
    );
  }
}
