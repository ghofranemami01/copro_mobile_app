import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter/services.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/permissions/role_permissions.dart' hide AppColors;
import '../../../core/services/auth_service.dart';
import '../../../data/repositories/firestore_service.dart';
import '../../../shared/widgets/custom_app_bar.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../appartements/pages/appartements_page.dart';
import '../../batiments/pages/batiments_page.dart';
import '../../paiements/pages/paiements_page.dart';
import '../../parkings/pages/parkings_page.dart';
import '../../residences/pages/residences_page.dart';
import '../../settings/pages/settings_page.dart';
import '../../utilisateurs/pages/utilisateurs_page.dart';

class AdminHomePage extends StatefulWidget {
  const AdminHomePage({super.key});

  @override
  State<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends State<AdminHomePage> with SingleTickerProviderStateMixin {
  final _authService = AuthService();
  final _firestoreService = FirestoreService();
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  // Contrôle de l'état du widget
  bool _isMounted = false;

  // User info
  String _userName = 'Administrateur';
  String _userEmail = '';
  String _userRole = 'Administrateur';
  String? _userPhotoUrl;
  int _selectedIndex = 0;
  bool _isLoading = true;

  // Dashboard statistics
  int _usersCount = 0;
  int _residencesCount = 0;
  int _batimentsCount = 0;
  int _appartementsCount = 0;
  int _parkingsCount = 0;
  int _pendingPayments = 0;
  int _worksInProgress = 0;

  // Financial statistics
  double _totalPaid = 0.0;
  double _totalDue = 0.0;
  double _totalAdvance = 0.0;
  double _totalRestant = 0.0;
  double _recoveryRate = 0.0;
  int _latePaymentsCount = 0;

  // Données pour les graphiques
  List<double> _monthlyPayments = List.filled(12, 0.0);
  List<double> _monthlyDue = List.filled(12, 0.0);
  double _monthlyEvolution = 0.0;
  double _yearlyGrowth = 0.0;
  int _selectedChartIndex = 0;

  // Données pour les top contributeurs
  List<Map<String, dynamic>> _topContributors = [];

  int _unreadNotifications = 0;

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ScrollController _scrollController = ScrollController();
  bool _isScrolled = false;

  final List<String> _pageTitles = const [
    'Tableau de bord', 'Utilisateurs', 'Résidences', 'Bâtiments',
    'Appartements', 'Parkings', 'Paiements', 'Travaux', 'Documents', 'Paramètres', 'Notifications',
  ];

  static const _primaryGradient = LinearGradient(
    colors: [Color(0xFF0D1B3E), Color(0xFF1A2C5E)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  @override
  void initState() {
    super.initState();
    _isMounted = true;

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    );
    _animationController.forward();

    _setupRealtimeStreams();
    _initializeData();
    _setupScrollListener();
  }

  void _setupRealtimeStreams() {
    FirebaseFirestore.instance.collection('paiements').snapshots().listen((_) {
      if (_isMounted && !_isLoading) _refreshFinancialData();
    });
    FirebaseFirestore.instance.collection('dettes').snapshots().listen((_) {
      if (_isMounted && !_isLoading) _refreshFinancialData();
    });
  }

  Future<void> _refreshFinancialData() async {
    if (!_isMounted) return;

    await Future.wait([
      _loadFinancialStats(),
      _loadMonthlyDataFIFO(),
      _loadTopContributors(),
    ]);

    if (_isMounted) {
      setState(() {});
    }
  }

  void _setupScrollListener() {
    _scrollController.addListener(() {
      if (!_isMounted) return;
      if (_scrollController.offset > 10 && !_isScrolled) {
        setState(() => _isScrolled = true);
      } else if (_scrollController.offset <= 10 && _isScrolled) {
        setState(() => _isScrolled = false);
      }
    });
  }

  @override
  void dispose() {
    _isMounted = false;
    _animationController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initializeData() async {
    await _loadData();
  }

  Future<void> _loadData() async {
    if (!_isMounted) return;

    final user = _authService.currentUser;
    if (user != null) await _loadUserData(user);
    try {
      await Future.wait([
        _loadUsersCount(),
        _loadResidencesCount(),
        _loadBatimentsCount(),
        _loadAppartementsCount(),
        _loadParkingsCount(),
        _loadFinancialStats(),
        _loadWorksStats(),
        _loadMonthlyDataFIFO(),
        _loadTopContributors(),
      ]);

      if (_isMounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint('Erreur de chargement: $e');
      if (_isMounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadUserData(firebase_auth.User user) async {
    if (!_isMounted) return;

    final userModel = await _firestoreService.getUser(user.uid);
    if (userModel != null && _isMounted) {
      setState(() {
        _userName = userModel.fullName ?? 'Administrateur';
        _userEmail = user.email!;
        _userRole = userModel.selectedRole;
        _userPhotoUrl = userModel.photoUrl;
      });
    }
    try {
      if (_isMounted) {
        _unreadNotifications = await _firestoreService.getUnreadNotificationsCount(user.uid);
      }
    } catch (e) {}
  }

  Future<void> _loadUsersCount() async {
    if (!_isMounted) return;
    try {
      final users = await _firestoreService.getAllUsers();
      if (_isMounted) setState(() => _usersCount = users.length);
    } catch (e) {}
  }

  Future<void> _loadResidencesCount() async {
    if (!_isMounted) return;
    try {
      final snapshot = await FirebaseFirestore.instance.collection('residences').get();
      if (_isMounted) setState(() => _residencesCount = snapshot.docs.length);
    } catch (e) {}
  }

  Future<void> _loadBatimentsCount() async {
    if (!_isMounted) return;
    try {
      final snapshot = await FirebaseFirestore.instance.collection('batiments').get();
      if (_isMounted) setState(() => _batimentsCount = snapshot.docs.length);
    } catch (e) {}
  }

  Future<void> _loadAppartementsCount() async {
    if (!_isMounted) return;
    try {
      final snapshot = await FirebaseFirestore.instance.collection('appartements').get();
      if (_isMounted) setState(() => _appartementsCount = snapshot.docs.length);
    } catch (e) {}
  }

  Future<void> _loadParkingsCount() async {
    if (!_isMounted) return;
    try {
      final snapshot = await FirebaseFirestore.instance.collection('parkings').get();
      if (_isMounted) setState(() => _parkingsCount = snapshot.docs.length);
    } catch (e) {}
  }

  Future<void> _loadFinancialStats() async {
    if (!_isMounted) return;

    try {
      final now = DateTime.now();
      final currentMonth = now.month;
      final currentYear = now.year;

      final dettesSnapshot = await FirebaseFirestore.instance.collection('dettes').get();
      final paymentsSnapshot = await FirebaseFirestore.instance.collection('paiements').get();

      double totalDue = 0.0;
      double totalPaid = 0.0;
      double totalRestant = 0.0;
      int pendingCount = 0;
      int lateCount = 0;

      debugPrint('📊 === CHARGEMENT STATS FINANCIÈRES ===');

      for (final doc in dettesSnapshot.docs) {
        final data = doc.data();
        final annee = _parseInt(data['annee']);
        final mois = _parseInt(data['mois']);
        if (annee == 0 || mois == 0) continue;

        final isDue = annee < currentYear || (annee == currentYear && mois <= currentMonth);
        if (isDue) {
          final montantRestant = _parseDouble(data['montant_restant']) ?? 0.0;
          if (montantRestant > 0) {
            totalRestant += montantRestant;
          }

          final montantOriginal = _parseDouble(data['montant_original']) ??
              _parseDouble(data['montantOriginal']) ??
              _parseDouble(data['montant']) ?? 0.0;
          if (montantOriginal > 0) {
            totalDue += montantOriginal;
          }
        }
      }

      for (final doc in paymentsSnapshot.docs) {
        final data = doc.data();
        final status = data['status']?.toString().toLowerCase() ?? 'pending';
        final montant = _parseDouble(data['montant']) ?? 0.0;
        final datePaiement = data['datePaiement'] as Timestamp?;

        if (status == 'pending') {
          pendingCount++;
          if (datePaiement != null && datePaiement.toDate().isBefore(now)) {
            lateCount++;
          }
        }
        if (status == 'paid' || status == 'partial') {
          totalPaid += montant;
        }
      }

      final totalAdvance = totalPaid > totalDue ? totalPaid - totalDue : 0.0;
      final recoveryRate = totalDue > 0 ? (totalPaid / totalDue) * 100 : 100.0;

      debugPrint('   Total dû (original): ${totalDue.toStringAsFixed(2)} DT');
      debugPrint('   Total payé: ${totalPaid.toStringAsFixed(2)} DT');
      debugPrint('   Total restant (impayé): ${totalRestant.toStringAsFixed(2)} DT');
      debugPrint('   Avance: ${totalAdvance.toStringAsFixed(2)} DT');
      debugPrint('   Taux recouvrement: ${recoveryRate.toStringAsFixed(1)}%');

      if (_isMounted) {
        setState(() {
          _totalPaid = totalPaid;
          _totalDue = totalDue;
          _totalAdvance = totalAdvance;
          _totalRestant = totalRestant;
          _recoveryRate = recoveryRate;
          _pendingPayments = pendingCount;
          _latePaymentsCount = lateCount;
        });
      }
    } catch (e) {
      debugPrint('Erreur _loadFinancialStats: $e');
    }
  }

  String _getMonthName(int month) {
    const months = [
      'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
      'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
    ];
    return months[month - 1];
  }

  Future<void> _loadMonthlyDataFIFO() async {
    if (!_isMounted) return;

    try {
      final now = DateTime.now();
      final currentYear = now.year;

      final paymentsSnapshot = await FirebaseFirestore.instance.collection('paiements').get();
      final dettesSnapshot = await FirebaseFirestore.instance.collection('dettes').get();

      Map<String, double> monthlyDue = {};
      for (int i = 1; i <= 12; i++) monthlyDue['${currentYear}_$i'] = 0.0;

      for (var doc in dettesSnapshot.docs) {
        final data = doc.data();
        final annee = _parseInt(data['annee']);
        final mois = _parseInt(data['mois']);
        final montantRestant = _parseDouble(data['montant_restant']) ?? 0.0;
        if (annee == currentYear && mois >= 1 && mois <= 12 && montantRestant > 0) {
          monthlyDue['${currentYear}_$mois'] = (monthlyDue['${currentYear}_$mois'] ?? 0) + montantRestant;
        }
      }

      Map<String, double> paidByMonth = {};
      for (int i = 1; i <= 12; i++) paidByMonth['${currentYear}_$i'] = 0.0;

      for (var doc in paymentsSnapshot.docs) {
        final data = doc.data();
        final status = data['status']?.toString().toLowerCase() ?? 'pending';
        if (status != 'paid' && status != 'partial') continue;

        final allocationDetails = data['allocationDetails'];
        if (allocationDetails is List && allocationDetails.isNotEmpty) {
          for (var alloc in allocationDetails) {
            if (alloc is Map<String, dynamic>) {
              final annee = alloc['annee'] as int?;
              final mois = alloc['mois'] as int?;
              final montantAlloue = _parseDouble(alloc['montant']) ?? 0.0;
              if (annee == currentYear && mois != null && mois >= 1 && mois <= 12 && montantAlloue > 0) {
                paidByMonth['${currentYear}_$mois'] = (paidByMonth['${currentYear}_$mois'] ?? 0) + montantAlloue;
              }
            }
          }
        }
      }

      List<double> monthlyPayments = List.filled(12, 0.0);
      List<double> monthlyDueList = List.filled(12, 0.0);
      for (int i = 1; i <= 12; i++) {
        monthlyPayments[i - 1] = paidByMonth['${currentYear}_$i'] ?? 0.0;
        monthlyDueList[i - 1] = monthlyDue['${currentYear}_$i'] ?? 0.0;
      }

      double totalLast6Months = 0, totalPrevious6Months = 0;
      for (int i = 0; i < 6 && i < monthlyPayments.length; i++) {
        totalPrevious6Months += monthlyPayments[i];
      }
      for (int i = 6; i < 12 && i < monthlyPayments.length; i++) {
        totalLast6Months += monthlyPayments[i];
      }
      double monthlyEvolution = totalPrevious6Months > 0
          ? ((totalLast6Months - totalPrevious6Months) / totalPrevious6Months) * 100
          : (totalLast6Months > 0 ? 100 : 0);

      double currentYearTotal = 0;
      for (int i = 0; i < now.month && i < monthlyPayments.length; i++) {
        currentYearTotal += monthlyPayments[i];
      }

      double lastYearTotal = 0;
      for (var doc in paymentsSnapshot.docs) {
        final data = doc.data();
        final datePaiement = data['datePaiement'] as Timestamp?;
        if (datePaiement != null) {
          final date = datePaiement.toDate();
          if (date.year == currentYear - 1) {
            final status = data['status']?.toString().toLowerCase() ?? '';
            if (status == 'paid' || status == 'partial') {
              lastYearTotal += _parseDouble(data['montant']) ?? 0.0;
            }
          }
        }
      }

      double yearlyGrowth = 0;
      if (lastYearTotal > 0) {
        yearlyGrowth = ((currentYearTotal - lastYearTotal) / lastYearTotal) * 100;
      } else if (currentYearTotal > 0) {
        yearlyGrowth = 100;
      }

      if (_isMounted) {
        setState(() {
          _monthlyPayments = monthlyPayments;
          _monthlyDue = monthlyDueList;
          _monthlyEvolution = monthlyEvolution;
          _yearlyGrowth = yearlyGrowth;
        });
      }
    } catch (e) {
      debugPrint('Erreur chargement données mensuelles: $e');
    }
  }

  Future<void> _loadTopContributors() async {
    if (!_isMounted) return;

    try {
      final paymentsSnapshot = await FirebaseFirestore.instance.collection('paiements').get();
      final appartementsSnapshot = await FirebaseFirestore.instance.collection('appartements').get();

      Map<String, String> appartementNumbers = {};
      for (var doc in appartementsSnapshot.docs) {
        appartementNumbers[doc.id] = doc.data()['numero']?.toString() ?? 'N/A';
      }

      Map<String, double> contributions = {};
      for (var doc in paymentsSnapshot.docs) {
        final data = doc.data();
        final status = data['status']?.toString().toLowerCase() ?? '';
        final montant = _parseDouble(data['montant']) ?? 0.0;
        final appartementId = data['appartementId']?.toString();
        if ((status == 'paid' || status == 'partial') && montant > 0 && appartementId != null) {
          contributions[appartementId] = (contributions[appartementId] ?? 0) + montant;
        }
      }

      List<Map<String, dynamic>> contributors = [];
      contributions.forEach((appartementId, total) {
        contributors.add({
          'appartementId': appartementId,
          'numero': appartementNumbers[appartementId] ?? 'N/A',
          'total': total,
        });
      });
      contributors.sort((a, b) => b['total'].compareTo(a['total']));

      if (_isMounted) {
        setState(() {
          _topContributors = contributors.take(3).toList();
        });
      }
    } catch (e) {
      if (_isMounted) {
        setState(() => _topContributors = []);
      }
    }
  }

  Future<void> _loadWorksStats() async {
    if (!_isMounted) return;
    try {
      final worksSnapshot = await FirebaseFirestore.instance.collection('travaux').get();
      final inProgress = worksSnapshot.docs.where((doc) {
        final status = doc.data()['statut']?.toString().toLowerCase();
        return status == 'en_cours' || status == 'enCours' || status == 'in_progress';
      }).length;
      if (_isMounted) setState(() => _worksInProgress = inProgress);
    } catch (e) {}
  }

  double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  int _parseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  String _safeFormat(double? value, {int decimals = 2}) {
    if (value == null || value.isNaN || value.isInfinite) return '0.${'0' * decimals}';
    return value.toStringAsFixed(decimals);
  }

  void _showError(String message) {
    if (!_isMounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red[400]),
    );
  }

  void _showSuccess(String message) {
    if (!_isMounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.green[400]),
    );
  }

  void _showLogoutDialog() {
    if (!_isMounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Déconnexion', style: TextStyle(fontSize: 16)),
        content: const Text('Voulez-vous vous déconnecter ?', style: TextStyle(fontSize: 13)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler', style: TextStyle(fontSize: 13))),
          ElevatedButton(
            onPressed: () async {
              await _authService.signOut();
              if (_isMounted) Navigator.pushReplacementNamed(context, '/login');
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            child: const Text('Déconnexion', style: TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }

  // ==================== GÉNÉRATION DE RAPPORT DYNAMIQUE ====================

  Future<void> _generateDynamicReport() async {
    if (!_isMounted) return;

    // Sélection du type de rapport
    final reportType = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Type de rapport', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.attach_money, color: Colors.green),
              title: const Text('Rapport financier'),
              subtitle: const Text('Synthèse des paiements et dettes'),
              onTap: () => Navigator.pop(context, 'financial'),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.trending_up, color: Colors.blue),
              title: const Text('Rapport mensuel'),
              subtitle: const Text('Évolution des paiements par mois'),
              onTap: () => Navigator.pop(context, 'monthly'),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.people, color: Colors.orange),
              title: const Text('Top contributeurs'),
              subtitle: const Text('Classement des meilleurs payeurs'),
              onTap: () => Navigator.pop(context, 'top'),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.warning, color: Colors.red),
              title: const Text('Dettes impayées'),
              subtitle: const Text('Liste des dettes en souffrance'),
              onTap: () => Navigator.pop(context, 'debts'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
        ],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );

    if (reportType == null) return;

    // Afficher le dialogue de chargement
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Génération du rapport...'),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      String reportContent;
      String reportTitle;

      switch (reportType) {
        case 'financial':
          reportContent = await _buildFinancialReport();
          reportTitle = 'Rapport Financier';
          break;
        case 'monthly':
          reportContent = await _buildMonthlyReport();
          reportTitle = 'Rapport Mensuel';
          break;
        case 'top':
          reportContent = await _buildTopContributorsReport();
          reportTitle = 'Top Contributeurs';
          break;
        case 'debts':
          reportContent = await _buildDebtsReport();
          reportTitle = 'Dettes Impayées';
          break;
        default:
          reportContent = await _buildFinancialReport();
          reportTitle = 'Rapport Financier';
      }

      if (_isMounted) {
        Navigator.pop(context); // Fermer le dialogue de chargement
        _showReportDialog(reportTitle, reportContent);
      }
    } catch (e) {
      if (_isMounted) {
        Navigator.pop(context);
        _showError('Erreur lors de la génération du rapport: $e');
      }
    }
  }

  Future<String> _buildFinancialReport() async {
    final now = DateTime.now();
    final buffer = StringBuffer();

    buffer.writeln('╔══════════════════════════════════════════════════════════════════════════════╗');
    buffer.writeln('║                         RAPPORT FINANCIER                                     ║');
    buffer.writeln('╠══════════════════════════════════════════════════════════════════════════════╣');
    buffer.writeln('║  Date: ${now.day}/${now.month}/${now.year} à ${now.hour}:${now.minute.toString().padLeft(2, '0')}');
    buffer.writeln('║  Généré par: $_userName ($_userRole)');
    buffer.writeln('╚══════════════════════════════════════════════════════════════════════════════╝');
    buffer.writeln('');
    buffer.writeln('┌─────────────────────────────────────────────────────────────────────────────┐');
    buffer.writeln('│                          SYNTHÈSE GÉNÉRALE                                   │');
    buffer.writeln('├─────────────────────────────────────────────────────────────────────────────┤');
    buffer.writeln('│  Total des charges dues : ${_safeFormat(_totalDue).padLeft(15)} DT');
    buffer.writeln('│  Total payé              : ${_safeFormat(_totalPaid).padLeft(15)} DT');
    buffer.writeln('│  Reste à payer           : ${_safeFormat(_totalRestant).padLeft(15)} DT');
    if (_totalAdvance > 0) {
      buffer.writeln('│  Crédit/Avance           : ${_safeFormat(_totalAdvance).padLeft(15)} DT');
    }
    buffer.writeln('│  Taux de recouvrement    : ${_safeFormat(_recoveryRate, decimals: 1).padLeft(15)}%');
    buffer.writeln('└─────────────────────────────────────────────────────────────────────────────┘');
    buffer.writeln('');
    buffer.writeln('┌─────────────────────────────────────────────────────────────────────────────┐');
    buffer.writeln('│                           STATISTIQUES                                      │');
    buffer.writeln('├─────────────────────────────────────────────────────────────────────────────┤');
    buffer.writeln('│  Paiements en attente    : ${_pendingPayments.toString().padLeft(15)}');
    buffer.writeln('│  Paiements en retard     : ${_latePaymentsCount.toString().padLeft(15)}');
    buffer.writeln('│  Travaux en cours        : ${_worksInProgress.toString().padLeft(15)}');
    buffer.writeln('│  Utilisateurs            : ${_usersCount.toString().padLeft(15)}');
    buffer.writeln('│  Résidences              : ${_residencesCount.toString().padLeft(15)}');
    buffer.writeln('│  Bâtiments               : ${_batimentsCount.toString().padLeft(15)}');
    buffer.writeln('│  Appartements            : ${_appartementsCount.toString().padLeft(15)}');
    buffer.writeln('│  Parkings                : ${_parkingsCount.toString().padLeft(15)}');
    buffer.writeln('└─────────────────────────────────────────────────────────────────────────────┘');
    buffer.writeln('');
    buffer.writeln('┌─────────────────────────────────────────────────────────────────────────────┐');
    buffer.writeln('│                         PAIEMENTS MENSUELS                                  │');
    buffer.writeln('├─────────────────────────────────────────────────────────────────────────────┤');

    const months = ['Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'];
    for (int i = 0; i < _monthlyPayments.length; i++) {
      if (_monthlyPayments[i] > 0 || _monthlyDue[i] > 0) {
        final monthName = months[i].padRight(12);
        final paid = _safeFormat(_monthlyPayments[i]).padLeft(12);
        final due = _safeFormat(_monthlyDue[i]).padLeft(12);
        buffer.writeln('│  $monthName : $paid DT payé / $due DT dû');
      }
    }
    buffer.writeln('└─────────────────────────────────────────────────────────────────────────────┘');
    buffer.writeln('');
    buffer.writeln('┌─────────────────────────────────────────────────────────────────────────────┐');
    buffer.writeln('│                            ÉVOLUTION                                        │');
    buffer.writeln('├─────────────────────────────────────────────────────────────────────────────┤');
    buffer.writeln('│  Évolution des 6 derniers mois : ${_monthlyEvolution >= 0 ? "+" : ""}${_safeFormat(_monthlyEvolution, decimals: 1).padLeft(10)}%');
    buffer.writeln('│  Croissance annuelle           : ${_yearlyGrowth >= 0 ? "+" : ""}${_safeFormat(_yearlyGrowth, decimals: 1).padLeft(10)}%');
    buffer.writeln('└─────────────────────────────────────────────────────────────────────────────┘');
    buffer.writeln('');
    buffer.writeln('╔══════════════════════════════════════════════════════════════════════════════╗');
    buffer.writeln('║  SyndiPRO - Application de gestion de copropriété                            ║');
    buffer.writeln('║  Rapport généré automatiquement le ${now.day}/${now.month}/${now.year}');
    buffer.writeln('╚══════════════════════════════════════════════════════════════════════════════╝');

    return buffer.toString();
  }

  Future<String> _buildMonthlyReport() async {
    final now = DateTime.now();
    final buffer = StringBuffer();
    const months = ['Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'];

    buffer.writeln('╔══════════════════════════════════════════════════════════════════════════════╗');
    buffer.writeln('║                           RAPPORT MENSUEL                                      ║');
    buffer.writeln('╠══════════════════════════════════════════════════════════════════════════════╣');
    buffer.writeln('║  Année: ${now.year}');
    buffer.writeln('║  Date: ${now.day}/${now.month}/${now.year}');
    buffer.writeln('╚══════════════════════════════════════════════════════════════════════════════╝');
    buffer.writeln('');
    buffer.writeln('┌─────────────────────────────────────────────────────────────────────────────┐');
    buffer.writeln('│                     ÉVOLUTION MENSUELLE DES PAIEMENTS                        │');
    buffer.writeln('├─────────────────────────────────────────────────────────────────────────────┤');
    buffer.writeln('│  Mois          │  Payé (DT)    │  Dû (DT)      │  Taux        │  Statut     │');
    buffer.writeln('├─────────────────────────────────────────────────────────────────────────────┤');

    for (int i = 0; i < _monthlyPayments.length; i++) {
      final monthName = months[i].padRight(14);
      final paid = _safeFormat(_monthlyPayments[i]).padLeft(12);
      final due = _safeFormat(_monthlyDue[i]).padLeft(12);
      final taux = _monthlyDue[i] > 0 ? (_monthlyPayments[i] / _monthlyDue[i] * 100) : 100.0;
      final tauxStr = _safeFormat(taux, decimals: 1).padLeft(10);
      final status = taux >= 100 ? '✓ PAYÉ' : (taux > 0 ? '⚠ PARTIEL' : '✗ IMPAYÉ');
      buffer.writeln('│  $monthName │ $paid DT │ $due DT │ ${tauxStr}% │ $status │');
    }
    buffer.writeln('└─────────────────────────────────────────────────────────────────────────────┘');
    buffer.writeln('');
    buffer.writeln('╔══════════════════════════════════════════════════════════════════════════════╗');
    buffer.writeln('║  SyndiPRO - Application de gestion de copropriété                            ║');
    buffer.writeln('╚══════════════════════════════════════════════════════════════════════════════╝');

    return buffer.toString();
  }

  Future<String> _buildTopContributorsReport() async {
    final now = DateTime.now();
    final buffer = StringBuffer();

    buffer.writeln('╔══════════════════════════════════════════════════════════════════════════════╗');
    buffer.writeln('║                         TOP CONTRIBUTEURS                                     ║');
    buffer.writeln('╠══════════════════════════════════════════════════════════════════════════════╣');
    buffer.writeln('║  Date: ${now.day}/${now.month}/${now.year}');
    buffer.writeln('╚══════════════════════════════════════════════════════════════════════════════╝');
    buffer.writeln('');
    buffer.writeln('┌─────────────────────────────────────────────────────────────────────────────┐');
    buffer.writeln('│                         CLASSEMENT DES CONTRIBUTEURS                         │');
    buffer.writeln('├─────────────────────────────────────────────────────────────────────────────┤');

    if (_topContributors.isEmpty) {
      buffer.writeln('│                         Aucune donnée disponible                            │');
    } else {
      buffer.writeln('│  🏆  Rang  │  Appartement  │  Montant total (DT)  │  Contribution         │');
      buffer.writeln('├─────────────────────────────────────────────────────────────────────────────┤');

      double totalGeneral = _topContributors.fold<double>(0, (sum, c) => sum + (c['total'] as double));

      for (int i = 0; i < _topContributors.length; i++) {
        final contributor = _topContributors[i];
        final double total = contributor['total'] as double;
        final double percentage = totalGeneral > 0 ? (total / totalGeneral * 100) : 0.0;
        final medal = i == 0 ? '🥇' : (i == 1 ? '🥈' : '🥉');
        final String rang = (i + 1).toString().padRight(7);
        final String numero = contributor['numero'].toString().padRight(12);
        final String montant = _safeFormat(total).padLeft(18);
        final String pourcent = _safeFormat(percentage, decimals: 1).padLeft(18);
        buffer.writeln('│  $medal $rang │ $numero │ $montant DT │ ${pourcent}% │');
      }
      buffer.writeln('├─────────────────────────────────────────────────────────────────────────────┤');
      buffer.writeln('│  TOTAL GÉNÉRAL : ${_safeFormat(totalGeneral).padLeft(40)} DT');
    }
    buffer.writeln('└─────────────────────────────────────────────────────────────────────────────┘');
    buffer.writeln('');
    buffer.writeln('╔══════════════════════════════════════════════════════════════════════════════╗');
    buffer.writeln('║  SyndiPRO - Application de gestion de copropriété                            ║');
    buffer.writeln('╚══════════════════════════════════════════════════════════════════════════════╝');

    return buffer.toString();
  }

  Future<String> _buildDebtsReport() async {
    final now = DateTime.now();
    final buffer = StringBuffer();

    // Récupérer les dettes impayées
    final dettesSnapshot = await FirebaseFirestore.instance
        .collection('dettes')
        .where('montant_restant', isGreaterThan: 0)
        .get();

    final appartementsSnapshot = await FirebaseFirestore.instance
        .collection('appartements')
        .get();

    final Map<String, String> appartementNumbers = {};
    for (var doc in appartementsSnapshot.docs) {
      appartementNumbers[doc.id] = doc.data()['numero']?.toString() ?? 'N/A';
    }

    buffer.writeln('╔══════════════════════════════════════════════════════════════════════════════╗');
    buffer.writeln('║                           DETTES IMPAYÉES                                      ║');
    buffer.writeln('╠══════════════════════════════════════════════════════════════════════════════╣');
    buffer.writeln('║  Date: ${now.day}/${now.month}/${now.year}');
    buffer.writeln('╚══════════════════════════════════════════════════════════════════════════════╝');
    buffer.writeln('');
    buffer.writeln('┌─────────────────────────────────────────────────────────────────────────────┐');
    buffer.writeln('│                         LISTE DES DETTES EN SOUFFRANCE                       │');
    buffer.writeln('├─────────────────────────────────────────────────────────────────────────────┤');
    buffer.writeln('│  Appartement  │  Période        │  Montant dû (DT)  │  Statut              │');
    buffer.writeln('├─────────────────────────────────────────────────────────────────────────────┤');

    double totalDettes = 0;
    int detteCount = 0;

    for (var doc in dettesSnapshot.docs) {
      final data = doc.data();
      final appartementId = data['appartementId']?.toString() ?? '';
      final numero = appartementNumbers[appartementId] ?? 'N/A';
      final annee = data['annee'] ?? 0;
      final mois = data['mois'] ?? 0;
      final montantRestant = _parseDouble(data['montant_restant']) ?? 0.0;

      if (montantRestant > 0) {
        totalDettes += montantRestant;
        detteCount++;
        const months = ['Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Jun', 'Jul', 'Aoû', 'Sep', 'Oct', 'Nov', 'Déc'];
        final periode = '${months[mois - 1]} $annee';
        final status = montantRestant > 100 ? 'URGENT' : (montantRestant > 50 ? 'ATTENTION' : 'NORMAL');
        final statusIcon = status == 'URGENT' ? '🔴' : (status == 'ATTENTION' ? '🟠' : '🟡');

        buffer.writeln('│  $numero'.padRight(13) + ' │ ${periode.padRight(14)} │ ${_safeFormat(montantRestant).padLeft(16)} DT │ $statusIcon $status'.padRight(19) + '│');
      }
    }

    if (detteCount == 0) {
      buffer.writeln('│                    ✅ Aucune dette impayée à signaler                          │');
    }

    buffer.writeln('├─────────────────────────────────────────────────────────────────────────────┤');
    buffer.writeln('│  TOTAL DES DETTES : ${_safeFormat(totalDettes).padLeft(40)} DT');
    buffer.writeln('│  NOMBRE DE DETTES  : ${detteCount.toString().padLeft(40)}');
    buffer.writeln('└─────────────────────────────────────────────────────────────────────────────┘');
    buffer.writeln('');
    buffer.writeln('╔══════════════════════════════════════════════════════════════════════════════╗');
    buffer.writeln('║  SyndiPRO - Application de gestion de copropriété                            ║');
    buffer.writeln('╚══════════════════════════════════════════════════════════════════════════════╝');

    return buffer.toString();
  }

  void _showReportDialog(String title, String content) {
    if (!_isMounted) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.description, color: AppColors.primaryDark),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Container(
          width: double.maxFinite,
          constraints: const BoxConstraints(maxHeight: 500, maxWidth: 700),
          child: SingleChildScrollView(
            child: SelectableText(
              content,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: content));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Copié dans le presse-papier'), duration: Duration(seconds: 2)),
              );
            },
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Copier'),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, size: 18),
            label: const Text('Fermer'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryDark,
              foregroundColor: Colors.white,
            ),
          ),
        ],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
    );
  }

