import 'package:flutter/material.dart';

class PaymentModeSelector extends StatelessWidget {
  final String selectedMode;
  final ValueChanged<String> onModeSelected;
  final bool showScanButton;
  final VoidCallback? onScanPressed;
  final bool isScanning;

  static const List<Map<String, dynamic>> modes = [
    {'value': 'especes', 'label': 'Espèces', 'icon': Icons.money, 'color': Color(0xFF10B981)},
    {'value': 'cheque', 'label': 'Chèque', 'icon': Icons.receipt, 'color': Color(0xFF3B82F6)},
    {'value': 'carte', 'label': 'Carte', 'icon': Icons.credit_card, 'color': Color(0xFFF59E0B)},
    {'value': 'virement', 'label': 'Virement', 'icon': Icons.account_balance, 'color': Color(0xFF8B5CF6)},
  ];

  const PaymentModeSelector({
    super.key,
    required this.selectedMode,
    required this.onModeSelected,
    this.showScanButton = false,
    this.onScanPressed,
    this.isScanning = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Mode de paiement', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final isSmall = constraints.maxWidth < 400;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ...modes.map((mode) {
                  final isSelected = selectedMode == mode['value'];
                  final color = mode['color'] as Color;

                  return ChoiceChip(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(mode['icon'] as IconData, size: isSmall ? 14 : 16, color: isSelected ? color : Colors.grey),
                        if (!isSmall) const SizedBox(width: 6),
                        if (!isSmall) Text(mode['label'] as String, style: TextStyle(fontSize: 13, color: isSelected ? color : Colors.grey)),
                      ],
                    ),
                    selected: isSelected,
                    onSelected: (_) => onModeSelected(mode['value'] as String),
                    selectedColor: color.withOpacity(0.15),
                    backgroundColor: Colors.grey.shade50,
                    labelStyle: TextStyle(
                      fontSize: isSmall ? 12 : 13,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                      color: isSelected ? color : Colors.grey,
                    ),
                    shape: StadiumBorder(
                      side: BorderSide(
                        color: isSelected ? color : Colors.grey.shade300,
                        width: 1,
                      ),
                    ),
                    padding: EdgeInsets.symmetric(horizontal: isSmall ? 10 : 14, vertical: isSmall ? 6 : 8),
                  );
                }).toList(),
                if (showScanButton && selectedMode == 'cheque')
                  GestureDetector(
                    onTap: isScanning ? null : onScanPressed,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.blue, width: 0.8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          isScanning
                              ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                              : const Icon(Icons.camera_alt, size: 14, color: Colors.blue),
                          const SizedBox(width: 6),
                          Text(
                            isScanning ? 'Scan...' : 'Scanner',
                            style: TextStyle(fontSize: 11, color: Colors.blue),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}