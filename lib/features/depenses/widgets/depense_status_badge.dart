import 'package:flutter/material.dart';
import 'package:copro_mobile_app/data/models/depense_model.dart';
import 'package:copro_mobile_app/shared/widgets/status_badge.dart';

/// Legacy DepenseStatusBadge - use StatusBadge.fromEnum instead.
/// 
/// Displays expense status with appropriate color, icon, and label.
/// 
/// @deprecated Use [StatusBadge.fromEnum] instead for better code reuse.
class DepenseStatusBadge extends StatelessWidget {
  final DepenseStatut statut;
  final bool showIcon;

  const DepenseStatusBadge({
    super.key,
    required this.statut,
    this.showIcon = true,
  });

  static const Map<DepenseStatut, Color> _statusColors = {
    DepenseStatut.payee: Colors.green,
    DepenseStatut.engagee: Colors.orange,
    DepenseStatut.prevue: Colors.blue,
    DepenseStatut.annulee: Colors.red,
  };

  static const Map<DepenseStatut, String> _statusLabels = {
    DepenseStatut.payee: 'Payée',
    DepenseStatut.engagee: 'Engagée',
    DepenseStatut.prevue: 'Prévue',
    DepenseStatut.annulee: 'Annulée',
  };

  static const Map<DepenseStatut, IconData> _statusIcons = {
    DepenseStatut.payee: Icons.check_circle,
    DepenseStatut.engagee: Icons.pending,
    DepenseStatut.prevue: Icons.schedule,
    DepenseStatut.annulee: Icons.cancel,
  };

  @override
  Widget build(BuildContext context) {
    return StatusBadge<DepenseStatut>.fromEnum(
      status: statut,
      statusColors: _statusColors,
      statusLabels: _statusLabels,
      statusIcons: _statusIcons,
      showIcon: showIcon,
    );
  }
}