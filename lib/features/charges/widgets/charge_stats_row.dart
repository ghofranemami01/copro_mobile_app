import 'package:flutter/material.dart';

class ChargeStatsRow extends StatelessWidget {
  final Map<String, dynamic> stats;

  const ChargeStatsRow({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      color: Colors.white,
      child: Row(
        children: [
          _buildStatCard(
              'Total', stats['total'].toString(), Icons.receipt, Colors.blue),
          _buildStatCard(
              'Fixes', stats['fixes'].toString(), Icons.build, Colors.green),
          _buildStatCard('Travaux', stats['travaux'].toString(),
              Icons.construction, Colors.orange),
          _buildStatCard('Variables', stats['variables'].toString(),
              Icons.water_drop, Colors.blueGrey),
        ],
      ),
    );
  }

  Widget _buildStatCard(
      String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.bold, color: color),
            ),
            Text(label,
                style: const TextStyle(fontSize: 10, color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}
