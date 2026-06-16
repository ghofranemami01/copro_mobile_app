import 'package:flutter/material.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';

/// Reusable Status Badge widget for displaying status indicators.
/// 
/// Supports two usage patterns:
/// 1. Simple string-based (legacy)
/// 2. Generic enum-based (recommended)
/// 
/// Example with string (simple):
/// ```dart
/// StatusBadge(label: 'Payé', color: Colors.green)
/// ```
/// 
/// Example with enum (recommended):
/// ```dart
/// StatusBadge<PaymentStatus>.fromEnum(
///   status: PaymentStatus.paid,
///   statusColors: {...},
///   statusLabels: {...},
///   statusIcons: {...},
/// )
/// ```
class StatusBadge<T extends Enum?> extends StatelessWidget {
  // Simple string-based constructor
  const StatusBadge({
    super.key,
    this.label,
    this.color,
    this.icon,
    this.showIcon = true,
    this.fontSize = 12,
    this.iconSize = 14,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
  })  : status = null,
        statusColors = null,
        statusLabels = null,
        statusIcons = null;

  // Generic enum-based constructor
  const StatusBadge.fromEnum({
    super.key,
    required T status,
    required Map<T, Color> statusColors,
    required Map<T, String> statusLabels,
    required Map<T, IconData> statusIcons,
    this.showIcon = true,
    this.fontSize = 12,
    this.iconSize = 14,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
  })  : status = status,
        label = null,
        color = null,
        icon = null,
        statusColors = statusColors,
        statusLabels = statusLabels,
        statusIcons = statusIcons;

  final String? label;
  final Color? color;
  final IconData? icon;
  final T? status;
  final Map<T, Color>? statusColors;
  final Map<T, String>? statusLabels;
  final Map<T, IconData>? statusIcons;
  final bool showIcon;
  final double fontSize;
  final double iconSize;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    late String displayLabel;
    late Color displayColor;
    late IconData? displayIcon;

    if (status != null && statusColors != null) {
      // Generic enum mode
      displayLabel = statusLabels?[status] ?? status.toString();
      displayColor = statusColors?[status] ?? AppColors.primaryDark;
      displayIcon = statusIcons?[status];
    } else {
      // Simple string mode
      displayLabel = label ?? 'Unknown';
      displayColor = color ?? AppColors.primaryDark;
      displayIcon = icon;
    }

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: displayColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: displayColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showIcon && displayIcon != null) ...[
            Icon(displayIcon, size: iconSize, color: displayColor),
            const SizedBox(width: 6),
          ],
          Text(
            displayLabel,
            style: TextStyle(
              color: displayColor,
              fontWeight: FontWeight.w600,
              fontSize: fontSize,
            ),
          ),
        ],
      ),
    );
  }
}
