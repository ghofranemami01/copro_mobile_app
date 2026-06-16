import 'package:flutter/material.dart';
import 'package:copro_mobile_app/data/models/dette_model.dart';

class DettePriorityBadge extends StatelessWidget {
  final DettePriorite priorite;

  const DettePriorityBadge({super.key, required this.priorite});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: priorite.prioriteColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(priorite.prioriteIcon, size: 10, color: priorite.prioriteColor),
          const SizedBox(width: 2),
          Text(
            priorite.prioriteLabel,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w500,
              color: priorite.prioriteColor,
            ),
          ),
        ],
      ),
    );
  }
}
