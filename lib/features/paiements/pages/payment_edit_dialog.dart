// lib/screens/paiements/dialogs/payment_edit_dialog.dart

import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../services/unified_payment_service.dart';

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

  // ✅ Nouveaux contrôleurs pour les infos chèque
  final _checkNumberController = TextEditingController();
  final _checkBankController = TextEditingController();
  final _checkAgenceController = TextEditingController();
  final _checkBeneficiaireController = TextEditingController();
  final _checkDateController = TextEditingController();

  String _modePaiement = 'especes';
  String _status = 'paid';
  bool _isLoading = false;
  bool _isCheckPayment = false;

  final _service = UnifiedPaymentService();

  @override
  void initState() {
    super.initState();
    _montantController.text = (widget.payment['montant'] ?? 0).toString();
    _referenceController.text = widget.payment['reference'] ?? '';
    _descriptionController.text = widget.payment['description'] ?? '';
    _modePaiement = widget.payment['modePaiement'] ?? 'especes';
    _status = widget.payment['status'] ?? 'paid';
    _isCheckPayment = _modePaiement == 'cheque';

    // Charger les informations du chèque
    final checkInfo = widget.payment['checkInfo'];
    if (checkInfo != null && checkInfo is Map<String, dynamic>) {
      _checkNumberController.text = checkInfo['numeroCheque']?.toString() ?? checkInfo['numCheque']?.toString() ?? '';
      _checkBankController.text = checkInfo['banque']?.toString() ?? checkInfo['banqueEmettrice']?.toString() ?? '';
      _checkAgenceController.text = checkInfo['agence']?.toString() ?? '';
      _checkBeneficiaireController.text = checkInfo['aLOrdreDe']?.toString() ?? '';
      _checkDateController.text = checkInfo['dateEmission']?.toString() ?? checkInfo['dateCheque']?.toString() ?? '';
    } else {
      _checkNumberController.text = widget.payment['numCheque']?.toString() ?? '';
      _checkBankController.text = widget.payment['banqueEmettrice']?.toString() ?? '';
      _checkDateController.text = widget.payment['dateCheque']?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    _montantController.dispose();
    _referenceController.dispose();
    _descriptionController.dispose();
    _checkNumberController.dispose();
    _checkBankController.dispose();
    _checkAgenceController.dispose();
    _checkBeneficiaireController.dispose();
    _checkDateController.dispose();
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
      // ✅ Ajout des informations de chèque
      numCheque: _checkNumberController.text.trim(),
      banqueEmettrice: _checkBankController.text.trim(),
      dateCheque: _checkDateController.text.trim(),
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
        width: isSmall ? MediaQuery.of(context).size.width * 0.9 : 500,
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

                // ✅ Section chèque (affichée uniquement si mode chèque)
                if (_modePaiement == 'cheque') ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.receipt, size: 16, color: Colors.blue.shade700),
                            const SizedBox(width: 8),
                            Text(
                              'Informations du chèque',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue.shade700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _checkNumberController,
                          decoration: InputDecoration(
                            labelText: 'Numéro de chèque',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _checkBankController,
                          decoration: InputDecoration(
                            labelText: 'Banque',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _checkAgenceController,
                          decoration: InputDecoration(
                            labelText: 'Agence',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _checkBeneficiaireController,
                          decoration: InputDecoration(
                            labelText: 'Bénéficiaire',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _checkDateController,
                          decoration: InputDecoration(
                            labelText: 'Date d\'émission',
                            hintText: 'JJ/MM/AAAA',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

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
      onTap: () {
        setState(() {
          _modePaiement = value;
          _isCheckPayment = value == 'cheque';
        });
      },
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