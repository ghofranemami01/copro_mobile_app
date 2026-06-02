import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PaymentPdfService {
  static PdfColor _color(int r, int g, int b, [double opacity = 1.0]) =>
      PdfColor(r / 255, g / 255, b / 255, opacity);

  static pw.TextStyle _textStyle({
    double? fontSize,
    bool bold = false,
    PdfColor? color,
  }) =>
      pw.TextStyle(
        fontSize: fontSize ?? 11,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        color: color ?? PdfColors.black,
      );

  static double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  static Future<void> generateReceipt({
    required Map<String, dynamic> row,
    required Map<String, dynamic> payment,
    required String Function(double) formatCurrency,
    required String Function(int) getMonthName,
    required String Function(String) getModePaiementLabel,
    required double montantPaye,
    required String modePaiement,
    required String reference,
    required double resteCredit,
    required List<Map<String, dynamic>> moisPayes,
  }) async {
    final pdf = pw.Document();
    final now = DateTime.now();
    final formattedDate = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
    final formattedTime = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final numeroRecu = payment['reference'] ?? reference;

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _buildHeader(numeroRecu, formattedDate, formattedTime),
            pw.SizedBox(height: 20),
            _buildCoproprietaireSection(row),
            pw.SizedBox(height: 20),
            _buildPaymentDetailsSection(
              montantPaye: montantPaye,
              datePaiement: now,
              reference: numeroRecu,
              modePaiement: modePaiement,
              formatCurrency: formatCurrency,
              getModePaiementLabel: getModePaiementLabel,
            ),
            pw.SizedBox(height: 20),
            _buildMonthsSection(
              moisPayes: moisPayes,
              formatCurrency: formatCurrency,
              getMonthName: getMonthName,
            ),

            pw.SizedBox(height: 30),
            _buildSignaturesSection(),
          ],
        ),
      ),
    );

    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name: 'Recu_$numeroRecu.pdf',
    );
  }

  static pw.Widget _buildHeader(String numeroRecu, String formattedDate, String formattedTime) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(20),
      decoration: pw.BoxDecoration(
        color: _color(27, 73, 101),
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Column(
        children: [
          pw.Text('RECU DE PAIEMENT', style: _textStyle(fontSize: 20, bold: true, color: PdfColors.white)),
          pw.SizedBox(height: 5),
          pw.Text('SYNDIC DE COPROPRIETE', style: _textStyle(fontSize: 12, color: PdfColors.white)),
          pw.SizedBox(height: 15),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
            children: [
              _infoBadge('Ref', 'N° $numeroRecu'),
              _infoBadge('Date', formattedDate),
              _infoBadge('Heure', formattedTime),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _infoBadge(String label, String text) => pw.Column(
    children: [
      pw.Text(label, style: _textStyle(fontSize: 9, bold: true, color: PdfColors.white)),
      pw.Text(text, style: _textStyle(fontSize: 9, color: PdfColors.white)),
    ],
  );

  static pw.Widget _buildCoproprietaireSection(Map<String, dynamic> row) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _color(200, 200, 200), width: 1),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      padding: const pw.EdgeInsets.all(12),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('INFORMATIONS', style: _textStyle(fontSize: 12, bold: true, color: _color(27, 73, 101))),
          pw.SizedBox(height: 10),
          _infoRow('Nom', row['coproprietaire'] ?? 'Non specifie'),
          _infoRow('Appartement', 'N° ${row['apartment'] ?? row['numero'] ?? 'N/A'}'),
          _infoRow('Residence', row['residenceName'] ?? 'Residence inconnue'),
        ],
      ),
    );
  }

  static pw.Widget _buildPaymentDetailsSection({
    required double montantPaye,
    required DateTime datePaiement,
    required String reference,
    required String modePaiement,
    required String Function(double) formatCurrency,
    required String Function(String) getModePaiementLabel,
  }) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _color(200, 200, 200), width: 1),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      padding: const pw.EdgeInsets.all(12),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('DETAILS DU PAIEMENT', style: _textStyle(fontSize: 12, bold: true, color: _color(27, 73, 101))),
          pw.SizedBox(height: 10),
          _amountRow('Montant total paye', formatCurrency(montantPaye)),
          _infoRow('Date', '${datePaiement.day}/${datePaiement.month}/${datePaiement.year}'),
          _infoRow('Heure', '${datePaiement.hour}:${datePaiement.minute.toString().padLeft(2, '0')}'),
          _infoRow('Mode de paiement', getModePaiementLabel(modePaiement)),
          _infoRow('Reference', reference),
        ],
      ),
    );
  }

  static pw.Widget _buildMonthsSection({
    required List<Map<String, dynamic>> moisPayes,
    required String Function(double) formatCurrency,
    required String Function(int) getMonthName,
  }) {
    if (moisPayes.isEmpty) return pw.SizedBox();

    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _color(200, 200, 200), width: 1),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      padding: const pw.EdgeInsets.all(12),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('REPARTITION DU PAIEMENT PAR MOIS :',
              style: _textStyle(fontSize: 12, bold: true, color: _color(27, 73, 101))),
          pw.SizedBox(height: 10),
          ...moisPayes.map((mp) {
            // Conversion safe en double
            final mois = mp['mois'] as int;
            final annee = mp['annee'] as int;
            final double montantPayeMois = _toDouble(mp['montantPaye']);
            final double chargeMensuelle = _toDouble(mp['chargeMensuelle'] ?? montantPayeMois);
            final bool isFullPayment = mp['isFullPayment'] == true;
            final bool isFuture = mp['isFuture'] == true;
            final double dejaPayeAvant = _toDouble(mp['dejaPayeAvant'] ?? 0);

            final double totalPaye = dejaPayeAvant + montantPayeMois;
            final double reste = chargeMensuelle - totalPaye;

            String statusText;
            PdfColor statusColor;
            String detailText;

            if (isFuture) {
              statusColor = _color(21, 101, 192);
              if (totalPaye >= chargeMensuelle - 0.01) {
                statusText = 'PAYE EN AVANCE (COMPLET)';
                detailText = formatCurrency(montantPayeMois);
              } else {
                statusText = 'PAYE EN AVANCE (PARTIEL)';
                detailText = '${formatCurrency(montantPayeMois)} sur ${formatCurrency(chargeMensuelle)}';
              }
            } else if (totalPaye >= chargeMensuelle - 0.01) {
              statusColor = _color(46, 125, 50);
              statusText = 'PAYE INTEGRALEMENT';
              detailText = formatCurrency(montantPayeMois);
            } else {
              statusColor = _color(255, 152, 0);
              statusText = 'PAYE PARTIELLEMENT';
              detailText = '${formatCurrency(montantPayeMois)} sur ${formatCurrency(chargeMensuelle)}';
            }

            return pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 12),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    children: [
                      pw.Text('- ', style: _textStyle(fontSize: 10, color: statusColor)),
                      pw.Text('${getMonthName(mois)} $annee :', style: _textStyle(fontSize: 10, bold: true)),
                    ],
                  ),
                  pw.SizedBox(height: 4),
                  pw.Row(
                    children: [
                      pw.Text('  ', style: _textStyle(fontSize: 10)),
                      pw.Text('$statusText : $detailText',
                          style: _textStyle(fontSize: 9, color: statusColor)),
                    ],
                  ),
                  if (dejaPayeAvant > 0) ...[
                    pw.SizedBox(height: 2),
                    pw.Row(
                      children: [
                        pw.Text('    ', style: _textStyle(fontSize: 10)),
                        pw.Text('(Deja paye avant: ${formatCurrency(dejaPayeAvant)})',
                            style: _textStyle(fontSize: 8, color: _color(100, 100, 100))),
                      ],
                    ),
                  ],
                  if (reste > 0.01 && totalPaye < chargeMensuelle - 0.01) ...[
                    pw.SizedBox(height: 2),
                    pw.Row(
                      children: [
                        pw.Text('    ', style: _textStyle(fontSize: 10)),
                        pw.Text('Reste a payer: ${formatCurrency(reste)}',
                            style: _textStyle(fontSize: 8, color: _color(200, 80, 0))),
                      ],
                    ),
                  ],
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }



  static pw.Widget _buildSignaturesSection() {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.end,
      children: [
        _signatureBlock('Signature du syndic', '(Cachet et signature)'),
      ],
    );
  }

  static pw.Widget _signatureBlock(String title, String subtitle) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(title, style: _textStyle(fontSize: 9, color: _color(100, 100, 100))),
      pw.SizedBox(height: 40),
      pw.Container(width: 180, height: 1, color: _color(100, 100, 100)),
      pw.SizedBox(height: 4),
      pw.Text(subtitle, style: _textStyle(fontSize: 8, color: _color(150, 150, 150))),
    ],
  );

  static pw.Widget _infoRow(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 4),
    child: pw.Row(
      children: [
        pw.Text('$label : ', style: _textStyle(fontSize: 10, color: _color(100, 100, 100))),
        pw.Expanded(child: pw.Text(value, style: _textStyle(fontSize: 10), textAlign: pw.TextAlign.right)),
      ],
    ),
  );

  static pw.Widget _amountRow(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 4),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text('$label : ', style: _textStyle(fontSize: 11, bold: true, color: _color(27, 73, 101))),
        pw.Text(value, style: _textStyle(fontSize: 13, bold: true, color: _color(46, 125, 50))),
      ],
    ),
  );
}