  // ==================== BUILD ====================

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isTablet = screenSize.width > 600;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: const Center(child: CircularProgressIndicator(color: AppColors.primaryDark)),
      );
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: AppDrawer(
        userName: _userName,
        userEmail: _userEmail,
        userRole: _userRole,
        userPhotoUrl: _userPhotoUrl,
        onLogout: _showLogoutDialog,
        adminMode: true,
        asDrawer: true,
        travauxUrgents: _worksInProgress,
        travauxCritiques: _worksInProgress,
      ),
      appBar: AppBar(
        title: Text(_selectedIndex < _pageTitles.length ? _pageTitles[_selectedIndex] : 'SyndiPRO'),
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        elevation: _isScrolled ? 4 : 0,
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        actions: [
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined, color: Colors.white),
                onPressed: () {
                  if (_isMounted) {
                    setState(() => _selectedIndex = 10);
                  }
                },
              ),
              if (_unreadNotifications > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(color: AppColors.error, shape: BoxShape.circle),
                    constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
                    child: Text(
                      _unreadNotifications > 9 ? '9+' : '$_unreadNotifications',
                      style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: isTablet
            ? Row(
          children: [
            Container(
              width: 280,
              margin: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: AppDrawer(
                userName: _userName,
                userEmail: _userEmail,
                userRole: _userRole,
                userPhotoUrl: _userPhotoUrl,
                onLogout: _showLogoutDialog,
                adminMode: true,
                asDrawer: false,
                travauxUrgents: _worksInProgress,
                travauxCritiques: _worksInProgress,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: _buildContent(screenSize)),
          ],
        )
            : _buildContent(screenSize),
      ),
    );
  }

  Widget _buildContent(Size screenSize) {
    // S'assurer que l'index est valide
    if (_selectedIndex < 0 || _selectedIndex >= _pageTitles.length) {
      _selectedIndex = 0;
    }

    switch (_selectedIndex) {
      case 0: return _buildDashboard(screenSize);
      case 1: return const UsersPage();
      case 2: return const ResidencesPage();
      case 3: return const BatimentsPage();
      case 4: return const AppartementsPage();
      case 5: return const ParkingsPage();
      case 6: return const PaiementsPage();
      case 7: return const Center(child: Text('Travaux'));
      case 8: return const Center(child: Text('Documents'));
      case 9: return const SettingsPage();
      case 10: return const Center(child: Text('Notifications'));
      default: return _buildDashboard(screenSize);
    }
  }

  // ==================== DASHBOARD ====================

  Widget _buildDashboard(Size screenSize) {
    return SingleChildScrollView(
      controller: _scrollController,
      padding: EdgeInsets.all(screenSize.width * 0.04),
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildKPICard(),
            const SizedBox(height: 8),
            _buildStatsSection(),
            const SizedBox(height: 8),
            _buildLineChart(),
            const SizedBox(height: 8),
            _buildDonutChart(),
            const SizedBox(height: 6),
            _buildTopPerformers(),
            const SizedBox(height: 8),
            _buildFinancialOverviewSection(),
            const SizedBox(height: 8),
            _buildQuickActionsCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildKPICard() {
    final bool isPositiveGrowth = _yearlyGrowth >= 0;
    final String growthText = '${isPositiveGrowth ? "+" : ""}${_safeFormat(_yearlyGrowth, decimals: 1)}%';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [Colors.purple.shade700, Colors.purple.shade900]),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.purple.withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('⚡ Performance', style: TextStyle(color: Colors.white70, fontSize: 11)),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.info_outline, size: 12, color: Colors.white.withOpacity(0.5)),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  'Performance vs année dernière: $growthText',
                  style: TextStyle(fontSize: 9, color: Colors.white.withOpacity(0.6)),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Row(
            children: [
              Container(width: 3, height: 18, decoration: BoxDecoration(color: AppColors.primaryDark, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 8),
              const Text('📊 Statistiques', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
              const Spacer(),
              Text('Mise à jour récente', style: TextStyle(fontSize: 10, color: AppColors.textSecondary.withOpacity(0.7))),
            ],
          ),
        ),
        SizedBox(
          height: 105,
          child: ListView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            children: [
              _buildCompactStatCard('Utilisateurs', '$_usersCount', Icons.people, AppColors.primaryDark, '+12%'),
              const SizedBox(width: 10),
              _buildCompactStatCard('Résidences', '$_residencesCount', Icons.apartment, AppColors.accentBlue, '+3%'),
              const SizedBox(width: 10),
              _buildCompactStatCard('Bâtiments', '$_batimentsCount', Icons.business, AppColors.accentBlue, '+2%'),
              const SizedBox(width: 10),
              _buildCompactStatCard('Appartements', '$_appartementsCount', Icons.apartment, AppColors.accentBlue, '+5%'),
              const SizedBox(width: 10),
              _buildCompactStatCard('Parkings', '$_parkingsCount', Icons.local_parking, AppColors.accentBlue, '0%'),
              const SizedBox(width: 10),
              _buildCompactStatCard('Travaux', '$_worksInProgress', Icons.build, AppColors.warning, _worksInProgress > 0 ? "+$_worksInProgress" : "0"),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompactStatCard(String title, String value, IconData icon, Color color, String trend) {
    return Container(
      width: 115,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, color: color, size: 16),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: trend.startsWith('+') ? Colors.green.withOpacity(0.1) : Colors.grey.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(trend, style: TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: trend.startsWith('+') ? Colors.green : Colors.grey)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          Text(title, style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  Widget _buildLineChart() {
    final months = ['Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Jun', 'Jul', 'Aoû', 'Sep', 'Oct', 'Nov', 'Déc'];
    final double maxValue = [..._monthlyPayments, ..._monthlyDue].reduce((a, b) => a > b ? a : b);
    final double chartHeight = 200.0;

    if (maxValue == 0) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 2))],
        ),
        child: const Center(
          child: Column(
            children: [
              Icon(Icons.bar_chart, size: 50, color: Colors.grey),
              SizedBox(height: 10),
              Text('Aucune donnée disponible', style: TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('📈 Évolution des paiements', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _monthlyEvolution >= 0 ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Icon(_monthlyEvolution >= 0 ? Icons.trending_up : Icons.trending_down, size: 16,
                        color: _monthlyEvolution >= 0 ? Colors.green : Colors.red),
                    const SizedBox(width: 6),
                    Text('${_monthlyEvolution >= 0 ? "+" : ""}${_safeFormat(_monthlyEvolution, decimals: 1)}%',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                            color: _monthlyEvolution >= 0 ? Colors.green : Colors.red)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('Allocation des paiements selon la méthode FIFO', style: TextStyle(fontSize: 10, color: Colors.grey[500])),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildChartToggle('💰 Paiements', 0),
              const SizedBox(width: 10),
              _buildChartToggle('📊 Dettes', 1),
              const SizedBox(width: 10),
              _buildChartToggle('📈 Comparaison', 2),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: chartHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return CustomPaint(
                  painter: _DynamicLineChartPainter(
                    payments: _monthlyPayments,
                    dues: _monthlyDue,
                    maxValue: maxValue,
                    chartHeight: chartHeight,
                    mode: _selectedChartIndex,
                    width: constraints.maxWidth,
                    animationValue: _animationController.value,
                  ),
                  size: Size(constraints.maxWidth, chartHeight),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(months.length, (index) {
                final paymentValue = _monthlyPayments[index];
                final dueValue = _monthlyDue[index];
                return Container(
                  width: 55,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      Text(months[index], style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Colors.grey)),
                      const SizedBox(height: 4),
                      if ((_selectedChartIndex == 0 || _selectedChartIndex == 2) && paymentValue > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          decoration: BoxDecoration(color: Colors.green.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                          child: Text('${_safeFormat(paymentValue, decimals: 0)}',
                              style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Colors.green)),
                        ),
                      if (_selectedChartIndex == 1 && dueValue > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                          child: Text('${_safeFormat(dueValue, decimals: 0)}',
                              style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Colors.orange)),
                        ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChartToggle(String label, int index) {
    final isSelected = _selectedChartIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedChartIndex = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryDark : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? Colors.transparent : Colors.grey.withOpacity(0.3)),
        ),
        child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: isSelected ? Colors.white : AppColors.textSecondary)),
      ),
    );
  }

  Widget _buildDonutChart() {
    double paidPercentage = 0.0;
    double remainingPercentage = 0.0;
    double advancePercentage = 0.0;

    if (_totalDue > 0) {
      paidPercentage = (_totalPaid / _totalDue) * 100;
      remainingPercentage = (_totalRestant / _totalDue) * 100;
      advancePercentage = (_totalAdvance / _totalDue) * 100;
    }

    if (_totalAdvance > 0) {
      remainingPercentage = 0;
    }

    if ((_totalPaid - _totalDue).abs() < 0.01) {
      advancePercentage = 0;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('🥧 Répartition financière', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 100,
                height: 100,
                child: CustomPaint(
                  painter: _DonutChartPainter(
                    paidPercentage: paidPercentage.clamp(0, 100).toDouble(),
                    remainingPercentage: remainingPercentage.clamp(0, 100).toDouble(),
                    advancePercentage: advancePercentage.clamp(0, 100).toDouble(),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLegendItem('Payé', paidPercentage, Colors.green, _totalPaid),
                    const SizedBox(height: 6),
                    if (_totalRestant > 0)
                      _buildLegendItem('Reste', remainingPercentage, Colors.orange, _totalRestant),
                    if (_totalAdvance > 0)
                      _buildLegendItem('Avance', advancePercentage, Colors.blue, _totalAdvance),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(color: Colors.grey.withOpacity(0.2)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Taux de couverture', style: TextStyle(fontSize: 11, color: Colors.grey[600])),
              Text('${_safeFormat(_recoveryRate, decimals: 1)}%',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.primaryDark)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: (_recoveryRate / 100).clamp(0.0, 1.0),
              backgroundColor: Colors.grey[200],
              color: Colors.green,
              minHeight: 5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String label, double percentage, Color color, double amount) {
    return Row(
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${_safeFormat(percentage, decimals: 1)}%',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
            ),
            Text(
              '${_safeFormat(amount, decimals: 0)} DT',
              style: TextStyle(fontSize: 9, color: Colors.grey[500]),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTopPerformers() {
    if (_topContributors.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))]),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [Icon(Icons.emoji_events, size: 16, color: Colors.amber), SizedBox(width: 6), Text('🏆 Top contributeurs', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600))]),
            SizedBox(height: 12),
            Center(child: Text('Aucune donnée disponible', style: TextStyle(fontSize: 12, color: Colors.grey))),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [Icon(Icons.emoji_events, size: 16, color: Colors.amber), SizedBox(width: 6), Text('🏆 Top contributeurs', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600))]),
          const SizedBox(height: 12),
          Row(
            children: _topContributors.asMap().entries.map((entry) {
              final index = entry.key;
              final contributor = entry.value;
              final total = contributor['total'] as double;
              final numero = contributor['numero'] as String;
              final maxTotal = _topContributors.isNotEmpty ? (_topContributors.first['total'] as double) : 1.0;
              final percentage = maxTotal > 0 ? (total / maxTotal * 100).toInt() : 0;
              final Color color = index == 0 ? Colors.green : (index == 1 ? Colors.blue : Colors.orange);

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: color.withOpacity(0.05), borderRadius: BorderRadius.circular(10), border: Border.all(color: color.withOpacity(0.2))),
                    child: Column(
                      children: [
                        Text('Appt $numero', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 3),
                        Text('${_safeFormat(total, decimals: 0)} DT', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
                        const SizedBox(height: 3),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(value: percentage / 100, backgroundColor: color.withOpacity(0.2), color: color, minHeight: 3),
                        ),
                        const SizedBox(height: 3),
                        Text('$percentage%', style: TextStyle(fontSize: 8, color: Colors.grey[600])),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildFinancialOverviewSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 4),
          child: Row(
            children: [
              Container(width: 3, height: 9, decoration: BoxDecoration(color: AppColors.primaryDark, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 8),
              const Text('💰 Situation financière', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(gradient: _primaryGradient, borderRadius: BorderRadius.circular(18), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 12, offset: const Offset(0, 4))]),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Résumé financier', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(16)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_recoveryRate >= 80 ? Icons.verified : Icons.warning, size: 11, color: Colors.white),
                        const SizedBox(width: 4),
                        Text('${_safeFormat(_recoveryRate, decimals: 1)}%', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: _buildFinancialMetric('Total payé', '${_safeFormat(_totalPaid)} DT', Icons.check_circle, Colors.green[400]!, 'Montant encaissé')),
                  const SizedBox(width: 8),
                  Expanded(child: _buildFinancialMetric('Total dû', '${_safeFormat(_totalDue)} DT', Icons.receipt, Colors.orange[400]!, 'Charges à payer')),
                  const SizedBox(width: 8),
                  Expanded(child: _buildFinancialMetric(_totalAdvance > 0 ? 'Crédit' : 'Reste',
                      _totalAdvance > 0 ? '${_safeFormat(_totalAdvance)} DT' : '${_safeFormat(_totalRestant)} DT',
                      _totalAdvance > 0 ? Icons.credit_score : Icons.warning,
                      _totalAdvance > 0 ? Colors.blue[400]! : (_totalRestant > 0 ? Colors.red[400]! : Colors.white),
                      _totalAdvance > 0 ? 'Crédit disponible' : 'À régulariser')),
                ],
              ),
              const SizedBox(height: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Progression du recouvrement', style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 10), overflow: TextOverflow.ellipsis)),
                      const SizedBox(width: 8),
                      Flexible(child: Text('${_safeFormat(_totalPaid)} / ${_safeFormat(_totalDue)} DT',
                          style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 10, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(value: (_recoveryRate / 100).clamp(0.0, 1.0), backgroundColor: Colors.white.withOpacity(0.2), color: Colors.green[400], minHeight: 6),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.access_time, size: 10, color: Colors.white70), const SizedBox(width: 4), Text('En attente: $_pendingPayments', style: const TextStyle(color: Colors.white70, fontSize: 10))]),
                      ),
                      if (_latePaymentsCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: Colors.red.withOpacity(0.3), borderRadius: BorderRadius.circular(12)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.warning, size: 10, color: Colors.white), const SizedBox(width: 4), Text('Retard: $_latePaymentsCount', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500))]),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFinancialMetric(String title, String value, IconData icon, Color color, String subtitle) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(color: color.withOpacity(0.2), borderRadius: BorderRadius.circular(6)), child: Icon(icon, color: color, size: 11)),
              const SizedBox(width: 4),
              Expanded(child: Text(title, style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 9), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(subtitle, style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 8), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _buildQuickActionsCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [Icon(Icons.touch_app, color: AppColors.primaryDark, size: 20), SizedBox(width: 8), Text('Actions rapides', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary))]),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _buildActionButton(
                  icon: Icons.receipt_long,
                  label: 'Voir les dettes',
                  color: AppColors.warning,
                  onTap: () {
                    if (_isMounted) {
                      setState(() {
                        _selectedIndex = 6; // Paiements
                      });
                      _scrollController.animateTo(
                        0,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOut,
                      );
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildActionButton(
                  icon: Icons.file_copy,
                  label: 'Générer rapport',
                  color: AppColors.accentBlue,
                  onTap: _generateDynamicReport,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({required IconData icon, required String label, required Color color, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4)]),
        child: Column(
          children: [
            Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color, size: 24)),
            const SizedBox(height: 8),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.textPrimary), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

// ==================== PAINTERS ====================

class _DynamicLineChartPainter extends CustomPainter {
  final List<double> payments;
  final List<double> dues;
  final double maxValue;
  final double chartHeight;
  final int mode;
  final double width;
  final double animationValue;

  _DynamicLineChartPainter({
    required this.payments,
    required this.dues,
    required this.maxValue,
    required this.chartHeight,
    required this.mode,
    required this.width,
    required this.animationValue,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paintGrid = Paint()..color = Colors.grey.withOpacity(0.2)..strokeWidth = 0.5;
    for (int i = 0; i <= 4; i++) {
      final y = (i * chartHeight / 4);
      canvas.drawLine(Offset(0, y), Offset(width, y), paintGrid);
    }

    final step = width / 11;
    for (int i = 0; i <= 11; i++) {
      final x = i * step;
      canvas.drawLine(Offset(x, 0), Offset(x, chartHeight), paintGrid);
    }

    if (mode == 0 || mode == 2) {
      final fillPaint = Paint()..color = Colors.green.withOpacity(0.1)..style = PaintingStyle.fill;
      final pathFill = Path();
      for (int i = 0; i < payments.length; i++) {
        final x = i * step;
        final y = chartHeight - (payments[i] / maxValue) * chartHeight * animationValue;
        if (i == 0) pathFill.moveTo(x, y);
        else pathFill.lineTo(x, y);
      }
      pathFill.lineTo(width, chartHeight);
      pathFill.lineTo(0, chartHeight);
      pathFill.close();
      canvas.drawPath(pathFill, fillPaint);
    }

    if (mode == 0 || mode == 2) {
      final paintPayment = Paint()..color = Colors.green..strokeWidth = 3..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
      final pathPayment = Path();
      for (int i = 0; i < payments.length; i++) {
        final x = i * step;
        final y = chartHeight - (payments[i] / maxValue) * chartHeight * animationValue;
        if (i == 0) pathPayment.moveTo(x, y);
        else {
          final prevX = (i - 1) * step;
          final prevY = chartHeight - (payments[i - 1] / maxValue) * chartHeight * animationValue;
          final midX = (prevX + x) / 2;
          final midY = (prevY + y) / 2;
          pathPayment.quadraticBezierTo(prevX, prevY, midX, midY);
        }
      }
      canvas.drawPath(pathPayment, paintPayment);
      for (int i = 0; i < payments.length; i++) {
        final x = i * step;
        final y = chartHeight - (payments[i] / maxValue) * chartHeight * animationValue;
        if (payments[i] > 0) {
          canvas.drawCircle(Offset(x, y), 5 * animationValue, Paint()..color = Colors.green);
          canvas.drawCircle(Offset(x, y), 3 * animationValue, Paint()..color = Colors.white);
        }
      }
    }

    if (mode == 1 || mode == 2) {
      final paintDue = Paint()..color = Colors.orange..strokeWidth = 3..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
      final pathDue = Path();
      for (int i = 0; i < dues.length; i++) {
        final x = i * step;
        final y = chartHeight - (dues[i] / maxValue) * chartHeight * animationValue;
        if (i == 0) pathDue.moveTo(x, y);
        else {
          final prevX = (i - 1) * step;
          final prevY = chartHeight - (dues[i - 1] / maxValue) * chartHeight * animationValue;
          final midX = (prevX + x) / 2;
          final midY = (prevY + y) / 2;
          pathDue.quadraticBezierTo(prevX, prevY, midX, midY);
        }
      }
      canvas.drawPath(pathDue, paintDue);

      for (int i = 0; i < dues.length; i++) {
        final x = i * step;
        final y = chartHeight - (dues[i] / maxValue) * chartHeight * animationValue;
        if (dues[i] > 0) {
          canvas.drawCircle(Offset(x, y), 5 * animationValue, Paint()..color = Colors.orange);
          canvas.drawCircle(Offset(x, y), 3 * animationValue, Paint()..color = Colors.white);
        }
      }
    }

    if (animationValue > 0.95) {
      for (int i = 0; i < payments.length; i++) {
        final x = i * step;
        if (mode == 0 || mode == 2) {
          final y = chartHeight - (payments[i] / maxValue) * chartHeight;
          if (payments[i] > 0) {
            final textPainter = TextPainter(text: TextSpan(text: '${_safeFormat(payments[i], decimals: 0)}', style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Colors.green)), textDirection: TextDirection.ltr);
            textPainter.layout();
            textPainter.paint(canvas, Offset(x - textPainter.width / 2, y - 18));
          }
        }
        if (mode == 1 || mode == 2) {
          final y = chartHeight - (dues[i] / maxValue) * chartHeight;
          if (dues[i] > 0) {
            final textPainter = TextPainter(text: TextSpan(text: '${_safeFormat(dues[i], decimals: 0)}', style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Colors.orange)), textDirection: TextDirection.ltr);
            textPainter.layout();
            textPainter.paint(canvas, Offset(x - textPainter.width / 2, y - 18));
          }
        }
      }
    }
  }

  String _safeFormat(double value, {int decimals = 0}) {
    if (value.isNaN || value.isInfinite) return '0';
    return value.toStringAsFixed(decimals);
  }

  @override
  bool shouldRepaint(covariant _DynamicLineChartPainter oldDelegate) {
    return oldDelegate.payments != payments || oldDelegate.dues != dues || oldDelegate.mode != mode || oldDelegate.animationValue != animationValue;
  }
}

class _DonutChartPainter extends CustomPainter {
  final double paidPercentage;
  final double remainingPercentage;
  final double advancePercentage;

  _DonutChartPainter({required this.paidPercentage, required this.remainingPercentage, required this.advancePercentage});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final paint = Paint()..style = PaintingStyle.stroke..strokeWidth = 16..strokeCap = StrokeCap.round;
    double startAngle = -90 * 3.14159 / 180;

    final paidSweep = (paidPercentage / 100) * 360 * 3.14159 / 180;
    paint.color = Colors.green;
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), startAngle, paidSweep, false, paint);
    startAngle += paidSweep;

    final remainingSweep = (remainingPercentage / 100) * 360 * 3.14159 / 180;
    if (remainingSweep > 0) {
      paint.color = Colors.orange;
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), startAngle, remainingSweep, false, paint);
      startAngle += remainingSweep;
    }

    if (advancePercentage > 0) {
      final advanceSweep = (advancePercentage / 100) * 360 * 3.14159 / 180;
      paint.color = Colors.blue;
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), startAngle, advanceSweep, false, paint);
    }

    canvas.drawCircle(center, radius - 12, Paint()..color = Colors.white..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}