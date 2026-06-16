import 'dart:io';
import 'package:copro_mobile_app/data/models/charge_model.dart';
import 'package:copro_mobile_app/data/models/dette_model.dart';
import 'package:copro_mobile_app/data/models/user_model.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:copro_mobile_app/data/repositories/dette_repository.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/features/charges/services/charge_service.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/app_drawer.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

enum RapportType {
  paiements,
  impayes,
  recouvrement,
  charges,
  utilisateurs,
  appartements,
  bilanMensuel,
  topRetardataires,
}

class RapportInfo {
  final RapportType type;
  final String title;
  final String icon;
  final String description;
  final Color color;

  RapportInfo({
    required this.type,
    required this.title,
    required this.icon,
    required this.description,
    required this.color,
  });
}

class RapportsPage extends StatefulWidget {
  const RapportsPage({super.key});

  @override
  State<RapportsPage> createState() => _RapportsPageState();
}

class _RapportsPageState extends State<RapportsPage>
    with TickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final FirestoreService _firestoreService;
  late final ChargeService _chargeService;
  late final DetteRepository _detteRepo;
  late final AuthService _authService;
  late final AnimationController _animationController;

  RapportType _selectedType = RapportType.paiements;
  int _selectedYear = DateTime.now().year;
  int? _selectedMonth;
  bool _isLoading = false;
  bool _isGenerating = false;
  bool _hasError = false;

  List<UserModel> _users = [];
  List<ChargeModel> _charges = [];
  List<DetteModel> _dettes = [];
  List<Map<String, dynamic>> _appartements = [];

  final List<RapportInfo> _rapports = [
    RapportInfo(
      type: RapportType.paiements,
      title: 'Rapport des paiements',
      icon: '💳',
      description: 'Historique complet des paiements par période',
      color: Colors.green,
    ),
    RapportInfo(
      type: RapportType.impayes,
      title: 'Rapport des impayés',
      icon: '⚠️',
      description: 'Liste des dettes impayées et partiellement payées',
      color: Colors.red,
    ),
    RapportInfo(
      type: RapportType.recouvrement,
      title: 'Taux de recouvrement',
      icon: '📊',
      description: 'Analyse du taux de recouvrement par période',
      color: Colors.blue,
    ),
    RapportInfo(
      type: RapportType.charges,
      title: 'Rapport des charges',
      icon: '🧾',
      description: 'Liste des charges actives et leur répartition',
      color: Colors.orange,
    ),
    RapportInfo(
      type: RapportType.utilisateurs,
      title: 'Annuaire utilisateurs',
      icon: '👥',
      description: 'Liste complète des copropriétaires',
      color: Colors.purple,
    ),
    RapportInfo(
      type: RapportType.appartements,
      title: 'Inventaire appartements',
      icon: '🏠',
      description: 'Liste des appartements avec occupants',
      color: Colors.teal,
    ),
    RapportInfo(
      type: RapportType.bilanMensuel,
      title: 'Bilan mensuel',
      icon: '📈',
      description: 'Évolution des paiements sur 12 mois',
      color: Colors.indigo,
    ),
    RapportInfo(
      type: RapportType.topRetardataires,
      title: 'Top retardataires',
      icon: '🏆',
      description: 'Classement des plus gros impayés',
      color: Colors.amber,
    ),
  ];

  final List<int> _years = List.generate(5, (i) => DateTime.now().year - 2 + i);
  final List<Map<String, dynamic>> _months = [
    {'value': null, 'label': 'Année complète'},
    {'value': 1, 'label': 'Janvier'},
    {'value': 2, 'label': 'Février'},
    {'value': 3, 'label': 'Mars'},
    {'value': 4, 'label': 'Avril'},
    {'value': 5, 'label': 'Mai'},
    {'value': 6, 'label': 'Juin'},
    {'value': 7, 'label': 'Juillet'},
    {'value': 8, 'label': 'Août'},
    {'value': 9, 'label': 'Septembre'},
    {'value': 10, 'label': 'Octobre'},
    {'value': 11, 'label': 'Novembre'},
    {'value': 12, 'label': 'Décembre'},
  ];

  @override
  void initState() {
    super.initState();
    _firestoreService = FirestoreService();
    _chargeService = ChargeService();
    _detteRepo = DetteRepository();
    _authService = AuthService();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _loadData();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final users = await _firestoreService.getAllUsers();
      final charges = await _chargeService.getAllCharges();
      final dettes = await _detteRepo.getAll();
      final appartements = await _firestoreService.getAllAppartements();

      setState(() {
        _users = users;
        _charges = charges;
        _dettes = dettes;
        _appartements = appartements;
        _isLoading = false;
        _animationController.forward();
      });
    } catch (e) {
      debugPrint('❌ Erreur chargement données: $e');
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  Future<void> _genererRapport() async {
    setState(() => _isGenerating = true);

    try {
      switch (_selectedType) {
        case RapportType.paiements:
          await _genererRapportPaiements();
          break;
        case RapportType.impayes:
          await _genererRapportImpayes();
          break;
        case RapportType.recouvrement:
          await _genererRapportRecouvrement();
          break;
        case RapportType.charges:
          await _genererRapportCharges();
          break;
        case RapportType.utilisateurs:
          await _genererRapportUtilisateurs();
          break;
        case RapportType.appartements:
          await _genererRapportAppartements();
          break;
        case RapportType.bilanMensuel:
          await _genererRapportBilanMensuel();
          break;
        case RapportType.topRetardataires:
          await _genererRapportTopRetardataires();
          break;
      }

      _showSnackBar('Rapport généré avec succès', Colors.green);
    } catch (e) {
      debugPrint('❌ Erreur génération rapport: $e');
      _showSnackBar('Erreur lors de la génération: $e', Colors.red);
    } finally {
      setState(() => _isGenerating = false);
    }
  }

  Future<void> _genererRapportPaiements() async {
    // TODO: Récupérer les paiements réels
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              'Rapport des paiements - ${_selectedYear}${_selectedMonth != null ? ' - ${_getMonthLabel(_selectedMonth!)}' : ''}',
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Total des paiements: 0 DT',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 20),
          pw.Table(
            border: pw.TableBorder.all(),
            children: [
              pw.TableRow(
                children: [
                  _buildTableHeaderCell('Date'),
                  _buildTableHeaderCell('Appartement'),
                  _buildTableHeaderCell('Montant'),
                  _buildTableHeaderCell('Statut'),
                ],
              ),
              pw.TableRow(
                children: [
                  _buildTableCell('À venir'),
                  _buildTableCell('-'),
                  _buildTableCell('-'),
                  _buildTableCell('-'),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    await _saveAndSharePdf(pdf, 'rapport_paiements_$_selectedYear');
  }

  Future<void> _genererRapportImpayes() async {
    final dettesImpayees = _dettes
        .where((d) =>
    d.statut == DetteStatut.impayee ||
        d.statut == DetteStatut.partielle)
        .toList();

    final totalImpayes = dettesImpayees.fold<double>(
        0, (sum, d) => sum + d.montantRestant);

    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              'Rapport des impayés - $_selectedYear',
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Total des impayés: ${totalImpayes.toStringAsFixed(2)} DT',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.red),
          ),
          pw.SizedBox(height: 20),
          pw.Table(
            border: pw.TableBorder.all(),
            children: [
              pw.TableRow(
                children: [
                  _buildTableHeaderCell('Période'),
                  _buildTableHeaderCell('Appartement'),
                  _buildTableHeaderCell('Montant dû'),
                  _buildTableHeaderCell('Payé'),
                  _buildTableHeaderCell('Reste'),
                ],
              ),
              for (var dette in dettesImpayees.take(50))
                pw.TableRow(
                  children: [
                    _buildTableCell('${_getMonthName(dette.mois)} ${dette.annee}'),
                    _buildTableCell(_getAppartementLabel(dette.appartementId)),
                    _buildTableCell('${dette.montantOriginal.toStringAsFixed(2)} DT'),
                    _buildTableCell('${dette.montantPaye.toStringAsFixed(2)} DT'),
                    _buildTableCell('${dette.montantRestant.toStringAsFixed(2)} DT',
                        style: pw.TextStyle(color: PdfColors.red)),
                  ],
                ),
            ],
          ),
        ],
      ),
    );

    await _saveAndSharePdf(pdf, 'rapport_impayes_$_selectedYear');
  }

  Future<void> _genererRapportRecouvrement() async {
    final dettesAnnee = _dettes.where((d) => d.annee == _selectedYear).toList();
    final totalDu =
    dettesAnnee.fold<double>(0, (sum, d) => sum + d.montantOriginal);
    final totalPaye =
    dettesAnnee.fold<double>(0, (sum, d) => sum + d.montantPaye);
    final tauxRecouvrement = totalDu > 0 ? (totalPaye / totalDu) * 100 : 0;

    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              'Taux de recouvrement - $_selectedYear',
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 30),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _buildStatsCard('Total dû', '${totalDu.toStringAsFixed(2)} DT',
                  PdfColors.black),
              _buildStatsCard('Total payé', '${totalPaye.toStringAsFixed(2)} DT',
                  PdfColors.green),
              _buildStatsCard('Taux de recouvrement',
                  '${tauxRecouvrement.toStringAsFixed(1)}%', PdfColors.blue),
            ],
          ),
        ],
      ),
    );

    await _saveAndSharePdf(pdf, 'rapport_recouvrement_$_selectedYear');
  }

  Future<void> _genererRapportCharges() async {
    final chargesActives =
    _charges.where((c) => c.statut == ChargeStatus.active).toList();
    final totalMensuel =
    chargesActives.fold<double>(0, (sum, c) => sum + c.montant);
    final totalAnnuel = totalMensuel * 12;

    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              'Rapport des charges - $_selectedYear',
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _buildStatsCard('Total mensuel',
                  '${totalMensuel.toStringAsFixed(2)} DT', PdfColors.black),
              _buildStatsCard('Total annuel',
                  '${totalAnnuel.toStringAsFixed(2)} DT', PdfColors.green),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Table(
            border: pw.TableBorder.all(),
            children: [
              pw.TableRow(
                children: [
                  _buildTableHeaderCell('Libellé'),
                  _buildTableHeaderCell('Type'),
                  _buildTableHeaderCell('Montant'),
                  _buildTableHeaderCell('Fréquence'),
                ],
              ),
              for (var charge in chargesActives)
                pw.TableRow(
                  children: [
                    _buildTableCell(charge.libelle),
                    _buildTableCell(charge.typeLabel),
                    _buildTableCell('${charge.montant.toStringAsFixed(2)} DT'),
                    _buildTableCell(charge.frequence),
                  ],
                ),
            ],
          ),
        ],
      ),
    );

    await _saveAndSharePdf(pdf, 'rapport_charges_$_selectedYear');
  }

  Future<void> _genererRapportUtilisateurs() async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              'Annuaire des utilisateurs',
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Text('Total: ${_users.length} utilisateurs',
              style: pw.TextStyle(fontSize: 14)),
          pw.SizedBox(height: 20),
          pw.Table(
            border: pw.TableBorder.all(),
            children: [
              pw.TableRow(
                children: [
                  _buildTableHeaderCell('Nom'),
                  _buildTableHeaderCell('Email'),
                  _buildTableHeaderCell('Rôle'),
                  _buildTableHeaderCell('Résidence'),
                ],
              ),
              for (var user in _users)
                pw.TableRow(
                  children: [
                    _buildTableCell(user.fullName ?? user.email.split('@').first),
                    _buildTableCell(user.email),
                    _buildTableCell(user.selectedRole),
                    _buildTableCell(user.residence.isEmpty ? '-' : user.residence),
                  ],
                ),
            ],
          ),
        ],
      ),
    );

    await _saveAndSharePdf(pdf, 'annuaire_utilisateurs');
  }

  Future<void> _genererRapportAppartements() async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              'Inventaire des appartements',
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Text('Total: ${_appartements.length} appartements',
              style: pw.TextStyle(fontSize: 14)),
          pw.SizedBox(height: 20),
          pw.Table(
            border: pw.TableBorder.all(),
            children: [
              pw.TableRow(
                children: [
                  _buildTableHeaderCell('Numéro'),
                  _buildTableHeaderCell('Étage'),
                  _buildTableHeaderCell('Surface'),
                  _buildTableHeaderCell('Statut'),
                ],
              ),
              for (var apt in _appartements.take(50))
                pw.TableRow(
                  children: [
                    _buildTableCell(apt['numero']?.toString() ?? 'N/A'),
                    _buildTableCell(apt['etage']?.toString() ?? '-'),
                    _buildTableCell(apt['surface']?.toString() ?? '-'),
                    _buildTableCell(apt['statut']?.toString() ?? '-'),
                  ],
                ),
            ],
          ),
        ],
      ),
    );

    await _saveAndSharePdf(pdf, 'inventaire_appartements');
  }

  Future<void> _genererRapportBilanMensuel() async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              'Bilan mensuel - $_selectedYear',
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Text('Rapport à implémenter avec les données réelles',
              style: pw.TextStyle(fontSize: 14)),
        ],
      ),
    );

    await _saveAndSharePdf(pdf, 'bilan_mensuel_$_selectedYear');
  }

  Future<void> _genererRapportTopRetardataires() async {
    // Grouper les dettes par copropriétaire
    final Map<String, double> impayesParUser = {};
    for (var dette in _dettes.where((d) => d.statut != DetteStatut.payee)) {
      impayesParUser[dette.coproprietaireId] =
          (impayesParUser[dette.coproprietaireId] ?? 0) + dette.montantRestant;
    }

    // Trier et prendre le top 10
    final topRetardataires = impayesParUser.entries
        .map((e) => {
      'userId': e.key,
      'montant': e.value,
      'user': _users.firstWhere(
            (u) => u.uid == e.key,
        orElse: () => UserModel(
          uid: e.key,
          email: 'Inconnu',
          roles: [],
          selectedRole: '',
          residence: '',
        ),
      ),
    })
        .where((e) => (e['montant'] as double? ?? 0) > 0)
        .toList()
      ..sort(
              (a, b) => (b['montant'] as double).compareTo(a['montant'] as double));

    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              'Top 10 des retardataires',
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Table(
            border: pw.TableBorder.all(),
            children: [
              pw.TableRow(
                children: [
                  _buildTableHeaderCell('Rang'),
                  _buildTableHeaderCell('Copropriétaire'),
                  _buildTableHeaderCell('Email'),
                  _buildTableHeaderCell('Montant impayé'),
                ],
              ),
              for (var i = 0; i < topRetardataires.take(10).length; i++)
                pw.TableRow(
                  children: [
                    _buildTableCell('${i + 1}'),
                    _buildTableCell(
                        (topRetardataires[i]['user'] as UserModel).fullName ??
                            'Inconnu'),
                    _buildTableCell(
                        (topRetardataires[i]['user'] as UserModel).email),
                    _buildTableCell(
                        '${(topRetardataires[i]['montant'] as double).toStringAsFixed(2)} DT',
                        style: pw.TextStyle(color: PdfColors.red)),
                  ],
                ),
            ],
          ),
        ],
      ),
    );

    await _saveAndSharePdf(pdf, 'top_retardataires');
  }

  pw.Widget _buildTableHeaderCell(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(text, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
    );
  }

  pw.Widget _buildTableCell(String text, {pw.TextStyle? style}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(text, style: style),
    );
  }

  pw.Widget _buildStatsCard(String title, String value, PdfColor color) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(title, style: pw.TextStyle(fontSize: 14)),
        pw.Text(value,
            style: pw.TextStyle(
                fontSize: 20, fontWeight: pw.FontWeight.bold, color: color)),
      ],
    );
  }

  String _getMonthName(int month) {
    const months = [
      'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
      'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
    ];
    return months[month - 1];
  }

  String _getAppartementLabel(String id) {
    final apt = _appartements.firstWhere(
          (a) => a['id'] == id,
      orElse: () => {},
    );
    return apt['numero']?.toString() ?? id.substring(0, 6);
  }

  Future<void> _saveAndSharePdf(pw.Document pdf, String filename) async {
    final bytes = await pdf.save();

    if (kIsWeb) {
      await Share.shareXFiles(
        [
          XFile.fromData(
            bytes,
            name: '$filename.pdf',
            mimeType: 'application/pdf',
          ),
        ],
        text: 'Rapport généré par SyndiPRO',
      );
      return;
    }

    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/$filename.pdf');
    await file.writeAsBytes(bytes);

    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'Rapport généré par SyndiPRO',
    );
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _getMonthLabel(int month) {
    final match = _months.firstWhere((m) => m['value'] == month);
    return match['label'] as String;
  }

  String _getPeriodLabel() {
    if (_selectedMonth != null) {
      return '${_getMonthLabel(_selectedMonth!)} $_selectedYear';
    }
    return 'Année $_selectedYear';
  }

  String _getDataSummaryForRapport(RapportType type) {
    switch (type) {
      case RapportType.paiements:
      case RapportType.impayes:
      case RapportType.recouvrement:
      case RapportType.topRetardataires:
        return '${_dettes.length} dettes chargées';
      case RapportType.charges:
        return '${_charges.length} charges chargées';
      case RapportType.utilisateurs:
        return '${_users.length} utilisateurs chargés';
      case RapportType.appartements:
        return '${_appartements.length} appartements chargés';
      case RapportType.bilanMensuel:
        return 'Données mensuelles';
    }
  }

  void _showRapportDetailsDialog(RapportInfo rapport) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        titlePadding: EdgeInsets.zero,
        contentPadding: EdgeInsets.zero,
        content: Container(
          width: MediaQuery.of(context).size.width * 0.9,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primaryDark, AppColors.primaryLight],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          rapport.icon,
                          style: const TextStyle(fontSize: 22),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        rapport.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildRapportDetailRow(
                        Icons.category_outlined,
                        'Type',
                        rapport.title,
                      ),
                      const SizedBox(height: 10),
                      _buildRapportDetailRow(
                        Icons.calendar_month,
                        'Période',
                        _getPeriodLabel(),
                      ),
                      const SizedBox(height: 10),
                      _buildRapportDetailRow(
                        Icons.storage_outlined,
                        'Données',
                        _getDataSummaryForRapport(rapport.type),
                      ),
                      const SizedBox(height: 10),
                      _buildRapportDetailRow(
                        Icons.info_outline,
                        'Description',
                        rapport.description,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _genererRapport();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryDark,
            ),
            icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
            label: const Text(
              'Générer',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRapportDetailRow(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.primaryDark),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const LoadingScreen(message: 'Chargement des données...');
    }

    if (_hasError) {
      return ErrorScreen(
        message: 'Erreur de chargement',
        onRetry: _loadData,
      );
    }

    final selectedRapport =
    _rapports.firstWhere((r) => r.type == _selectedType);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: AppDrawer(
        userName: '',
        userEmail: '',
        userRole: '',
        onLogout: () {
          Navigator.pushReplacementNamed(context, '/login');
        },
        adminMode: true,
      ),
      appBar: CustomAppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        title: 'Rapports',
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Sélection du type de rapport
            const Text(
              'Type de rapport',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.3,
              ),
              itemCount: _rapports.length,
              itemBuilder: (context, index) {
                final rapport = _rapports[index];
                final isSelected = rapport.type == _selectedType;
                return GestureDetector(
                  onTap: () => setState(() => _selectedType = rapport.type),
                  onLongPress: () => _showRapportDetailsDialog(rapport),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? rapport.color.withOpacity(0.1)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color:
                        isSelected ? rapport.color : Colors.grey.shade200,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(rapport.icon,
                            style: const TextStyle(fontSize: 32)),
                        const SizedBox(height: 8),
                        Text(
                          rapport.title,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isSelected
                                ? rapport.color
                                : Colors.grey.shade700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

            const SizedBox(height: 24),

            // Période
            const Text(
              'Période',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: _selectedYear,
                        isExpanded: true,
                        items: _years.map<DropdownMenuItem<int>>((year) {
                          return DropdownMenuItem<int>(
                            value: year,
                            child: Text(year.toString()),
                          );
                        }).toList(),
                        onChanged: (year) {
                          if (year != null) {
                            setState(() => _selectedYear = year);
                          }
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int?>(
                        value: _selectedMonth,
                        isExpanded: true,
                        hint: const Text('Année complète'),
                        items: _months.map<DropdownMenuItem<int?>>((month) {
                          return DropdownMenuItem<int?>(
                            value: month['value'] as int?,
                            child: Text(month['label'] as String),
                          );
                        }).toList(),
                        onChanged: (month) {
                          setState(() => _selectedMonth = month);
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Description
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: selectedRapport.color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(selectedRapport.icon,
                          style: const TextStyle(fontSize: 24)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          selectedRapport.description,
                          style: TextStyle(
                            fontSize: 13,
                            color: selectedRapport.color,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          _showRapportDetailsDialog(selectedRapport),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: selectedRapport.color),
                        foregroundColor: selectedRapport.color,
                      ),
                      icon: const Icon(Icons.visibility_outlined, size: 18),
                      label: const Text('Voir détails'),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Bouton générer
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _isGenerating ? null : _genererRapport,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isGenerating
                    ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
                    : const Text(
                  'Générer le rapport',
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}