import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../utils/constants.dart';
import '../../widgets/custom_app_bar.dart';
import '../admin/appartements_page.dart';
import '../admin/batiments_Page.dart';
import '../admin/parkings_page.dart';
import '../admin/residences_page.dart';
import '../admin/users_page.dart';
import '../admin/works_page.dart';
import '../paiements/paiements_page.dart';
import '../settings/settings_page.dart';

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

  // Données pour les graphiques (corrigées avec FIFO)
  List<double> _monthlyPayments = List.filled(12, 0.0);
  List<double> _monthlyDue = List.filled(12, 0.0);
  double _monthlyEvolution = 0.0;
  double _yearlyGrowth = 0.0;
  int _selectedChartIndex = 0;

  // Données pour les top contributeurs (réelles)
  List<Map<String, dynamic>> _topContributors = [];

  int _unreadNotifications = 0;

  // Role management
  List<String> _availableRoles = [];
  String? _currentRole;
  bool _isSwitchingRole = false;

  // Stream controllers pour le rafraîchissement automatique
  late Stream<QuerySnapshot> _paymentsStream;
  late Stream<QuerySnapshot> _dettesStream;

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ScrollController _scrollController = ScrollController();
  bool _isScrolled = false;

  static const List<String> adminRoles = ['ADMIN', 'PRESIDENT', 'TRESORIER'];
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
    _paymentsStream = FirebaseFirestore.instance
        .collection('paiements')
        .snapshots();

    _dettesStream = FirebaseFirestore.instance
        .collection('dettes')
        .snapshots();

    _paymentsStream.listen((snapshot) {
      if (mounted && !_isLoading) {
        _refreshFinancialData();
      }
    });

    _dettesStream.listen((snapshot) {
      if (mounted && !_isLoading) {
        _refreshFinancialData();
      }
    });
  }

  Future<void> _refreshFinancialData() async {
    await Future.wait([
      _loadFinancialStats(),
      _loadMonthlyDataFIFO(),
      _loadTopContributors(),
    ]);
    if (mounted) setState(() {});
  }

  void _setupScrollListener() {
    _scrollController.addListener(() {
      if (_scrollController.offset > 10 && !_isScrolled) {
        setState(() => _isScrolled = true);
      } else if (_scrollController.offset <= 10 && _isScrolled) {
        setState(() => _isScrolled = false);
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initializeData() async {
    await Future.wait([_loadData(), _loadUserRoles()]);
  }

  Future<void> _loadUserRoles() async {
    final user = _authService.currentUser;
    if (user == null) return;
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      if (doc.exists) {
        final data = doc.data()!;
        final roles = _extractRoles(data);
        setState(() {
          _availableRoles = roles;
          _currentRole = data['selectedRole'] ?? (roles.isNotEmpty ? roles.first : null);
        });
      }
    } catch (e) {
      _showError('Erreur chargement des rôles: $e');
    }
  }

  List<String> _extractRoles(Map<String, dynamic> data) {
    if (data['roles'] != null) return List<String>.from(data['roles']);
    if (data['availableRoles'] != null) return List<String>.from(data['availableRoles']);
    final roles = <String>[];
    if (data['isAdmin'] == true) roles.add('ADMIN');
    if (data['isCoproprietaire'] == true) roles.add('COPROPRIETAIRE');
    if (data['isLocataire'] == true) roles.add('LOCATAIRE');
    if (data['isTresorier'] == true) roles.add('TRESORIER');
    if (data['isPresident'] == true) roles.add('PRESIDENT');
    if (data['isGardien'] == true) roles.add('GARDIEN');
    return roles;
  }

  Future<void> _loadData() async {
    final user = _authService.currentUser;
    if (user != null) await _loadUserData(user);
    try {
      await Future.wait([
        _loadUsersCount(), _loadResidencesCount(), _loadBatimentsCount(),
        _loadAppartementsCount(), _loadParkingsCount(), _loadFinancialStats(),
        _loadWorksStats(), _loadMonthlyDataFIFO(), _loadTopContributors(),
      ]);
      if (mounted) setState(() => _isLoading = false);
    } catch (e) {
      _showError('Erreur de chargement: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadUserData(firebase_auth.User user) async {
    final userModel = await _firestoreService.getUser(user.uid);
    if (userModel != null) {
      setState(() {
        _userName = userModel.fullName ?? 'Administrateur';
        _userEmail = user.email!;
        _userRole = userModel.selectedRole;
        _userPhotoUrl = userModel.photoUrl;
      });
    }
    try {
      _unreadNotifications = await _firestoreService.getUnreadNotificationsCount(user.uid);
    } catch (e) {}
  }

  Future<void> _loadUsersCount() async {
    try {
      final users = await _firestoreService.getAllUsers();
      if (mounted) setState(() => _usersCount = users.length);
    } catch (e) {}
  }

  Future<void> _loadResidencesCount() async {
    try {
      final snapshot = await FirebaseFirestore.instance.collection('residences').get();
      if (mounted) setState(() => _residencesCount = snapshot.docs.length);
    } catch (e) {}
  }

  Future<void> _loadBatimentsCount() async {
    try {
      final snapshot = await FirebaseFirestore.instance.collection('batiments').get();
      if (mounted) setState(() => _batimentsCount = snapshot.docs.length);
    } catch (e) {}
  }

  Future<void> _loadAppartementsCount() async {
    try {
      final snapshot = await FirebaseFirestore.instance.collection('appartements').get();
      if (mounted) setState(() => _appartementsCount = snapshot.docs.length);
    } catch (e) {}
  }

  Future<void> _loadParkingsCount() async {
    try {
      final snapshot = await FirebaseFirestore.instance.collection('parkings').get();
      if (mounted) setState(() => _parkingsCount = snapshot.docs.length);
    } catch (e) {}
  }

  Future<void> _loadFinancialStats() async {
    try {
      final now = DateTime.now();
      final currentMonth = now.month;
      final currentYear = now.year;

      final dettesSnapshot = await FirebaseFirestore.instance.collection('dettes').get();
      final paymentsSnapshot = await FirebaseFirestore.instance.collection('paiements').get();

      double totalDue = 0.0;
      double totalPaid = 0.0;
      int pendingCount = 0;
      int lateCount = 0;

      for (final doc in dettesSnapshot.docs) {
        final data = doc.data();
        final annee = _parseInt(data['annee']);
        final mois = _parseInt(data['mois']);
        if (annee == 0 || mois == 0) continue;
        final isDue = annee < currentYear || (annee == currentYear && mois <= currentMonth);
        if (isDue) {
          final montant = _parseDouble(data['montant_original']) ??
              _parseDouble(data['montantOriginal']) ??
              _parseDouble(data['montant']) ?? 0.0;
          if (montant > 0) totalDue += montant;
        }
      }

      for (final doc in paymentsSnapshot.docs) {
        final data = doc.data();
        final status = data['status']?.toString().toLowerCase() ?? 'pending';
        final montant = _parseDouble(data['montant']) ?? 0.0;
        final datePaiement = data['datePaiement'] as Timestamp?;
        if (status == 'pending') {
          pendingCount++;
          if (datePaiement != null && datePaiement.toDate().isBefore(now)) lateCount++;
        }
        if (status == 'paid' || status == 'partial') totalPaid += montant;
      }

      final totalAdvance = totalPaid > totalDue ? totalPaid - totalDue : 0.0;
      final totalRestant = totalPaid < totalDue ? totalDue - totalPaid : 0.0;
      final recoveryRate = totalDue > 0 ? (totalPaid / totalDue) * 100 : 100.0;

      if (mounted) {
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
    } catch (e) {}
  }

  Future<void> _loadMonthlyDataFIFO() async {
    try {
      final now = DateTime.now();
      final currentYear = now.year;
      final currentMonth = now.month;

      final paymentsSnapshot = await FirebaseFirestore.instance
          .collection('paiements')
          .get();

      final dettesSnapshot = await FirebaseFirestore.instance
          .collection('dettes')
          .get();

      List<Map<String, dynamic>> allDettes = [];
      Map<String, double> monthlyDue = {};

      for (int i = 1; i <= 12; i++) {
        monthlyDue['${currentYear}_$i'] = 0.0;
      }

      for (var doc in dettesSnapshot.docs) {
        final data = doc.data();
        final annee = _parseInt(data['annee']);
        final mois = _parseInt(data['mois']);
        final montantOriginal = _parseDouble(data['montant_original']) ??
            _parseDouble(data['montantOriginal']) ??
            _parseDouble(data['montant']) ?? 0.0;

        if (annee > 0 && mois > 0 && montantOriginal > 0) {
          if (annee == currentYear) {
            final key = '${annee}_$mois';
            monthlyDue[key] = (monthlyDue[key] ?? 0.0) + montantOriginal;
          }

          allDettes.add({
            'id': doc.id,
            'annee': annee,
            'mois': mois,
            'montant': montantOriginal,
            'montantRestant': montantOriginal,
          });
        }
      }

      allDettes.sort((a, b) {
        if (a['annee'] != b['annee']) return a['annee'].compareTo(b['annee']);
        return a['mois'].compareTo(b['mois']);
      });

      Map<String, double> paidByMonth = {};
      for (int i = 1; i <= 12; i++) {
        paidByMonth['${currentYear}_$i'] = 0.0;
      }

      for (var doc in paymentsSnapshot.docs) {
        final data = doc.data();
        final status = data['status']?.toString().toLowerCase() ?? 'pending';
        final montantTotal = _parseDouble(data['montant']) ?? 0.0;

        if (status != 'paid' && status != 'partial') continue;
        if (montantTotal <= 0) continue;

        final allocationDetails = data['allocationDetails'];
        double montantRestantAPayer = montantTotal;

        if (allocationDetails != null && allocationDetails is List && allocationDetails.isNotEmpty) {
          for (var alloc in allocationDetails) {
            if (alloc is Map<String, dynamic>) {
              final annee = alloc['annee'] as int?;
              final mois = alloc['mois'] as int?;
              final montantAlloue = _parseDouble(alloc['montant']) ?? 0.0;

              if (annee != null && mois != null && montantAlloue > 0 && annee == currentYear) {
                final key = '${annee}_$mois';
                paidByMonth[key] = (paidByMonth[key] ?? 0.0) + montantAlloue;
                montantRestantAPayer -= montantAlloue;
              }
            }
          }
        }

        if (montantRestantAPayer > 0.01) {
          for (var dette in allDettes) {
            if (montantRestantAPayer <= 0.01) break;

            final montantRestantDette = (dette['montantRestant'] as double);
            if (montantRestantDette <= 0) continue;

            final annee = dette['annee'];
            final mois = dette['mois'];
            final key = '${annee}_$mois';

            final montantAlloue = montantRestantAPayer > montantRestantDette
                ? montantRestantDette
                : montantRestantAPayer;

            if (annee == currentYear) {
              paidByMonth[key] = (paidByMonth[key] ?? 0.0) + montantAlloue;
            }
            dette['montantRestant'] = montantRestantDette - montantAlloue;
            montantRestantAPayer -= montantAlloue;
          }
        }
      }

      List<double> monthlyPayments = List.filled(12, 0.0);
      List<double> monthlyDueList = List.filled(12, 0.0);

      for (int i = 1; i <= 12; i++) {
        final key = '${currentYear}_$i';
        monthlyPayments[i - 1] = paidByMonth[key] ?? 0.0;
        monthlyDueList[i - 1] = monthlyDue[key] ?? 0.0;
      }

      double totalLast6Months = 0, totalPrevious6Months = 0;
      for (int i = 0; i < 6; i++) totalPrevious6Months += monthlyPayments[i];
      for (int i = 6; i < 12; i++) totalLast6Months += monthlyPayments[i];
      _monthlyEvolution = totalPrevious6Months > 0
          ? ((totalLast6Months - totalPrevious6Months) / totalPrevious6Months) * 100
          : (totalLast6Months > 0 ? 100 : 0);

      final lastYearStart = DateTime(currentYear - 1, 1, 1);
      final lastYearEnd = DateTime(currentYear - 1, 12, 31, 23, 59, 59);

      final lastYearSnapshot = await FirebaseFirestore.instance
          .collection('paiements')
          .where('datePaiement', isGreaterThanOrEqualTo: Timestamp.fromDate(lastYearStart))
          .where('datePaiement', isLessThanOrEqualTo: Timestamp.fromDate(lastYearEnd))
          .get();

      double lastYearTotal = 0;
      for (final doc in lastYearSnapshot.docs) {
        final data = doc.data();
        final montant = _parseDouble(data['montant']) ?? 0.0;
        final status = data['status']?.toString().toLowerCase() ?? '';
        if (status == 'paid' || status == 'partial') {
          lastYearTotal += montant;
        }
      }

      double currentYearTotal = 0;
      for (int i = 0; i < currentMonth && i < monthlyPayments.length; i++) {
        currentYearTotal += monthlyPayments[i];
      }

      if (lastYearTotal > 0) {
        _yearlyGrowth = ((currentYearTotal - lastYearTotal) / lastYearTotal) * 100;
      } else if (currentYearTotal > 0) {
        _yearlyGrowth = 100;
      } else {
        _yearlyGrowth = 0;
      }

      if (mounted) setState(() {
        _monthlyPayments = monthlyPayments;
        _monthlyDue = monthlyDueList;
      });

    } catch (e) {
      print('Erreur chargement données : $e');
    }
  }

  Future<void> _loadTopContributors() async {
    try {
      final paymentsSnapshot = await FirebaseFirestore.instance
          .collection('paiements')
          .get();

      Map<String, double> contributions = {};
      Map<String, String> appartementNumbers = {};

      final appartementsSnapshot = await FirebaseFirestore.instance
          .collection('appartements')
          .get();

      for (var doc in appartementsSnapshot.docs) {
        final data = doc.data();
        final id = doc.id;
        final numero = data['numero']?.toString() ?? 'N/A';
        appartementNumbers[id] = numero;
      }

      for (var doc in paymentsSnapshot.docs) {
        final data = doc.data();
        final status = data['status']?.toString().toLowerCase() ?? '';
        final montant = _parseDouble(data['montant']) ?? 0.0;
        final appartementId = data['appartementId']?.toString();

        if ((status == 'paid' || status == 'partial') && montant > 0 && appartementId != null) {
          contributions[appartementId] = (contributions[appartementId] ?? 0.0) + montant;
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
      _topContributors = contributors.take(3).toList();

      if (mounted) setState(() {});

    } catch (e) {
      print('Erreur chargement top contributeurs: $e');
      _topContributors = [];
    }
  }

  Future<void> _loadWorksStats() async {
    try {
      final worksSnapshot = await FirebaseFirestore.instance.collection('travaux').get();
      final inProgress = worksSnapshot.docs.where((doc) {
        final status = doc.data()['status']?.toString().toLowerCase();
        return status == 'en_cours' || status == 'in_progress';
      }).length;
      if (mounted) setState(() => _worksInProgress = inProgress);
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
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red[400]),
    );
  }

  void _showSuccess(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.green[400]),
    );
  }

  Future<void> _switchRole(String newRole) async {
    if (_currentRole == newRole || _isSwitchingRole) return;
    setState(() => _isSwitchingRole = true);
    try {
      final user = _authService.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
          'selectedRole': newRole,
          'lastRoleSwitch': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        _showSuccess('Rôle changé : ${_getRoleDisplayName(newRole)}');
        if (mounted) Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
      }
    } catch (e) {
      _showError('Erreur lors du changement de rôle: $e');
    } finally {
      if (mounted) setState(() => _isSwitchingRole = false);
    }
  }

  String _getRoleDisplayName(String role) {
    switch (role) {
      case 'ADMIN': return 'Administrateur';
      case 'COPROPRIETAIRE': return 'Copropriétaire';
      case 'LOCATAIRE': return 'Locataire';
      case 'TRESORIER': return 'Trésorier';
      case 'PRESIDENT': return 'Président';
      case 'GARDIEN': return 'Gardien';
      default: return role;
    }
  }

  Color _getRoleColor(String role) {
    switch (role) {
      case 'ADMIN': return const Color(0xFF0D1B3E);
      case 'COPROPRIETAIRE': return const Color(0xFF1A2C5E);
      case 'LOCATAIRE': return const Color(0xFF2A3F7A);
      case 'TRESORIER': return const Color(0xFF3F5E9C);
      case 'PRESIDENT': return const Color(0xFF5A7BBF);
      case 'GARDIEN': return const Color(0xFF7C9AD9);
      default: return AppColors.primaryDark;
    }
  }

  IconData _getRoleIcon(String role) {
    switch (role) {
      case 'ADMIN': return Icons.admin_panel_settings;
      case 'COPROPRIETAIRE': return Icons.home;
      case 'LOCATAIRE': return Icons.key;
      case 'TRESORIER': return Icons.account_balance_wallet;
      case 'PRESIDENT': return Icons.star;
      case 'GARDIEN': return Icons.security;
      default: return Icons.person;
    }
  }

  String _getRoleDescription(String role) {
    switch (role) {
      case 'ADMIN': return 'Administration complète du système';
      case 'COPROPRIETAIRE': return 'Gestion de votre bien et suivi des charges';
      case 'LOCATAIRE': return 'Accès à votre espace locataire';
      case 'TRESORIER': return 'Gestion financière et suivi des paiements';
      case 'PRESIDENT': return 'Supervision et coordination du syndicat';
      case 'GARDIEN': return 'Gestion des accès et interventions';
      default: return role;
    }
  }

  // ==================== CARTE STATISTIQUE COMPACTE ====================

  Widget _buildCompactStatCard(String title, String value, IconData icon, Color color, String trend) {
    return Container(
      width: 115,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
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
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 16),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: trend.startsWith('+') ? Colors.green.withOpacity(0.1) : Colors.grey.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  trend,
                  style: TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.w600,
                    color: trend.startsWith('+') ? Colors.green : Colors.grey,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          Text(
            title,
            style: TextStyle(
              fontSize: 10,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ==================== GRAPHIQUE DYNAMIQUE ====================

  Widget _buildLineChart() {
    final months = ['Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Jun', 'Jul', 'Aoû', 'Sep', 'Oct', 'Nov', 'Déc'];
    final double maxValue = [..._monthlyPayments, ..._monthlyDue].reduce((a, b) => a > b ? a : b);
    final double chartHeight = 200.0;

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
              const Text('📈 Évolution des paiements ', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _monthlyEvolution >= 0 ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Icon(
                      _monthlyEvolution >= 0 ? Icons.trending_up : Icons.trending_down,
                      size: 16,
                      color: _monthlyEvolution >= 0 ? Colors.green : Colors.red,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${_monthlyEvolution >= 0 ? "+" : ""}${_safeFormat(_monthlyEvolution, decimals: 1)}%',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _monthlyEvolution >= 0 ? Colors.green : Colors.red,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Allocation des paiements selon la méthode FIFO (premier entré, premier sorti)',
            style: TextStyle(fontSize: 10, color: Colors.grey[500]),
          ),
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
          AnimatedContainer(
            duration: const Duration(milliseconds: 500),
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
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_selectedChartIndex == 0 || _selectedChartIndex == 2)
                GestureDetector(
                  onTap: () => setState(() => _selectedChartIndex = 0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: Colors.green,
                            shape: BoxShape.circle,
                            boxShadow: [BoxShadow(color: Colors.green.withOpacity(0.5), blurRadius: 4)],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text('Paiements ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.green)),
                      ],
                    ),
                  ),
                ),
              if (_selectedChartIndex == 1 || _selectedChartIndex == 2)
                const SizedBox(width: 12),
              if (_selectedChartIndex == 1 || _selectedChartIndex == 2)
                GestureDetector(
                  onTap: () => setState(() => _selectedChartIndex = 1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: Colors.orange,
                            shape: BoxShape.circle,
                            boxShadow: [BoxShadow(color: Colors.orange.withOpacity(0.5), blurRadius: 4)],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text('Dettes', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.orange)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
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
                          child: Text('${_safeFormat(paymentValue, decimals: 0)}', style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Colors.green)),
                        ),
                      if (_selectedChartIndex == 1 && dueValue > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                          child: Text('${_safeFormat(dueValue, decimals: 0)}', style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Colors.orange)),
                        ),
                    ],
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.grey.withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatChip(label: 'Meilleur mois', value: _getBestMonth(_monthlyPayments), icon: Icons.arrow_upward, color: Colors.green),
                Container(width: 1, height: 30, color: Colors.grey.withOpacity(0.2)),
                _buildStatChip(label: 'Pire mois', value: _getWorstMonth(_monthlyPayments), icon: Icons.arrow_downward, color: Colors.red),
                Container(width: 1, height: 30, color: Colors.grey.withOpacity(0.2)),
                _buildStatChip(label: 'Moyenne ', value: '${_safeFormat(_monthlyPayments.reduce((a, b) => a + b) / 12, decimals: 0)} DT', icon: Icons.trending_up, color: Colors.blue),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip({required String label, required String value, required IconData icon, required Color color}) {
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 10, color: Colors.grey[600])),
          ],
        ),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }

  String _getBestMonth(List<double> values) {
    int bestIndex = 0;
    for (int i = 1; i < values.length; i++) {
      if (values[i] > values[bestIndex]) bestIndex = i;
    }
    const months = ['Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Jun', 'Jul', 'Aoû', 'Sep', 'Oct', 'Nov', 'Déc'];
    return '${months[bestIndex]} (${_safeFormat(values[bestIndex], decimals: 0)} DT)';
  }

  String _getWorstMonth(List<double> values) {
    int worstIndex = 0;
    for (int i = 1; i < values.length; i++) {
      if (values[i] < values[worstIndex]) worstIndex = i;
    }
    const months = ['Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Jun', 'Jul', 'Aoû', 'Sep', 'Oct', 'Nov', 'Déc'];
    return '${months[worstIndex]} (${_safeFormat(values[worstIndex], decimals: 0)} DT)';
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
    final double paidPercentage = _totalDue > 0 ? (_totalPaid / _totalDue) * 100 : 0;
    final double remainingPercentage = _totalDue > 0 ? (_totalRestant / _totalDue) * 100 : 0;
    final double advancePercentage = _totalAdvance > 0 ? (_totalAdvance / _totalDue) * 100 : 0;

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
                    _buildLegendItem('Payé', paidPercentage, Colors.green),
                    const SizedBox(height: 6),
                    _buildLegendItem('Reste', remainingPercentage, Colors.orange),
                    if (_totalAdvance > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: _buildLegendItem('Avance', advancePercentage, Colors.blue),
                      ),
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
              Text('${_safeFormat(paidPercentage, decimals: 1)}%', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.primaryDark)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: paidPercentage / 100,
              backgroundColor: Colors.grey[200],
              color: Colors.green,
              minHeight: 5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String label, double percentage, Color color) {
    return Row(
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey))),
        Text('${_safeFormat(percentage, decimals: 1)}%', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
      ],
    );
  }

  Widget _buildKPICard() {
    final int currentMonth = DateTime.now().month;
    double monthlyAverage = 0;
    if (currentMonth > 0 && _monthlyPayments.isNotEmpty) {
      double total = 0;
      for (int i = 0; i < currentMonth && i < _monthlyPayments.length; i++) {
        total += _monthlyPayments[i];
      }
      monthlyAverage = currentMonth > 0 ? total / currentMonth : 0;
    }

    final bool isPositiveGrowth = _yearlyGrowth >= 0;
    final Color growthColor = isPositiveGrowth ? Colors.greenAccent : Colors.redAccent;
    final IconData growthIcon = isPositiveGrowth ? Icons.trending_up : Icons.trending_down;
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

  Widget _buildKPIMetric(String title, String value, IconData icon, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 16),
        ),
        const SizedBox(height: 6),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
        const SizedBox(height: 2),
        Text(title, style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 9), overflow: TextOverflow.ellipsis),
      ],
    );
  }

  Widget _buildTopPerformers() {
    if (_topContributors.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.emoji_events, size: 16, color: Colors.amber),
                SizedBox(width: 6),
                Text('🏆 Top contributeurs', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
              ],
            ),
            SizedBox(height: 12),
            Center(
              child: Text('Aucune donnée disponible', style: TextStyle(fontSize: 12, color: Colors.grey)),
            ),
          ],
        ),
      );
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
          const Row(
            children: [
              Icon(Icons.emoji_events, size: 16, color: Colors.amber),
              SizedBox(width: 6),
              Text('🏆 Top contributeurs', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: _topContributors.asMap().entries.map((entry) {
              final index = entry.key;
              final contributor = entry.value;
              final total = contributor['total'] as double;
              final numero = contributor['numero'] as String;

              final maxTotal = _topContributors.isNotEmpty ? (_topContributors.first['total'] as double) : 1.0;
              final percentage = maxTotal > 0 ? (total / maxTotal * 100).toInt() : 0;

              final Color color;
              if (index == 0) color = Colors.green;
              else if (index == 1) color = Colors.blue;
              else color = Colors.orange;

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: color.withOpacity(0.2)),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'Appt $numero',
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${_safeFormat(total, decimals: 0)} DT',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
                        ),
                        const SizedBox(height: 3),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            value: percentage / 100,
                            backgroundColor: color.withOpacity(0.2),
                            color: color,
                            minHeight: 3,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '$percentage%',
                          style: TextStyle(fontSize: 8, color: Colors.grey[600]),
                        ),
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

  // ==================== ACTIONS RAPIDES ====================

  Widget _buildQuickActionsCard(Size screenSize) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.touch_app, color: AppColors.primaryDark, size: 20),
              SizedBox(width: 8),
              Text(
                'Actions rapides',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _buildAnimatedActionButton(
                  icon: Icons.receipt_long,
                  label: 'Voir les dettes',
                  color: AppColors.warning,
                  onTap: () => setState(() => _selectedIndex = 6),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildAnimatedActionButton(
                  icon: Icons.file_copy,
                  label: 'Générer rapport',
                  color: AppColors.accentBlue,
                  onTap: () => _showGenerateReportDialog(),
                ),
              ),


            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return StatefulBuilder(
      builder: (context, setState) {
        bool isHovered = false;

        return MouseRegion(
          onEnter: (_) => setState(() => isHovered = true),
          onExit: (_) => setState(() => isHovered = false),
          child: GestureDetector(
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
              decoration: BoxDecoration(
                color: isHovered ? color.withOpacity(0.1) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isHovered ? color : Colors.grey.shade200,
                  width: isHovered ? 2 : 1,
                ),
                boxShadow: isHovered
                    ? [
                  BoxShadow(
                    color: color.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
                    : [],
              ),
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: isHovered
                          ? LinearGradient(
                        colors: [color, color.withOpacity(0.7)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                          : null,
                      color: isHovered ? null : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      icon,
                      color: isHovered ? Colors.white : color,
                      size: 24,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: isHovered ? color : AppColors.textPrimary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildQuickActionChip(IconData icon, String label, Color color, VoidCallback onTap) {
    return ActionChip(
      avatar: Icon(icon, size: 16, color: color),
      label: Text(label, style: TextStyle(color: color, fontSize: 11)),
      onPressed: onTap,
      backgroundColor: color.withOpacity(0.08),
      elevation: 0,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: color.withOpacity(0.2))),
    );
  }

  // ==================== GÉNÉRATION DE RAPPORT ====================

  Future<void> _showGenerateReportDialog() async {
    final reportType = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('📄 Générer un rapport', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.attach_money, color: Colors.green),
              title: const Text('Rapport financier'),
              subtitle: const Text('Détail des paiements et dettes '),
              onTap: () => Navigator.pop(context, 'financial'),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.people, color: Colors.blue),
              title: const Text('Rapport des résidents'),
              subtitle: const Text('Liste des copropriétaires et locataires'),
              onTap: () => Navigator.pop(context, 'residents'),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.build, color: Colors.orange),
              title: const Text('Rapport des travaux'),
              subtitle: const Text('Suivi des travaux en cours et terminés'),
              onTap: () => Navigator.pop(context, 'works'),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.trending_up, color: Colors.purple),
              title: const Text('Rapport de performance'),
              subtitle: const Text('Indicateurs clés de performance'),
              onTap: () => Navigator.pop(context, 'performance'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        ],
      ),
    );

    if (reportType != null) {
      await _generateReport(reportType);
    }
  }

  Future<void> _generateReport(String type) async {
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
                Text('Génération du rapport en cours...'),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      await Future.delayed(const Duration(seconds: 2));

      String reportContent = '';
      String reportTitle = '';

      switch (type) {
        case 'financial':
          reportTitle = 'Rapport financier ';
          reportContent = await _generateFinancialReport();
          break;
        case 'residents':
          reportTitle = 'Rapport des résidents';
          reportContent = await _generateResidentsReport();
          break;
        case 'works':
          reportTitle = 'Rapport des travaux';
          reportContent = await _generateWorksReport();
          break;
        case 'performance':
          reportTitle = 'Rapport de performance';
          reportContent = await _generatePerformanceReport();
          break;
      }

      Navigator.pop(context);
      _showReportDialog(reportTitle, reportContent);

    } catch (e) {
      Navigator.pop(context);
      _showError('Erreur lors de la génération du rapport: $e');
    }
  }

  Future<String> _generateFinancialReport() async {
    final now = DateTime.now();
    final report = StringBuffer();

    report.writeln('=== RAPPORT FINANCIER  ===\n');
    report.writeln('Date: ${now.day}/${now.month}/${now.year}');
    report.writeln('Période: ${now.year}\n');
    report.writeln('--- SYNTHÈSE ---');
    report.writeln('Total des charges: ${_safeFormat(_totalDue)} DT');
    report.writeln('Total payé : ${_safeFormat(_totalPaid)} DT');
    report.writeln('Reste à payer: ${_safeFormat(_totalRestant)} DT');
    report.writeln('Taux de recouvrement: ${_safeFormat(_recoveryRate, decimals: 1)}%');
    report.writeln('\n--- PAIEMENTS MENSUELS  ---');

    const months = ['Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'];
    for (int i = 0; i < _monthlyPayments.length; i++) {
      if (_monthlyPayments[i] > 0 || _monthlyDue[i] > 0) {
        report.writeln('${months[i]}: ${_safeFormat(_monthlyPayments[i])} DT payé / ${_safeFormat(_monthlyDue[i])} DT dû');
      }
    }

    report.writeln('\n--- STATISTIQUES ---');
    report.writeln('Paiements en attente: $_pendingPayments');
    report.writeln('Paiements en retard: $_latePaymentsCount');
    report.writeln('Taux de croissance: ${_yearlyGrowth >= 0 ? "+" : ""}${_safeFormat(_yearlyGrowth, decimals: 1)}%');
    report.writeln('\n--- TOP CONTRIBUTEURS ---');

    for (int i = 0; i < _topContributors.length; i++) {
      final contributor = _topContributors[i];
      final total = contributor['total'] as double;
      final numero = contributor['numero'] as String;
      report.writeln('${i + 1}. Appartement $numero: ${_safeFormat(total)} DT');
    }

    return report.toString();
  }

  Future<String> _generateResidentsReport() async {
    final users = await _firestoreService.getAllUsers();
    final report = StringBuffer();

    report.writeln('=== RAPPORT DES RÉSIDENTS ===\n');
    report.writeln('Date: ${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}');
    report.writeln('Total résidents: ${users.length}\n');
    report.writeln('--- LISTE DES RÉSIDENTS ---');

    int coproprietaires = 0;
    int locataires = 0;

    for (var user in users) {
      final role = user.selectedRole;
      if (role == 'COPROPRIETAIRE') coproprietaires++;
      if (role == 'LOCATAIRE') locataires++;
      report.writeln('- ${user.fullName ?? 'N/A'} (${user.email}) - Rôle: ${_getRoleDisplayName(role)} - Appartement: ${user.apartmentNumber ?? 'N/A'}');
    }

    report.writeln('\n--- STATISTIQUES ---');
    report.writeln('Copropriétaires: $coproprietaires');
    report.writeln('Locataires: $locataires');
    report.writeln('Administrateurs: ${users.length - coproprietaires - locataires}');

    return report.toString();
  }

  Future<String> _generateWorksReport() async {
    final worksSnapshot = await FirebaseFirestore.instance.collection('travaux').get();
    final report = StringBuffer();

    report.writeln('=== RAPPORT DES TRAVAUX ===\n');
    report.writeln('Date: ${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}');
    report.writeln('Total travaux: ${worksSnapshot.docs.length}\n');

    int enCours = 0;
    int termines = 0;
    int planifies = 0;

    report.writeln('--- LISTE DES TRAVAUX ---');
    for (var doc in worksSnapshot.docs) {
      final data = doc.data();
      final status = data['status']?.toString() ?? 'planifié';
      final titre = data['titre']?.toString() ?? 'Sans titre';
      final cout = _parseDouble(data['cout']) ?? 0.0;

      if (status == 'en_cours') enCours++;
      else if (status == 'terminé') termines++;
      else planifies++;

      report.writeln('- $titre: $status ${cout > 0 ? "(Coût: ${_safeFormat(cout)} DT)" : ""}');
    }

    report.writeln('\n--- STATISTIQUES ---');
    report.writeln('En cours: $enCours');
    report.writeln('Terminés: $termines');
    report.writeln('Planifiés: $planifies');

    return report.toString();
  }

  Future<String> _generatePerformanceReport() async {
    final report = StringBuffer();

    report.writeln('=== RAPPORT DE PERFORMANCE ===\n');
    report.writeln('Date: ${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}\n');
    report.writeln('--- INDICATEURS CLÉS ---');
    report.writeln('Taux de recouvrement: ${_safeFormat(_recoveryRate, decimals: 1)}%');
    report.writeln('Croissance annuelle: ${_yearlyGrowth >= 0 ? "+" : ""}${_safeFormat(_yearlyGrowth, decimals: 1)}%');
    report.writeln('Évolution semestrielle: ${_monthlyEvolution >= 0 ? "+" : ""}${_safeFormat(_monthlyEvolution, decimals: 1)}%');
    report.writeln('\n--- TOP PERFORMANCES  ---');

    int bestIndex = 0;
    for (int i = 1; i < _monthlyPayments.length; i++) {
      if (_monthlyPayments[i] > _monthlyPayments[bestIndex]) bestIndex = i;
    }
    const months = ['Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'];
    report.writeln('Meilleur mois: ${months[bestIndex]} (${_safeFormat(_monthlyPayments[bestIndex])} DT)');

    int worstIndex = 0;
    for (int i = 1; i < _monthlyPayments.length; i++) {
      if (_monthlyPayments[i] < _monthlyPayments[worstIndex]) worstIndex = i;
    }
    report.writeln('Pire mois: ${months[worstIndex]} (${_safeFormat(_monthlyPayments[worstIndex])} DT)');

    report.writeln('\n--- RECOMMANDATIONS ---');
    if (_recoveryRate < 50) {
      report.writeln('⚠️ Taux de recouvrement bas - Intensifier les relances');
    } else if (_recoveryRate < 80) {
      report.writeln('📊 Taux de recouvrement moyen - Amélioration possible');
    } else {
      report.writeln('✅ Excellent taux de recouvrement - Continuer ainsi');
    }

    if (_latePaymentsCount > 0) {
      report.writeln('🔴 $_latePaymentsCount paiement(s) en retard - Action requise');
    }

    return report.toString();
  }

  void _showReportDialog(String title, String content) {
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
          constraints: const BoxConstraints(maxHeight: 500),
          child: SingleChildScrollView(
            child: Text(content, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
          ),
        ),
        actions: [
          // Bouton Imprimer seulement (pas de Copier)
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context); // Fermer le dialogue
              _printReport(content, title);
            },
            icon: const Icon(Icons.print, size: 18),
            label: const Text('Imprimer'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryDark,
              foregroundColor: Colors.white,
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, size: 18),
            label: const Text('Fermer'),
          ),
        ],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }

