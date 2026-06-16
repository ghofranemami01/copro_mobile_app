import 'package:flutter/material.dart';

class DashboardShimmerCard extends StatelessWidget {
  final bool compact;
  final bool tall;

  const DashboardShimmerCard({
    super.key,
    this.compact = false,
    this.tall = false,
  });

  @override
  Widget build(BuildContext context) {
    final height = tall ? 180.0 : (compact ? 100.0 : 140.0);
    return Container(
      height: height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 14,
            color: Colors.grey.shade200,
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            height: 18,
            color: Colors.grey.shade200,
          ),
          const SizedBox(height: 8),
          Container(
            width: 80,
            height: 24,
            color: Colors.grey.shade200,
          ),
        ],
      ),
    );
  }
}
