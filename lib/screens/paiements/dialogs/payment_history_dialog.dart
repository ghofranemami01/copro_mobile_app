import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../models/paiement_model.dart';
import '../../../services/payment_pdf_service.dart';
import '../../../utils/constants.dart';

class PaymentHistoryDialog extends StatelessWidget {
  final Map<String, dynamic> row;
  final List<PaymentModel> payments;
  final String Function(double) formatCurrency;
  final String Function(int) getMonthName;

  const PaymentHistoryDialog({
    super.key,
    required this.row,
    required this.payments,
    required this.formatCurrency,
    required this.getMonthName,
  });

  static Future<void> show({
    required BuildContext context,
    required Map<String, dynamic> row,
    required List<PaymentModel> payments,
    required String Function(double) formatCurrency,
    required String Function(int) getMonthName,
  }) {
    return showDialog(
      context: context,
      builder: (context) => PaymentHistoryDialog(
        row: row,
        payments: payments,
        formatCurrency: formatCurrency,
        getMonthName: getMonthName,
      ),
    );
  }

  double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  /// Récupère la charge mensuelle depuis Firestore
  Future<double> _getChargeMensuelle() async {
    try {
      final residenceId = row['residenceId']?.toString();
      if (residenceId != null && residenceId.isNotEmpty) {
        final chargesSnapshot = await FirebaseFirestore.instance
            .collection('charges')
            .where('residenceId', isEqualTo: residenceId)
            .where('statut', isEqualTo: 'ACTIVE')
            .where('type_charge', isEqualTo: 'FIXE')
            .where('categorie', isEqualTo: 'COURANTE')
            .limit(1)
            .get();

        if (chargesSnapshot.docs.isNotEmpty) {
          final chargeData = chargesSnapshot.docs.first.data();
          final montant = chargeData['montant'];
          if (montant is num) {
            return montant.toDouble();
          }
        }
      }

      final appartementSnapshot = await FirebaseFirestore.instance
          .collection('appartements')
          .doc(row['id']?.toString())
          .get();

      if (appartementSnapshot.exists) {
        final aptData = appartementSnapshot.data();
        if (aptData != null && aptData['chargeMensuelle'] != null) {
          final charge = aptData['chargeMensuelle'];
          if (charge is num) {
            return charge.toDouble();
          }
        }
      }

      return 40.0;
    } catch (e) {
      print('Erreur récupération charge: $e');
      return 40.0;
    }
  }

  bool _isFutureMonth(int mois, int annee) {
    final now = DateTime.now();
    final dateMois = DateTime(annee, mois);
    final dateActuelle = DateTime(now.year, now.month);
    return dateMois.isAfter(dateActuelle);
  }