// Méthode d'impression simple
  Future<void> _printReport(String content, String title) async {
    try {
      // Pour l'impression native (imprimante système)
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async {
          final pdf = pw.Document();

          pdf.addPage(
            pw.Page(
              pageFormat: PdfPageFormat.a4,
              margin: const pw.EdgeInsets.all(40),
              build: (context) => pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    title,
                    style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.SizedBox(height: 10),
                  pw.Text(
                    'Généré le ${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year} à ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
                    style: pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
                  ),
                  pw.Divider(),
                  pw.SizedBox(height: 20),
                  pw.Text(
                    content,
                    style: pw.TextStyle(fontSize: 10),
                  ),
                  pw.SizedBox(height: 30),
                  pw.Text(
                    'SyndiPRO - Application de gestion de copropriété',
                    style: pw.TextStyle(fontSize: 8, color: PdfColors.grey500),
                    textAlign: pw.TextAlign.center,
                  ),
                ],
              ),
            ),
          );

          return pdf.save();
        },
        name: title,
      );
    } catch (e) {
      _showError('Erreur lors de l\'impression: $e');
    }
  }
  // ==================== EXPORTATION DE DONNÉES ====================




  Future<String?> _selectExportFormat() async {
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Choisir le format', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.table_chart, color: Colors.green),
              title: const Text('CSV'),
              subtitle: const Text('Compatible Excel'),
              onTap: () => Navigator.pop(context, 'csv'),
            ),
            ListTile(
              leading: const Icon(Icons.code, color: Colors.blue),
              title: const Text('JSON'),
              subtitle: const Text('Format développement'),
              onTap: () => Navigator.pop(context, 'json'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportData(String type, String format) async {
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
                Text('Exportation en cours...'),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      await Future.delayed(const Duration(seconds: 2));

      String exportContent = '';
      String fileName = '';

      switch (type) {
        case 'users':
          exportContent = await _exportUsers(format);
          fileName = 'export_utilisateurs_${DateTime.now().millisecondsSinceEpoch}';
          break;
        case 'payments':
          exportContent = await _exportPayments(format);
          fileName = 'export_paiements_${DateTime.now().millisecondsSinceEpoch}';
          break;
        case 'dettes':
          exportContent = await _exportDettes(format);
          fileName = 'export_dettes_${DateTime.now().millisecondsSinceEpoch}';
          break;
        case 'works':
          exportContent = await _exportWorks(format);
          fileName = 'export_travaux_${DateTime.now().millisecondsSinceEpoch}';
          break;
        case 'all':
          exportContent = await _exportAllData(format);
          fileName = 'export_complet_${DateTime.now().millisecondsSinceEpoch}';
          break;
        default:
          exportContent = '';
          fileName = 'export_${DateTime.now().millisecondsSinceEpoch}';
      }

      Navigator.pop(context);
      _showExportResult(fileName, format, exportContent);

    } catch (e) {
      Navigator.pop(context);
      _showError('Erreur lors de l\'exportation: $e');
    }
  }

  Future<String> _exportUsers(String format) async {
    final users = await _firestoreService.getAllUsers();

    if (format == 'csv') {
      String csv = 'Nom,Email,Rôle,Résidence,Bâtiment,Appartement\n';
      for (var user in users) {
        csv += '"${user.fullName ?? ''}","${user.email}","${_getRoleDisplayName(user.selectedRole)}","${user.residence}","${user.building ?? ''}","${user.apartmentNumber ?? ''}"\n';
      }
      return csv;
    } else if (format == 'json') {
      final List<Map<String, dynamic>> jsonList = [];
      for (var user in users) {
        jsonList.add({
          'nom': user.fullName,
          'email': user.email,
          'role': user.selectedRole,
          'residence': user.residence,
          'batiment': user.building,
          'appartement': user.apartmentNumber,
        });
      }
      return jsonEncode(jsonList);
    }

    return 'Format non supporté';
  }

  Future<String> _exportPayments(String format) async {
    final paymentsSnapshot = await FirebaseFirestore.instance.collection('paiements').get();

    if (format == 'csv') {
      String csv = 'Référence,Montant,Date,Statut,Appartement,Copropriétaire\n';
      for (var doc in paymentsSnapshot.docs) {
        final data = doc.data();
        csv += '"${data['reference']}","${data['montant']}","${data['datePaiement']?.toDate()}","${data['status']}","${data['appartementId']}","${data['coproprietaireNom']}"\n';
      }
      return csv;
    } else if (format == 'json') {
      final List<Map<String, dynamic>> jsonList = [];
      for (var doc in paymentsSnapshot.docs) {
        final data = doc.data();
        jsonList.add({
          'reference': data['reference'],
          'montant': data['montant'],
          'date': data['datePaiement']?.toDate().toString(),
          'statut': data['status'],
          'appartementId': data['appartementId'],
          'coproprietaire': data['coproprietaireNom'],
        });
      }
      return jsonEncode(jsonList);
    }

    return 'Format non supporté';
  }

  Future<String> _exportDettes(String format) async {
    final dettesSnapshot = await FirebaseFirestore.instance.collection('dettes').get();

    if (format == 'csv') {
      String csv = 'Mois,Année,Montant,Statut,Copropriétaire,Appartement\n';
      for (var doc in dettesSnapshot.docs) {
        final data = doc.data();
        csv += '"${data['mois']}/${data['annee']}","${data['montantOriginal']}","${data['statut']}","${data['coproprietaireNom']}","${data['appartementId']}"\n';
      }
      return csv;
    } else if (format == 'json') {
      final List<Map<String, dynamic>> jsonList = [];
      for (var doc in dettesSnapshot.docs) {
        final data = doc.data();
        jsonList.add({
          'mois': data['mois'],
          'annee': data['annee'],
          'montant': data['montantOriginal'],
          'statut': data['statut'],
          'coproprietaire': data['coproprietaireNom'],
          'appartementId': data['appartementId'],
        });
      }
      return jsonEncode(jsonList);
    }

    return 'Format non supporté';
  }

  Future<String> _exportWorks(String format) async {
    final worksSnapshot = await FirebaseFirestore.instance.collection('travaux').get();

    if (format == 'csv') {
      String csv = 'Titre,Description,Statut,Date début,Date fin,Coût\n';
      for (var doc in worksSnapshot.docs) {
        final data = doc.data();
        csv += '"${data['titre']}","${data['description']}","${data['status']}","${data['dateDebut']}","${data['dateFin']}","${data['cout']}"\n';
      }
      return csv;
    } else if (format == 'json') {
      final List<Map<String, dynamic>> jsonList = [];
      for (var doc in worksSnapshot.docs) {
        final data = doc.data();
        jsonList.add({
          'titre': data['titre'],
          'description': data['description'],
          'statut': data['status'],
          'dateDebut': data['dateDebut']?.toString(),
          'dateFin': data['dateFin']?.toString(),
          'cout': data['cout'],
        });
      }
      return jsonEncode(jsonList);
    }

    return 'Format non supporté';
  }

  Future<String> _exportAllData(String format) async {
    final users = await _exportUsers(format);
    final payments = await _exportPayments(format);
    final dettes = await _exportDettes(format);
    final works = await _exportWorks(format);

    if (format == 'csv') {
      return '=== UTILISATEURS ===\n$users\n\n=== PAIEMENTS ===\n$payments\n\n=== DETTES ===\n$dettes\n\n=== TRAVAUX ===\n$works';
    } else if (format == 'json') {
      return jsonEncode({
        'utilisateurs': jsonDecode(users),
        'paiements': jsonDecode(payments),
        'dettes': jsonDecode(dettes),
        'travaux': jsonDecode(works),
      });
    }

    return 'Format non supporté';
  }

  void _showExportResult(String fileName, String format, String content) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.green),
            const SizedBox(width: 8),
            const Text('Exportation réussie', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Fichier: $fileName.$format'),
            const SizedBox(height: 8),
            Text('Taille: ${content.length} caractères'),
            const SizedBox(height: 8),
            const Text('Les données sont prêtes à être utilisées.'),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => _copyToClipboard(content),
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Copier'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.done, size: 18),
            label: const Text('OK'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryDark),
          ),
        ],
      ),
    );
  }

  // ==================== ENVOI DE RAPPEL ====================

  void _showSendReminderDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('📧 Envoyer un rappel', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.warning, color: Colors.orange),
              title: const Text('Rappel de paiement'),
              subtitle: const Text('Aux copropriétaires ayant des impayés'),
              onTap: () => _sendReminder('payment'),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.build, color: Colors.blue),
              title: const Text('Rappel de travaux'),
              subtitle: const Text('Aux résidents concernés par des travaux'),
              onTap: () => _sendReminder('works'),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.people, color: Colors.green),
              title: const Text('Information générale'),
              subtitle: const Text('À tous les résidents'),
              onTap: () => _sendReminder('general'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        ],
      ),
    );
  }

  void _sendReminder(String type) async {
    Navigator.pop(context);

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
                Text('Envoi des rappels en cours...'),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      await Future.delayed(const Duration(seconds: 2));
      Navigator.pop(context);

      String message = '';
      switch (type) {
        case 'payment':
          message = 'Rappels de paiement envoyés avec succès aux $_pendingPayments copropriétaires concernés.';
          break;
        case 'works':
          message = 'Rappels de travaux envoyés aux résidents concernés.';
          break;
        case 'general':
          message = 'Information générale envoyée à tous les résidents.';
          break;
      }

      _showSuccess(message);
    } catch (e) {
      Navigator.pop(context);
      _showError('Erreur lors de l\'envoi: $e');
    }
  }

  // ==================== IMPRESSION ====================

  void _showPrintOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🖨️ Impression', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            ListTile(
              leading: const Icon(Icons.receipt, color: Colors.blue),
              title: const Text('Imprimer le dashboard'),
              onTap: () {
                Navigator.pop(context);
                _printDashboard();
              },
            ),
            ListTile(
              leading: const Icon(Icons.attach_money, color: Colors.green),
              title: const Text('Imprimer le rapport financier '),
              onTap: () {
                Navigator.pop(context);
                _printFinancialReport();
              },
            ),
            ListTile(
              leading: const Icon(Icons.people, color: Colors.orange),
              title: const Text('Imprimer la liste des résidents'),
              onTap: () {
                Navigator.pop(context);
                _printResidentsList();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _printDashboard() {
    _showSuccess('Impression du dashboard lancée');
  }

  void _printFinancialReport() {
    _showSuccess('Impression du rapport financier lancée');
  }

  void _printResidentsList() {
    _showSuccess('Impression de la liste des résidents lancée');
  }

  // ==================== UTILITAIRES ====================

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    _showSuccess('Copié dans le presse-papier');
  }

  // ==================== UI BUILD ====================

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isTablet = screenSize.width > 600;
    final double padding = screenSize.width * 0.04;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: CustomAppBar(title: 'SyndiPRO', centerTitle: true),
        body: const Center(child: CircularProgressIndicator(color: AppColors.primaryDark)),
      );
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      appBar: _buildAppBar(isTablet),
      drawer: !isTablet ? _buildCompactDrawer() : null,
      body: SafeArea(child: isTablet ? _buildTabletLayout(padding) : _buildMobileLayout(padding)),
    );
  }

  PreferredSizeWidget _buildAppBar(bool isTablet) {
    return CustomAppBar(
      title: _selectedIndex < _pageTitles.length ? _pageTitles[_selectedIndex] : 'SyndiPRO',
      centerTitle: true,
      leading: !isTablet ? IconButton(icon: const Icon(Icons.menu, color: Colors.white), onPressed: () => _scaffoldKey.currentState?.openDrawer()) : null,
      actions: [
        Stack(
          children: [
            IconButton(icon: const Icon(Icons.notifications_outlined, color: Colors.white), onPressed: _showNotificationMenu),
            if (_unreadNotifications > 0)
              Positioned(
                right: 8,
                top: 8,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(color: AppColors.error, shape: BoxShape.circle),
                  constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
                  child: Text(_unreadNotifications > 9 ? '9+' : '$_unreadNotifications',
                      style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                ),
              ),
          ],
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildCompactDrawer() {
    return Drawer(
      child: Container(
        width: 260,
        color: Colors.white,
        child: Column(
          children: [
            _buildDrawerHeader(),
            _buildRoleSwitchWidget(),
            const Divider(),
            Expanded(child: _buildDrawerMenu()),
            _buildDrawerFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 40, 16, 16),
      decoration: const BoxDecoration(gradient: _primaryGradient),
      child: Row(
        children: [
          _buildAvatar(42),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_userName, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(_userEmail, style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 10), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar(double size) {
    if (_userPhotoUrl != null && _userPhotoUrl!.isNotEmpty) {
      return Container(
        width: size, height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5)),
        child: ClipOval(child: Image.network(_userPhotoUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _buildInitialsAvatar(size))),
      );
    }
    return _buildInitialsAvatar(size);
  }

  Widget _buildInitialsAvatar(double size) {
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5)),
      child: Center(child: Text(_userName.isNotEmpty ? _userName[0].toUpperCase() : 'A',
          style: const TextStyle(color: AppColors.primaryDark, fontSize: 16, fontWeight: FontWeight.bold))),
    );
  }

  Widget _buildRoleSwitchWidget() {
    if (_availableRoles.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [_getRoleColor(_currentRole ?? _availableRoles.first), _getRoleColor(_currentRole ?? _availableRoles.first).withOpacity(0.7)]),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_getRoleIcon(_currentRole ?? _availableRoles.first), color: Colors.white, size: 16),
              const SizedBox(width: 6),
              Expanded(child: Text('Rôle actuel', style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w500))),
              if (_isSwitchingRole) const SizedBox(height: 12, width: 12, child: CircularProgressIndicator(strokeWidth: 1.5, color: Colors.white)),
            ],
          ),
          const SizedBox(height: 3),
          Text(_getRoleDisplayName(_currentRole ?? _availableRoles.first), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          InkWell(
            onTap: _isSwitchingRole ? null : _showRoleSelectionDialog,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(6)),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.swap_horiz, color: Colors.white, size: 12),
                  SizedBox(width: 6),
                  Flexible(child: Text('Changer de rôle', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500))),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerMenu() {
    final menuItems = [
      ('Dashboard', Icons.dashboard_outlined, Icons.dashboard, 0),
      ('Utilisateurs', Icons.people_outlined, Icons.people, 1),
      ('Résidences', Icons.apartment_outlined, Icons.apartment, 2),
      ('Bâtiments', Icons.apartment_outlined, Icons.apartment, 3),
      ('Appartements', Icons.apartment_outlined, Icons.apartment, 4),
      ('Parkings', Icons.local_parking_outlined, Icons.local_parking, 5),
      ('Paiements', Icons.payment_outlined, Icons.payment, 6),
      ('Travaux', Icons.build_outlined, Icons.build, 7),
      ('Documents', Icons.description_outlined, Icons.description, 8),
      ('Paramètres', Icons.settings_outlined, Icons.settings, 9),
      ('Notifications', Icons.notifications_outlined, Icons.notifications, 10),
    ];
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 4),
      children: [
        ...menuItems.map((item) => _buildDrawerMenuItem(item.$1, item.$2, item.$3, item.$4)),
        const SizedBox(height: 12),
        _buildDrawerSupportItem(Icons.help_outline, 'Centre d\'aide'),
        _buildDrawerSupportItem(Icons.info_outline, 'À propos'),
        const SizedBox(height: 12),
        _buildDrawerLogoutItem(),
      ],
    );
  }

  Widget _buildDrawerMenuItem(String label, IconData icon, IconData activeIcon, int index) {
    final isSelected = _selectedIndex == index;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: isSelected ? AppColors.primaryDark.withOpacity(0.08) : null, borderRadius: BorderRadius.circular(8)),
      child: ListTile(
        dense: true,
        visualDensity: const VisualDensity(horizontal: 0, vertical: -2),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        leading: Icon(isSelected ? activeIcon : icon, color: isSelected ? AppColors.primaryDark : AppColors.textSecondary, size: 18),
        title: Text(label, style: TextStyle(color: isSelected ? AppColors.primaryDark : AppColors.textPrimary,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal, fontSize: 12)),
        onTap: () {
          Navigator.pop(context);
          setState(() => _selectedIndex = index);
        },
      ),
    );
  }

  Widget _buildDrawerSupportItem(IconData icon, String label) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: ListTile(
        dense: true,
        leading: Icon(icon, color: AppColors.textSecondary, size: 18),
        title: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textPrimary)),
        trailing: Icon(Icons.arrow_forward_ios, size: 12, color: AppColors.textSecondary.withOpacity(0.5)),
        onTap: () => Navigator.pop(context),
      ),
    );
  }

  Widget _buildDrawerLogoutItem() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: ListTile(
        dense: true,
        leading: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(color: AppColors.error.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
          child: const Icon(Icons.logout, color: AppColors.error, size: 16),
        ),
        title: const Text('Déconnexion', style: TextStyle(color: AppColors.error, fontSize: 12, fontWeight: FontWeight.w500)),
        onTap: () {
          Navigator.pop(context);
          _showLogoutDialog();
        },
      ),
    );
  }

  Widget _buildDrawerFooter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.divider.withOpacity(0.3)))),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('Version 2.0', style: TextStyle(color: AppColors.textSecondary.withOpacity(0.5), fontSize: 9)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(color: AppColors.success.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: const Text('PROD', style: TextStyle(color: AppColors.success, fontSize: 7, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // ==================== DASHBOARD PRINCIPAL ====================

  Widget _buildDashboard(double padding, Size screenSize) {
    final bool isSmallScreen = screenSize.width < 380;

    return SingleChildScrollView(
      controller: _scrollController,
      padding: EdgeInsets.all(padding),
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
            _buildFinancialOverviewSection(screenSize),
            const SizedBox(height: 8),
            _buildQuickActionsCard(screenSize),
          ],
        ),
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



  Widget _buildFinancialOverviewSection(Size screenSize) {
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
          decoration: BoxDecoration(gradient: _primaryGradient, borderRadius: BorderRadius.circular(18),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 12, offset: const Offset(0, 4))]),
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
                        Text('${_safeFormat(_recoveryRate, decimals: 1)}%',
                            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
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
                      Expanded(
                        child: Text('Progression du recouvrement',
                            style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 10),
                            overflow: TextOverflow.ellipsis),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text('${_safeFormat(_totalPaid)} / ${_safeFormat(_totalDue)} DT',
                            style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 10, fontWeight: FontWeight.w500),
                            overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: _recoveryRate / 100,
                      backgroundColor: Colors.white.withOpacity(0.2),
                      color: Colors.green[400],
                      minHeight: 6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.access_time, size: 10, color: Colors.white70),
                            const SizedBox(width: 4),
                            Text('En attente: $_pendingPayments',
                                style: const TextStyle(color: Colors.white70, fontSize: 10)),
                          ],
                        ),
                      ),
                      if (_latePaymentsCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: Colors.red.withOpacity(0.3), borderRadius: BorderRadius.circular(12)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.warning, size: 10, color: Colors.white),
                              const SizedBox(width: 4),
                              Text('Retard: $_latePaymentsCount',
                                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500)),
                            ],
                          ),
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
              Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(color: color.withOpacity(0.2), borderRadius: BorderRadius.circular(6)),
                  child: Icon(icon, color: color, size: 11)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(title,
                    style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 9),
                    overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(value,
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(subtitle,
              style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 8),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _buildTabletLayout(double padding) {
    return Row(
      children: [
        Container(
          width: 240,
          margin: EdgeInsets.all(padding),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 16, offset: const Offset(0, 4))]),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(gradient: _primaryGradient, borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
                child: Column(
                  children: [
                    _buildAvatar(44),
                    const SizedBox(height: 10),
                    Text(_userName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                      child: Text(_getRoleDisplayName(_userRole), style: const TextStyle(color: Colors.white, fontSize: 9)),
                    ),
                  ],
                ),
              ),
              _buildRoleSwitchWidget(),
              const Divider(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  children: [
                    _buildSidebarItem(Icons.dashboard_outlined, Icons.dashboard, 'Dashboard', 0),
                    _buildSidebarItem(Icons.people_outline, Icons.people, 'Utilisateurs', 1),
                    _buildSidebarItem(Icons.apartment_outlined, Icons.apartment, 'Résidences', 2),
                    _buildSidebarItem(Icons.apartment_outlined, Icons.apartment, 'Bâtiments', 3),
                    _buildSidebarItem(Icons.apartment_outlined, Icons.apartment, 'Appartements', 4),
                    _buildSidebarItem(Icons.local_parking_outlined, Icons.local_parking, 'Parkings', 5),
                    _buildSidebarItem(Icons.payment_outlined, Icons.payment, 'Paiements', 6),
                    _buildSidebarItem(Icons.build_outlined, Icons.build, 'Travaux', 7),
                    _buildSidebarItem(Icons.description_outlined, Icons.description, 'Documents', 8),
                    _buildSidebarItem(Icons.settings_outlined, Icons.settings, 'Paramètres', 9),
                    _buildSidebarItem(Icons.notifications_outlined, Icons.notifications, 'Notifications', 10),
                    const Divider(),
                    _buildSidebarItem(Icons.help_outline, Icons.help, 'Centre d\'aide', 11),
                    _buildSidebarItem(Icons.info_outline, Icons.info, 'À propos', 12),
                    const SizedBox(height: 6),
                    _buildSidebarItem(Icons.logout, Icons.logout, 'Déconnexion', 13, isLogout: true),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: _buildContent(padding)),
      ],
    );
  }

  Widget _buildSidebarItem(IconData iconOutlined, IconData iconFilled, String title, int index, {bool isLogout = false}) {
    final isSelected = _selectedIndex == index && !isLogout;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: isSelected ? AppColors.primaryDark.withOpacity(0.08) : Colors.transparent, borderRadius: BorderRadius.circular(8)),
      child: ListTile(
        dense: true,
        visualDensity: const VisualDensity(horizontal: 0, vertical: -2),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        leading: Icon(isSelected ? iconFilled : iconOutlined,
            color: isLogout ? AppColors.error : (isSelected ? AppColors.primaryDark : AppColors.textSecondary), size: 18),
        title: Text(title,
            style: TextStyle(color: isLogout ? AppColors.error : (isSelected ? AppColors.primaryDark : AppColors.textPrimary),
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal, fontSize: 12)),
        onTap: () {
          if (isLogout) _showLogoutDialog();
          else setState(() => _selectedIndex = index);
        },
      ),
    );
  }

  Widget _buildMobileLayout(double padding) => _buildContent(padding);

  Widget _buildContent(double padding) {
    final screenSize = MediaQuery.of(context).size;
    switch (_selectedIndex) {
      case 0: return _buildDashboard(padding, screenSize);
      case 1: return const UsersPage();
      case 2: return const ResidencesPage();
      case 3: return const BatimentsPage();
      case 4: return const AppartementsPage();
      case 5: return const ParkingsPage();
      case 6: return const PaiementsPage();
      case 7: return const WorksPage();
      case 8: return const Center(child: Text('Documents'));
      case 9: return const SettingsPage();
      case 10: return const Center(child: Text('Notifications'));
      default: return _buildDashboard(padding, screenSize);
    }
  }

  void _showRoleSelectionDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Changer de rôle', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _availableRoles.length,
                  itemBuilder: (context, index) {
                    final role = _availableRoles[index];
                    final isSelected = _currentRole == role;
                    final roleColor = _getRoleColor(role);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          Navigator.pop(context);
                          _switchRole(role);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isSelected ? roleColor.withOpacity(0.1) : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: isSelected ? roleColor : Colors.grey.withOpacity(0.2), width: isSelected ? 1.5 : 1),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(color: roleColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                                child: Icon(_getRoleIcon(role), color: roleColor, size: 18),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(_getRoleDisplayName(role),
                                        style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                            color: isSelected ? roleColor : null, fontSize: 13)),
                                    const SizedBox(height: 2),
                                    Text(_getRoleDescription(role),
                                        style: TextStyle(fontSize: 10, color: Colors.grey[600]), maxLines: 2, overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              ),
                              if (isSelected) Icon(Icons.check_circle, color: roleColor, size: 18),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler'))],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  void _showNotificationMenu() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(child: Container(width: 40, height: 3, decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text('🔔 Notifications', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const Spacer(),
                if (_unreadNotifications > 0) TextButton(onPressed: () => Navigator.pop(context), child: const Text('Tout marquer comme lu', style: TextStyle(fontSize: 12))),
              ],
            ),
            const Divider(),
            if (_unreadNotifications == 0)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Column(children: [
                  Icon(Icons.notifications_none_outlined, size: 48, color: Colors.grey),
                  const SizedBox(height: 12),
                  Text('Aucune notification', style: TextStyle(fontSize: 14, color: Colors.grey))
                ]),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                itemCount: 3,
                itemBuilder: (_, __) => const ListTile(
                  leading: CircleAvatar(radius: 16, child: Icon(Icons.notifications, size: 14, color: Colors.white)),
                  title: Text('Nouvelle notification', style: TextStyle(fontSize: 13)),
                  subtitle: Text('Il y a 5 minutes', style: TextStyle(fontSize: 11)),
                  trailing: Icon(Icons.more_vert, size: 16),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showLogoutDialog() {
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
              if (mounted) Navigator.pushReplacementNamed(context, '/login');
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            child: const Text('Déconnexion', style: TextStyle(fontSize: 13)),
          ),
        ],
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
        if (i == 0) {
          pathPayment.moveTo(x, y);
        } else {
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
        if (i == 0) {
          pathDue.moveTo(x, y);
        } else {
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
            final textPainter = TextPainter(
              text: TextSpan(text: '${_safeFormat(payments[i], decimals: 0)}', style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Colors.green)),
              textDirection: TextDirection.ltr,
            );
            textPainter.layout();
            textPainter.paint(canvas, Offset(x - textPainter.width / 2, y - 18));
          }
        }
        if (mode == 1 || mode == 2) {
          final y = chartHeight - (dues[i] / maxValue) * chartHeight;
          if (dues[i] > 0) {
            final textPainter = TextPainter(
              text: TextSpan(text: '${_safeFormat(dues[i], decimals: 0)}', style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Colors.orange)),
              textDirection: TextDirection.ltr,
            );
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
    return oldDelegate.payments != payments ||
        oldDelegate.dues != dues ||
        oldDelegate.mode != mode ||
        oldDelegate.animationValue != animationValue;
  }
}

class _DonutChartPainter extends CustomPainter {
  final double paidPercentage;
  final double remainingPercentage;
  final double advancePercentage;

  _DonutChartPainter({
    required this.paidPercentage,
    required this.remainingPercentage,
    required this.advancePercentage,
  });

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