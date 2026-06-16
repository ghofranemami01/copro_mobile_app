import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';

class PaymentAmountField extends StatelessWidget {
  final TextEditingController controller;
  final String? hintText;
  final String? labelText;
  final bool autofocus;
  final Function(double)? onChanged;

  const PaymentAmountField({
    super.key,
    required this.controller,
    this.hintText,
    this.labelText,
    this.autofocus = false,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (labelText != null) ...[
          Text(
            labelText!,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 4),
        ],
        TextFormField(
          controller: controller,
          keyboardType: TextInputType.numberWithOptions(decimal: true),
          autofocus: autofocus,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
          onChanged: (value) {
            if (onChanged != null) {
              final montant = double.tryParse(value) ?? 0;
              onChanged!.call(montant);
            }
          },
          decoration: InputDecoration(
            hintText: hintText ?? '0,00',
            hintStyle: const TextStyle(fontSize: 14),
            suffixText: 'DT',
            suffixStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.primaryDark, width: 1.5),
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Veuillez entrer un montant';
            }
            final montant = double.tryParse(value);
            if (montant == null || montant <= 0) {
              return 'Montant invalide';
            }
            return null;
          },
        ),
      ],
    );
  }
}