import 'package:flutter/material.dart';

class BudgetProgressBar extends StatelessWidget {
  final double value; // 0-100
  final double height;
  final Color? color;
  final Color? backgroundColor;
  final String? label;
  final String? valueLabel;

  const BudgetProgressBar({
    super.key,
    required this.value,
    this.height = 8,
    this.color,
    this.backgroundColor,
    this.label,
    this.valueLabel,
  });

  @override
  Widget build(BuildContext context) {
    final progressColor = color ?? _getProgressColor(value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null || valueLabel != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (label != null)
                  Text(
                    label!,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.grey,
                    ),
                  ),
                if (valueLabel != null)
                  Text(
                    valueLabel!,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: progressColor,
                    ),
                  ),
              ],
            ),
          ),
        ClipRRect(
          borderRadius: BorderRadius.circular(height / 2),
          child: LinearProgressIndicator(
            value: _clampValue(value) / 100,
            backgroundColor: backgroundColor ?? Colors.grey.shade200,
            valueColor: AlwaysStoppedAnimation<Color>(progressColor),
            minHeight: height,
          ),
        ),
      ],
    );
  }

  double _clampValue(double v) => v.clamp(0, 100);

  Color _getProgressColor(double v) {
    if (v <= 70) return Colors.green;
    if (v <= 90) return Colors.orange;
    return Colors.red;
  }
}