  @override
  Widget build(BuildContext context) {
    final totalMontant = payments.fold<double>(0, (sum, p) => sum + p.montant);
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final isSmallScreen = screenWidth < 600;

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: isSmallScreen ? 16 : 24,
        vertical: isSmallScreen ? 16 : 24,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      elevation: 0,
      backgroundColor: Colors.white,
      child: Container(
        width: isSmallScreen ? double.infinity : 560,
        height: isSmallScreen ? screenHeight * 0.85 : 620,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 20,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              decoration: BoxDecoration(
                color: AppColors.primaryDark,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(28),
                  topRight: Radius.circular(28),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Historique des paiements',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Appartement ${row['apartment'] ?? row['numero']} • ${row['coproprietaire'] ?? ''}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withOpacity(0.8),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(Icons.more_vert, size: 18, color: Colors.white),
                    ),
                    onSelected: (value) async {
                      if (value == 'print_all') {
                        await _printAllPayments(context);
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'print_all',
                        child: Row(
                          children: [
                            Icon(Icons.print, size: 18),
                            SizedBox(width: 12),
                            Text('Imprimer tout l\'historique'),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(Icons.close, size: 18, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),

            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.success.withOpacity(0.1),
                    AppColors.success.withOpacity(0.05),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.success.withOpacity(0.2), width: 1),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.success.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.paid, size: 22, color: AppColors.success),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total des paiements',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                      ),
                      Text(
                        formatCurrency(totalMontant),
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.primaryDark.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.receipt_long, size: 16, color: AppColors.primaryDark),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'LISTE DES PAIEMENTS',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: AppColors.primaryDark.withOpacity(0.8),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${payments.length} paiement${payments.length > 1 ? 's' : ''}',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Colors.grey[600]),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 0.5),

            Expanded(
              child: payments.isEmpty
                  ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.receipt_long, size: 36, color: Colors.grey[400]),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Aucun paiement',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey[500],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Cet appartement n\'a pas encore de paiements',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[400],
                      ),
                    ),
                  ],
                ),
              )
                  : ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                itemCount: payments.length,
                itemBuilder: (BuildContext context, int index) => _buildPaymentCard(context, payments[index]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentCard(BuildContext context, PaymentModel payment) {
    final isPaid = payment.isPaid;
    final isPartial = payment.isPartial;
    final statusColor = isPaid ? Colors.green : (isPartial ? Colors.orange : Colors.grey);
    final statusIcon = isPaid ? Icons.check_circle : (isPartial ? Icons.warning : Icons.pending);

    // Récupération DIRECTE des informations du chèque
    final isCheckPayment = payment.modePaiement == 'cheque';
    final String checkNumber = payment.numCheque ?? payment.checkInfo?.numCheque ?? '';
    final String checkBank = payment.banqueEmettrice ?? payment.checkInfo?.banqueEmettrice ?? '';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200, width: 0.5),
      ),
      child: InkWell(
        onTap: () => _showPaymentDetailsDialog(context, payment),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(statusIcon, size: 20, color: statusColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatCurrency(payment.montant),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.grey[800],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Ref: ${payment.reference}',
                      style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (isCheckPayment && checkNumber.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Chèque: $checkNumber${checkBank.isNotEmpty ? ' • $checkBank' : ''}',
                          style: TextStyle(fontSize: 10, color: Colors.blue.shade600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, size: 18, color: Colors.grey[500]),
                onSelected: (value) async {
                  if (value == 'details') {
                    _showPaymentDetailsDialog(context, payment);
                  } else if (value == 'print') {
                    await _printSinglePayment(context, payment);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'details',
                    child: Row(
                      children: [
                        Icon(Icons.info_outline, size: 18),
                        SizedBox(width: 12),
                        Text('Détails du paiement'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'print',
                    child: Row(
                      children: [
                        Icon(Icons.print, size: 18),
                        SizedBox(width: 12),
                        Text('Imprimer ce reçu'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showPaymentDetailsDialog(BuildContext context, PaymentModel payment) async {
    // ✅ Récupérer directement les données depuis Firestore pour contourner les problèmes de modèle
    String checkNumber = '';
    String checkBank = '';
    String checkDate = '';
    bool isCheckPayment = payment.modePaiement == 'cheque';

    if (isCheckPayment) {
      try {
        // Lecture directe depuis Firestore
        final docSnapshot = await FirebaseFirestore.instance
            .collection('paiements')
            .doc(payment.id)
            .get();

        if (docSnapshot.exists) {
          final data = docSnapshot.data()!;

          // Récupérer depuis les champs racine
          checkNumber = data['numCheque']?.toString() ?? '';
          checkBank = data['banqueEmettrice']?.toString() ?? '';
          checkDate = data['dateCheque']?.toString() ?? '';

          // Si pas trouvé, chercher dans checkInfo
          if (checkNumber.isEmpty && data['checkInfo'] != null) {
            final checkInfo = data['checkInfo'] as Map<String, dynamic>;
            checkNumber = checkInfo['numCheque']?.toString() ?? '';
            checkBank = checkInfo['banqueEmettrice']?.toString() ?? '';
            checkDate = checkInfo['dateCheque']?.toString() ?? '';
          }

          print('📝 Infos chèque depuis Firestore:');
          print('   - Numéro: $checkNumber');
          print('   - Banque: $checkBank');
          print('   - Date: $checkDate');
        }
      } catch (e) {
        print('❌ Erreur lecture directe Firestore: $e');
        // Fallback: utiliser les données du modèle
        checkNumber = payment.numCheque ?? payment.checkInfo?.numCheque ?? '';
        checkBank = payment.banqueEmettrice ?? payment.checkInfo?.banqueEmettrice ?? '';
        checkDate = payment.dateCheque ?? payment.checkInfo?.dateCheque ?? '';
      }
    }

    final date = payment.datePaiement;
    final moisPayes = _extractMonthsPaid(payment);
    final formatCurrency = this.formatCurrency;
    final getMonthName = this.getMonthName;
    final hasCheckInfo = checkNumber.isNotEmpty || checkBank.isNotEmpty || checkDate.isNotEmpty;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          width: 450,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // En-tête
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primaryDark.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.receipt, size: 24, color: AppColors.primaryDark),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Détails du paiement',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const Divider(height: 20),

                // Informations générales
                _buildDetailRow('Montant', formatCurrency(payment.montant)),
                const SizedBox(height: 8),
                _buildDetailRow('Date', '${date.day}/${date.month}/${date.year}'),
                const SizedBox(height: 8),
                _buildDetailRow('Heure', '${date.hour}:${date.minute.toString().padLeft(2, '0')}'),
                const SizedBox(height: 8),
                _buildDetailRow('Mode', _getModePaiementLabel(payment.modePaiement)),
                const SizedBox(height: 8),
                _buildDetailRow('Référence', payment.reference),

                // Section chèque - TOUJOURS affichée si mode paiement = cheque
                if (isCheckPayment) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.blue.shade200, width: 1),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Titre de la section
                        Row(
                          children: [
                            Icon(Icons.receipt, size: 16, color: Colors.blue.shade700),
                            const SizedBox(width: 8),
                            Text(
                              'Informations du chèque',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue.shade700,
                              ),
                            ),
                          ],
                        ),
                        const Divider(color: Colors.blue, height: 16),
                        const SizedBox(height: 4),

                        // Numéro de chèque
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 100,
                                child: Text(
                                  'Numéro:',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.grey[600]),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  checkNumber.isNotEmpty ? checkNumber : 'Non renseigné',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: checkNumber.isNotEmpty ? FontWeight.w500 : FontWeight.normal,
                                    color: checkNumber.isNotEmpty ? Colors.grey[800] : Colors.grey[500],
                                    fontStyle: checkNumber.isNotEmpty ? FontStyle.normal : FontStyle.italic,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Banque (si disponible)
                        if (checkBank.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 100,
                                  child: Text(
                                    'Banque:',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.grey[600]),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    checkBank,
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // Date chèque (si disponible)
                        if (checkDate.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 100,
                                  child: Text(
                                    'Date chèque:',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.grey[600]),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    checkDate,
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // Message si aucune information
                        if (!hasCheckInfo)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.orange.shade200),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline, size: 14, color: Colors.orange.shade700),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Aucune information de chèque n\'a été enregistrée pour ce paiement.',
                                      style: TextStyle(fontSize: 11, color: Colors.orange.shade700),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],

                // Mois couverts
                if (moisPayes.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 8),
                  Text(
                    'Mois couverts:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: moisPayes.map((mp) => _buildMonthChip(mp, formatCurrency, getMonthName)).toList(),
                  ),
                ],

                const SizedBox(height: 20),

                // Boutons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Fermer'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          Navigator.pop(context);
                          await _printSinglePayment(context, payment);
                        },
                        icon: const Icon(Icons.print, size: 18),
                        label: const Text('Imprimer'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          backgroundColor: AppColors.primaryDark,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==================== LOGIQUE FIFO COMPLÈTE ====================

  Future<Map<String, double>> _calculerCumulGlobal() async {
    final Map<String, double> cumulParMois = {};

    for (var payment in payments) {
      final moisPayes = _extractMonthsPaid(payment);
      moisPayes.sort((a, b) => (a['ordre'] ?? 0).compareTo(b['ordre'] ?? 0));

      double montantRestant = payment.montant;

      for (var mp in moisPayes) {
        if (montantRestant <= 0.01) break;

        final int mois = mp['mois'] as int;
        final int annee = mp['annee'] as int;
        final String key = '${annee}_$mois';

        cumulParMois[key] = (cumulParMois[key] ?? 0.0) + mp['montantPaye'];
        montantRestant -= mp['montantPaye'];
      }
    }

    return cumulParMois;
  }

  Future<void> _printSinglePayment(BuildContext context, PaymentModel payment) async {
    try {
      final chargeMensuelle = await _getChargeMensuelle();
      final cumulGlobal = await _calculerCumulGlobal();

      final moisPayes = _extractMonthsPaid(payment);
      moisPayes.sort((a, b) => (a['ordre'] ?? 0).compareTo(b['ordre'] ?? 0));

      final Map<String, double> cumulAvant = {};
      for (var p in payments) {
        if (p.id == payment.id) break;

        final mpAvant = _extractMonthsPaid(p);
        mpAvant.sort((a, b) => (a['ordre'] ?? 0).compareTo(b['ordre'] ?? 0));

        double montantRestant = p.montant;
        for (var mp in mpAvant) {
          if (montantRestant <= 0.01) break;
          final String key = '${mp['annee']}_${mp['mois']}';
          cumulAvant[key] = (cumulAvant[key] ?? 0.0) + mp['montantPaye'];
          montantRestant -= mp['montantPaye'];
        }
      }

      final List<Map<String, dynamic>> moisAvecDetails = [];
      double totalResteApres = 0;

      for (var mp in moisPayes) {
        final int mois = mp['mois'] as int;
        final int annee = mp['annee'] as int;
        final String key = '${annee}_$mois';

        final double totalPaye = cumulGlobal[key] ?? 0.0;
        final double avant = cumulAvant[key] ?? 0.0;
        final double montantCePaiement = totalPaye - avant;

        if (montantCePaiement <= 0.01) continue;

        final bool estComplet = totalPaye >= chargeMensuelle - 0.01;
        final bool isFuture = _isFutureMonth(mois, annee);
        final double reste = chargeMensuelle - totalPaye;

        if (reste > 0.01 && !isFuture) {
          totalResteApres += reste;
        }

        moisAvecDetails.add({
          'mois': mois,
          'annee': annee,
          'montantPaye': montantCePaiement,
          'chargeMensuelle': chargeMensuelle,
          'isFullPayment': estComplet,
          'isFuture': isFuture,
        });
      }

      // Récupération des infos chèque pour l'impression
      String checkNumber = payment.numCheque ?? payment.checkInfo?.numCheque ?? '';
      String checkBank = payment.banqueEmettrice ?? payment.checkInfo?.banqueEmettrice ?? '';
      String checkDate = payment.dateCheque ?? payment.checkInfo?.dateCheque ?? '';

      // Tentative de récupération directe si les champs sont vides
      if (checkNumber.isEmpty && payment.modePaiement == 'cheque') {
        try {
          final docSnapshot = await FirebaseFirestore.instance
              .collection('paiements')
              .doc(payment.id)
              .get();

          if (docSnapshot.exists) {
            final data = docSnapshot.data()!;
            checkNumber = data['numCheque']?.toString() ?? '';
            checkBank = data['banqueEmettrice']?.toString() ?? '';
            checkDate = data['dateCheque']?.toString() ?? '';

            if (checkNumber.isEmpty && data['checkInfo'] != null) {
              final checkInfo = data['checkInfo'] as Map<String, dynamic>;
              checkNumber = checkInfo['numCheque']?.toString() ?? '';
              checkBank = checkInfo['banqueEmettrice']?.toString() ?? '';
              checkDate = checkInfo['dateCheque']?.toString() ?? '';
            }
          }
        } catch (e) {
          print('Erreur lecture directe pour impression: $e');
        }
      }

      final paymentData = {
        'reference': payment.reference,
        'montant': payment.montant,
        'modePaiement': payment.modePaiement,
        'date': payment.datePaiement.toIso8601String().split('T').first,
        'status': 'paid',
        'numCheque': checkNumber,
        'banqueEmettrice': checkBank,
        'dateCheque': checkDate,
      };

      await PaymentPdfService.generateReceipt(
        row: {
          'apartment': row['apartment'] ?? row['numero'],
          'coproprietaire': row['coproprietaire'],
          'residenceName': row['residenceName'] ?? 'Résidence',
        },
        payment: paymentData,
        formatCurrency: formatCurrency,
        getMonthName: getMonthName,
        getModePaiementLabel: _getModePaiementLabel,
        montantPaye: payment.montant,
        modePaiement: payment.modePaiement,
        reference: payment.reference,
        resteCredit: totalResteApres,
        moisPayes: moisAvecDetails,
      );
    } catch (e) {
      print('ERREUR impression: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de l\'impression: $e'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  Future<void> _printAllPayments(BuildContext context) async {
    try {
      final chargeMensuelle = await _getChargeMensuelle();
      final cumulGlobal = await _calculerCumulGlobal();

      final List<Map<String, dynamic>> allMonths = [];
      int ordre = 1;

      final Map<String, Map<String, dynamic>> moisMap = {};

      for (var payment in payments) {
        final moisPayes = _extractMonthsPaid(payment);
        for (var mp in moisPayes) {
          final String key = '${mp['annee']}_${mp['mois']}';
          if (!moisMap.containsKey(key)) {
            moisMap[key] = {
              'mois': mp['mois'],
              'annee': mp['annee'],
              'montantPaye': 0.0,
              'chargeMensuelle': chargeMensuelle,
            };
          }
          moisMap[key]!['montantPaye'] = (moisMap[key]!['montantPaye'] as double) + (mp['montantPaye'] as double);
        }
      }

      final sortedKeys = moisMap.keys.toList()
        ..sort((a, b) {
          final aParts = a.split('_');
          final bParts = b.split('_');
          final yearCompare = int.parse(aParts[0]).compareTo(int.parse(bParts[0]));
          if (yearCompare != 0) return yearCompare;
          return int.parse(aParts[1]).compareTo(int.parse(bParts[1]));
        });

      for (var key in sortedKeys) {
        final moisData = moisMap[key]!;
        final int mois = moisData['mois'] as int;
        final int annee = moisData['annee'] as int;
        final double montantPaye = moisData['montantPaye'] as double;
        final bool estComplet = montantPaye >= chargeMensuelle - 0.01;
        final bool isFuture = _isFutureMonth(mois, annee);

        allMonths.add({
          'mois': mois,
          'annee': annee,
          'montantPaye': montantPaye,
          'chargeMensuelle': chargeMensuelle,
          'isFullPayment': estComplet,
          'isFuture': isFuture,
          'ordre': ordre++,
        });
      }

      final totalMontant = payments.fold<double>(0, (sum, p) => sum + p.montant);

      final paymentData = {
        'reference': 'HISTORIQUE_COMPLET',
        'montant': totalMontant,
        'modePaiement': 'multiple',
        'date': DateTime.now().toIso8601String().split('T').first,
        'status': 'history',
      };

      await PaymentPdfService.generateReceipt(
        row: {
          'apartment': row['apartment'] ?? row['numero'],
          'coproprietaire': row['coproprietaire'],
          'residenceName': row['residenceName'] ?? 'Résidence',
        },
        payment: paymentData,
        formatCurrency: formatCurrency,
        getMonthName: getMonthName,
        getModePaiementLabel: _getModePaiementLabel,
        montantPaye: totalMontant,
        modePaiement: 'multiple',
        reference: 'HISTORIQUE_COMPLET',
        resteCredit: 0,
        moisPayes: allMonths,
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de l\'impression: $e'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.grey[600]),
        ),
        Flexible(
          child: Text(
            value,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey[800]),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }

  Widget _buildMonthChip(Map<String, dynamic> mp, String Function(double) formatCurrency, String Function(int) getMonthName) {
    final mois = mp['mois'] as int;
    final annee = mp['annee'] as int;
    final montant = mp['montantPaye'] as double;
    final estComplet = (mp['isFullPayment'] as bool?) ?? false;
    final isFuture = (mp['isFuture'] as bool?) ?? false;

    Color getChipColor() {
      if (isFuture) return Colors.blue.shade700;
      if (estComplet) return AppColors.success;
      return AppColors.primaryDark;
    }

    Color getBgColor() {
      if (isFuture) return Colors.blue.shade50;
      if (estComplet) return AppColors.success.withOpacity(0.08);
      return Colors.blueGrey.withOpacity(0.08);
    }

    Color getBorderColor() {
      if (isFuture) return Colors.blue.shade200;
      if (estComplet) return AppColors.success.withOpacity(0.2);
      return Colors.blueGrey.withOpacity(0.2);
    }

    IconData getIcon() {
      if (isFuture) return Icons.trending_up;
      if (estComplet) return Icons.check_circle;
      return Icons.warning;
    }

    String getStatusText() {
      if (isFuture) return 'A';
      if (estComplet) return 'S';
      return 'P';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: getBgColor(),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: getBorderColor(),
          width: 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            getIcon(),
            size: 12,
            color: getChipColor(),
          ),
          const SizedBox(width: 6),
          Text(
            '${getMonthName(mois)} $annee',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: getChipColor(),
            ),
          ),
          Text(
            ' (${formatCurrency(montant)})',
            style: TextStyle(
              fontSize: 10,
              color: getChipColor(),
            ),
          ),
          const SizedBox(width: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: getChipColor().withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              getStatusText(),
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.bold,
                color: getChipColor(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _extractMonthsPaid(PaymentModel payment) {
    if (payment.hasAllocationDetails) {
      final sortedAllocs = List.from(payment.allocationDetails!)
        ..sort((a, b) => a.ordre.compareTo(b.ordre));

      return sortedAllocs.map((alloc) => ({
        'mois': alloc.mois,
        'annee': alloc.annee,
        'montantPaye': alloc.montant,
        'estComplet': false,
        'ordre': alloc.ordre,
      })).toList();
    }
    if (payment.hasMonthsCovered) {
      return payment.monthsCovered.asMap().entries.map((entry) {
        final index = entry.key;
        final mc = entry.value;
        return {
          'mois': mc.month,
          'annee': mc.year,
          'montantPaye': mc.amountPaid,
          'estComplet': mc.isFull,
          'ordre': index + 1,
        };
      }).toList();
    }
    return [];
  }

  String _getModePaiementLabel(String mode) {
    switch (mode) {
      case 'carte': return 'Carte bancaire';
      case 'cheque': return 'Chèque';
      case 'especes': return 'Espèces';
      case 'virement': return 'Virement';
      default: return mode;
    }
  }
}

void showPaymentHistoryDialog({
  required BuildContext context,
  required Map<String, dynamic> row,
  required List<PaymentModel> payments,
  required String Function(double) formatCurrency,
  required String Function(int) getMonthName,
}) {
  PaymentHistoryDialog.show(
    context: context,
    row: row,
    payments: payments,
    formatCurrency: formatCurrency,
    getMonthName: getMonthName,
  );
}