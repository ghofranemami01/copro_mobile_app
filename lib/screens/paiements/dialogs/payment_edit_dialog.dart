// lib/screens/paiements/dialogs/payment_edit_dialog.dart
import 'package:flutter/material.dart';

import '../../../../services/unified_payment_service.dart';
import '../../../../utils/constants.dart';

class PaymentEditDialog extends StatefulWidget {
  final Map<String, dynamic> payment;
  final VoidCallback onSuccess;

  const PaymentEditDialog({
    super.key,
    required this.payment,
    required this.onSuccess,
  });

  @override
  State<PaymentEditDialog> createState() => _PaymentEditDialogState();

  static Future<void> show({
    required BuildContext context,
    required Map<String, dynamic> payment,
    required VoidCallback onSuccess,
  }) {
    return showDialog(
      context: context,
      builder: (context) => PaymentEditDialog(
        payment: payment,
        onSuccess: onSuccess,
      ),
    );
  }
}

class _PaymentEditDialogState extends State<PaymentEditDialog> {
  final _formKey = GlobalKey<FormState>();
  final _montantController = TextEditingController();
  final _referenceController = TextEditingController();
  final _descriptionController = TextEditingController();
  String _modePaiement = 'especes';
  String _status = 'paid';
  bool _isLoading = false;

  final _service = UnifiedPaymentService();

  @override
  void initState() {
    super.initState();
    _montantController.text = (widget.payment['montant'] ?? 0).toString();
    _referenceController.text = widget.payment['reference'] ?? '';
    _descriptionController.text = widget.payment['description'] ?? '';
    _modePaiement = widget.payment['modePaiement'] ?? 'especes';
    _status = widget.payment['status'] ?? 'paid';
  }

  @override
  void dispose() {
    _montantController.dispose();
    _referenceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _updatePayment() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final montant = double.tryParse(_montantController.text) ?? 0;
    if (montant <= 0) {
      _showError('Veuillez entrer un montant valide');
      setState(() => _isLoading = false);
      return;
    }

    final result = await _service.updatePayment(
      paymentId: widget.payment['id'],
      montant: montant,
      modePaiement: _modePaiement,
      status: _status,
    );

    setState(() => _isLoading = false);

    if (!mounted) return;

    if (result['success'] == true) {
      widget.onSuccess();
      if (mounted) Navigator.pop(context);
      _showSuccess('Paiement modifié avec succès');
    } else {
      _showError(result['message'] ?? 'Erreur lors de la modification');
    }
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.green),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSmall = MediaQuery.of(context).size.width < 600;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          const Icon(Icons.edit, color: AppColors.primaryDark),
          const SizedBox(width: 8),
          Text(
            'Modifier le paiement',
            style: TextStyle(fontSize: isSmall ? 18 : 20),
          ),
        ],
      ),
      content: SizedBox(
        width: isSmall ? MediaQuery.of(context).size.width * 0.9 : 450,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _referenceController,
                  decoration: InputDecoration(
                    labelText: 'Référence',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    prefixIcon: const Icon(Icons.numbers),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _montantController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Montant (DT)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    prefixIcon: const Icon(Icons.attach_money),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) return 'Veuillez entrer un montant';
                    if (double.tryParse(value) == null) return 'Montant invalide';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                const Text('Mode de paiement', style: TextStyle(fontWeight: FontWeight.w500)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    _buildModeButton('Espèces', 'especes', Icons.money),
                    _buildModeButton('Chèque', 'cheque', Icons.receipt),
                    _buildModeButton('Carte', 'carte', Icons.credit_card),
                    _buildModeButton('Virement', 'virement', Icons.account_balance),
                  ],
                ),
                const SizedBox(height: 12),
                const Text('Statut', style: TextStyle(fontWeight: FontWeight.w500)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    _buildStatusButton('Payé', 'paid', Colors.green),
                    _buildStatusButton('Partiel', 'partial', Colors.orange),
                    _buildStatusButton('En attente', 'pending', Colors.grey),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Description',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    prefixIcon: const Icon(Icons.description),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _updatePayment,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryDark,
            foregroundColor: Colors.white,
          ),
          child: _isLoading
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Enregistrer'),
        ),
      ],
    );
  }

  Widget _buildModeButton(String label, String value, IconData icon) {
    final isSelected = _modePaiement == value;
    return GestureDetector(
      onTap: () => setState(() => _modePaiement = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryDark.withOpacity(0.1) : Colors.white,
          border: Border.all(color: isSelected ? AppColors.primaryDark : AppColors.divider, width: isSelected ? 2 : 1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isSelected ? AppColors.primaryDark : Colors.grey),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 12, color: isSelected ? AppColors.primaryDark : Colors.grey)),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusButton(String label, String value, Color color) {
    final isSelected = _status == value;
    return GestureDetector(
      onTap: () => setState(() => _status = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Colors.white,
          border: Border.all(color: isSelected ? color : AppColors.divider, width: isSelected ? 2 : 1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label, style: TextStyle(fontSize: 12, color: isSelected ? color : Colors.grey)),
      ),
    );
  }
}