import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/auth_service.dart';
import '../../../data/repositories/firestore_service.dart';
import '../../../shared/widgets/custom_app_bar.dart';
import '../../../shared/widgets/app_drawer.dart';
import 'admin_dashboard_page.dart';

class CoproDashboardPage extends StatefulWidget {
  const CoproDashboardPage({super.key});

  @override
  State<CoproDashboardPage> createState() => _CoproDashboardPageState();
}

class _CoproDashboardPageState extends State<CoproDashboardPage> with SingleTickerProviderStateMixin {
  final _authService = AuthService();
  final _firestoreService = FirestoreService();
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  // Contrôle de l'état du widget
  bool _isMounted = false;

  String _userName = 'Utilisateur';
  String _userEmail = '';
  String _userRole = 'Copropriétaire';
  String? _userPhotoUrl;

  // Gestion des appartements multiples
  List<Map<String, dynamic>> _userAppartements = [];
  String _selectedAppartementId = '';
  String _selectedAppartementNumero = '';
  int _selectedAppartementIndex = 0;

  int _selectedIndex = 0;
  bool _isLoading = true;

  // Données personnelles de l'utilisateur
  double _myTotalPaid = 0.0;
  double _myTotalDue = 0.0;
  double _myTotalAdvance = 0.0;
  double _myTotalRestant = 0.0;
  double _myRecoveryRate = 0.0;
  int _myLatePaymentsCount = 0;
  int _myPendingPayments = 0;

  // Données pour les graphiques mensuels
  List<double> _monthlyPayments = List.filled(12, 0.0);
  List<double> _monthlyDue = List.filled(12, 0.0);
  double _monthlyEvolution = 0.0;
  double _yearlyGrowth = 0.0;
  int _selectedChartIndex = 0;

  int _unreadNotifications = 0;

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ScrollController _scrollController = ScrollController();
  bool _isScrolled = false;

  static const List<String> adminRoles = ['ADMIN', 'PRESIDENT', 'TRESORIER', 'SECRETAIRE_GENERAL'];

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
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    );
    _animationController.forward();
    _loadData();
    _setupScrollListener();
  }

  void _setupScrollListener() {
    _scrollController.addListener(() {
      if (_isMounted) {
        if (_scrollController.offset > 10 && !_isScrolled) {
          setState(() => _isScrolled = true);
        } else if (_scrollController.offset <= 10 && _isScrolled) {
          setState(() => _isScrolled = false);
        }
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

  String _safeFormat(double? value, {int decimals = 2}) {
    if (value == null || value.isNaN || value.isInfinite) {
      return '0.${'0' * decimals}';
    }
    return value.toStringAsFixed(decimals);
  }

  Future<List<Map<String, dynamic>>> _getUserAppartements() async {
    try {
      final user = _authService.currentUser;
      if (user == null) return [];

      final List<Map<String, dynamic>> appartements = [];
      Set<String> uniqueAppartementIds = {};

      final userAppartementsSnapshot = await FirebaseFirestore.instance
          .collection('user_appartements')
          .where('userId', isEqualTo: user.uid)
          .where('actif', isEqualTo: true)
          .get();

      for (var doc in userAppartementsSnapshot.docs) {
        final data = doc.data();
        final aptId = data['appartementId'];
        if (aptId != null && aptId.toString().isNotEmpty) {
          uniqueAppartementIds.add(aptId.toString());
        }
      }

      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (userDoc.exists) {
        final userData = userDoc.data()!;
        if (userData['appartementId'] != null && userData['appartementId'].toString().isNotEmpty) {
          uniqueAppartementIds.add(userData['appartementId']);
        }
        if (userData['appartementIds'] != null && userData['appartementIds'] is List) {
          for (var id in userData['appartementIds']) {
            if (id != null && id.toString().isNotEmpty) {
              uniqueAppartementIds.add(id.toString());
            }
          }
        }
      }

      for (String aptId in uniqueAppartementIds) {
        final appartementDoc = await FirebaseFirestore.instance
            .collection('appartements')
            .doc(aptId)
            .get();

        if (appartementDoc.exists) {
          final aptData = appartementDoc.data()!;

          // Récupérer l'occupant
          String occupantNom = 'Non assigné';
          String occupantEmail = '';
          String roleOccupation = 'VACANT';

          final occupantSnapshot = await FirebaseFirestore.instance
              .collection('user_appartements')
              .where('appartementId', isEqualTo: aptId)
              .where('actif', isEqualTo: true)
              .limit(1)
              .get();

          if (occupantSnapshot.docs.isNotEmpty) {
            final occupantData = occupantSnapshot.docs.first.data();
            roleOccupation = occupantData['roleOccupation'] ?? 'OCCUPANT';
            occupantNom = occupantData['userName'] ?? occupantData['userFullName'] ?? 'Inconnu';
            occupantEmail = occupantData['userEmail'] ?? '';
          }

          appartements.add({
            'id': aptId,
            'numero': aptData['numero']?.toString() ?? 'N/A',
            'batimentId': aptData['batimentId']?.toString() ?? '',
            'batimentName': aptData['batimentName']?.toString() ?? '',
            'residenceId': aptData['residenceId']?.toString() ?? '',
            'residenceName': aptData['residenceName']?.toString() ?? '',
            'chargeMensuelle': (aptData['chargeMensuelle'] as num?)?.toDouble() ?? 0.0,
            'surface': aptData['surface']?.toString() ?? '',
            'occupantNom': occupantNom,
            'occupantEmail': occupantEmail,
            'roleOccupation': roleOccupation,
          });
        }
      }

      appartements.sort((a, b) => a['numero'].compareTo(b['numero']));
      debugPrint('Appartements trouvés: ${appartements.length}');
      return appartements;
    } catch (e) {
      debugPrint('Erreur récupération appartements: $e');
      return [];
    }
  }

  Future<void> _loadUserFinancialStats({String? appartementId}) async {
    if (!_isMounted) return;

    try {
      final DateTime now = DateTime.now();
      final int currentMonth = now.month;
      final int currentYear = now.year;

      final targetAppartementId = appartementId ?? _selectedAppartementId;
      if (targetAppartementId.isEmpty) return;

      debugPrint('Chargement des stats pour l\'appartement: $targetAppartementId');

      final dettesSnapshot = await FirebaseFirestore.instance
          .collection('dettes')
          .where('appartementId', isEqualTo: targetAppartementId)
          .get();

      final paymentsSnapshot = await FirebaseFirestore.instance
          .collection('paiements')
          .where('appartementId', isEqualTo: targetAppartementId)
          .get();

      double totalDue = 0.0;
      double totalPaid = 0.0;
      double totalRestant = 0.0;
      int pendingCount = 0;
      int lateCount = 0;
      List<double> monthlyPayments = List.filled(12, 0.0);
      List<double> monthlyDue = List.filled(12, 0.0);

      debugPrint('📊 === CHARGEMENT STATS FINANCIÈRES ===');

      // 1. PARCOURIR LES DETTES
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

      // 2. PARCOURIR LES PAIEMENTS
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

      // 3. CALCULS FINAUX
      final totalAdvance = totalPaid > totalDue ? totalPaid - totalDue : 0.0;
      final recoveryRate = totalDue > 0 ? (totalPaid / totalDue) * 100 : 100.0;

      debugPrint('   Total dû (original): ${totalDue.toStringAsFixed(2)} DT');
      debugPrint('   Total payé: ${totalPaid.toStringAsFixed(2)} DT');
      debugPrint('   Total restant (impayé): ${totalRestant.toStringAsFixed(2)} DT');
      debugPrint('   Avance: ${totalAdvance.toStringAsFixed(2)} DT');
      debugPrint('   Taux recouvrement: ${recoveryRate.toStringAsFixed(1)}%');

      // 4. CHARGEMENT DES DONNÉES MENSUELLES
      Map<String, double> monthlyDueMap = {};
      for (int i = 1; i <= 12; i++) monthlyDueMap['${currentYear}_$i'] = 0.0;

      for (var doc in dettesSnapshot.docs) {
        final data = doc.data();
        final annee = _parseInt(data['annee']);
        final mois = _parseInt(data['mois']);
        final montantRestant = _parseDouble(data['montant_restant']) ?? 0.0;
        if (annee == currentYear && mois >= 1 && mois <= 12 && montantRestant > 0) {
          monthlyDueMap['${currentYear}_$mois'] = (monthlyDueMap['${currentYear}_$mois'] ?? 0) + montantRestant;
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

      List<double> monthlyPaymentsList = List.filled(12, 0.0);
      List<double> monthlyDueList = List.filled(12, 0.0);
      for (int i = 1; i <= 12; i++) {
        monthlyPaymentsList[i - 1] = paidByMonth['${currentYear}_$i'] ?? 0.0;
        monthlyDueList[i - 1] = monthlyDueMap['${currentYear}_$i'] ?? 0.0;
      }

      double totalLast6Months = 0, totalPrevious6Months = 0;
      for (int i = 0; i < 6; i++) totalPrevious6Months += monthlyPaymentsList[i];
      for (int i = 6; i < 12; i++) totalLast6Months += monthlyPaymentsList[i];
      double monthlyEvolution = totalPrevious6Months > 0
          ? ((totalLast6Months - totalPrevious6Months) / totalPrevious6Months) * 100
          : (totalLast6Months > 0 ? 100 : 0);

      double currentYearTotal = 0;
      for (int i = 0; i < currentMonth && i < monthlyPaymentsList.length; i++) {
        currentYearTotal += monthlyPaymentsList[i];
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
          _myTotalPaid = totalPaid;
          _myTotalDue = totalDue;
          _myTotalAdvance = totalAdvance;
          _myTotalRestant = totalRestant;
          _myRecoveryRate = recoveryRate;
          _myPendingPayments = pendingCount;
          _myLatePaymentsCount = lateCount;
          _monthlyPayments = monthlyPaymentsList;
          _monthlyDue = monthlyDueList;
          _monthlyEvolution = monthlyEvolution;
          _yearlyGrowth = yearlyGrowth;
        });
      }
    } catch (e) {
      debugPrint('Erreur _loadFinancialStats: $e');
    }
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

  Future<void> _loadData() async {
    if (!_isMounted) return;

    final user = _authService.currentUser;
    if (user == null) return;

    if (_isMounted) {
      final userModel = await _firestoreService.getUser(user.uid);
      if (userModel != null && _isMounted) {
        setState(() {
          _userName = userModel.fullName ?? 'Utilisateur';
          _userEmail = user.email!;
          _userRole = userModel.selectedRole;
          _userPhotoUrl = userModel.photoUrl;
        });
      }
    }

    List<Map<String, dynamic>> appartements = [];
    try {
      appartements = await _getUserAppartements();
    } catch (e) {
      debugPrint('Erreur chargement appartements: $e');
      appartements = [];
    }

    if (_isMounted) {
      setState(() {
        _userAppartements = appartements;
        if (appartements.isNotEmpty) {
          _selectedAppartementId = appartements[0]['id'];
          _selectedAppartementNumero = appartements[0]['numero'];
          _selectedAppartementIndex = 0;
        }
      });
    }

    try {
      final count = await _firestoreService.getUnreadNotificationsCount(user.uid);
      if (_isMounted) {
        setState(() => _unreadNotifications = count);
      }
    } catch (e) {
      debugPrint('Erreur chargement notifications: $e');
    }

    if (_selectedAppartementId.isNotEmpty) {
      await _loadUserFinancialStats();
    }

    if (_isMounted) {
      setState(() => _isLoading = false);
    }
  }

  void _changeAppartement(int index) {
    if (index >= 0 && index < _userAppartements.length) {
      setState(() {
        _selectedAppartementIndex = index;
        _selectedAppartementId = _userAppartements[index]['id'];
        _selectedAppartementNumero = _userAppartements[index]['numero'];
        _isLoading = true;
      });
      _loadUserFinancialStats().then((_) {
        if (_isMounted) {
          setState(() => _isLoading = false);
        }
      });
    }
  }

  void _showAppartementSelector() {
    if (_userAppartements.isEmpty) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Mes appartements',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            ...List.generate(_userAppartements.length, (index) {
              final appartement = _userAppartements[index];
              final isSelected = _selectedAppartementIndex == index;

              final String roleOccupation = appartement['roleOccupation'] ?? 'VACANT';
              final Color occupationColor = roleOccupation == 'LOCATAIRE'
                  ? Colors.orange
                  : (roleOccupation == 'COPROPRIETAIRE_BAILLEUR'
                  ? Colors.green
                  : Colors.grey);

              final String occupationText = roleOccupation == 'LOCATAIRE'
                  ? 'Occupé par un locataire'
                  : (roleOccupation == 'COPROPRIETAIRE_BAILLEUR'
                  ? 'Géré par le propriétaire'
                  : 'Vacant');

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primaryDark.withOpacity(0.05) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? AppColors.primaryDark : Colors.grey[200]!,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.primaryDark : occupationColor.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.apartment,
                      color: isSelected ? Colors.white : occupationColor,
                      size: 24,
                    ),
                  ),
                  title: Text(
                    'Appartement ${appartement['numero']}',
                    style: TextStyle(
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      fontSize: 16,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(
                        'Résidence: ${appartement['residenceName'] ?? 'N/A'}',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: occupationColor.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              roleOccupation == 'LOCATAIRE'
                                  ? Icons.person_outline
                                  : (roleOccupation == 'COPROPRIETAIRE_BAILLEUR'
                                  ? Icons.home
                                  : Icons.business),
                              size: 10,
                              color: occupationColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              occupationText,
                              style: TextStyle(fontSize: 10, color: occupationColor),
                            ),
                          ],
                        ),
                      ),
                      if (appartement['occupantNom'] != null &&
                          appartement['occupantNom'] != 'Non assigné' &&
                          roleOccupation == 'LOCATAIRE')
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Occupant: ${appartement['occupantNom']}',
                            style: TextStyle(fontSize: 10, color: Colors.grey[500]),
                          ),
                        ),
                    ],
                  ),
                  trailing: isSelected
                      ? const Icon(Icons.check_circle, color: AppColors.primaryDark)
                      : null,
                  onTap: () {
                    Navigator.pop(context);
                    _changeAppartement(index);
                  },
                ),
              );
            }),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  // ==================== GRAPHIQUE ====================

  Widget _buildLineChart() {
    final months = ['Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Jun', 'Jul', 'Aoû', 'Sep', 'Oct', 'Nov', 'Déc'];

    bool hasData = false;
    for (int i = 0; i < _monthlyPayments.length; i++) {
      if (_monthlyPayments[i] > 0 || _monthlyDue[i] > 0) {
        hasData = true;
        break;
      }
    }

    if (!hasData) {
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
              Text('Aucune donnée disponible pour le moment', style: TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    double maxValue = 0.0;
    for (int i = 0; i < _monthlyPayments.length; i++) {
      if (_monthlyPayments[i] > maxValue) maxValue = _monthlyPayments[i];
      if (_monthlyDue[i] > maxValue) maxValue = _monthlyDue[i];
    }
    if (maxValue == 0.0) maxValue = 1.0;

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
              Text('📈 Évolution des paiements - $_selectedAppartementNumero',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textPrimary)),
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
            'Évolution des paiements mensuels pour cet appartement (année en cours)',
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
          SizedBox(
            height: chartHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final chartWidth = constraints.maxWidth > 0 ? constraints.maxWidth : 300.0;
                return CustomPaint(
                  painter: _UserLineChartPainter(
                    payments: _monthlyPayments,
                    dues: _monthlyDue,
                    maxValue: maxValue,
                    chartHeight: chartHeight,
                    mode: _selectedChartIndex,
                    width: chartWidth,
                    animationValue: _animationController.value,
                  ),
                  size: Size(chartWidth, chartHeight),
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
                          child: Text('${_safeFormat(paymentValue, decimals: 0)}', style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Colors.green)),
                        ),
                      if ((_selectedChartIndex == 1 || _selectedChartIndex == 2) && dueValue > 0)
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
                _buildStatChip(label: 'Moyenne', value: '${_safeFormat(_getAverage(_monthlyPayments), decimals: 0)} DT', icon: Icons.trending_up, color: Colors.blue),
              ],
            ),
          ),
        ],
      ),
    );
  }

  double _getAverage(List<double> values) {
    if (values.isEmpty) return 0;
    double sum = 0;
    for (var v in values) {
      sum += v;
    }
    return sum / values.length;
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

  // ==================== GÉNÉRATION DE RAPPORT ====================

  void _showGenerateReportDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.description, color: AppColors.primaryDark),
            SizedBox(width: 8),
            Text('Générer un rapport', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.attach_money, color: Colors.green),
              title: const Text('Rapport financier'),
              subtitle: const Text('Détail des paiements et dettes'),
              onTap: () {
                Navigator.pop(context);
                _generateFinancialReport();
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.home, color: Colors.blue),
              title: const Text('Rapport de mon appartement'),
              subtitle: const Text('Informations sur votre bien'),
              onTap: () {
                Navigator.pop(context);
                _generateAppartementReport();
              },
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
  }

  Future<void> _generateFinancialReport() async {
    if (!_isMounted) return;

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
      await Future.delayed(const Duration(seconds: 1));
      final reportContent = await _buildFinancialReportContent();
      if (_isMounted) {
        Navigator.pop(context);
        _showReportDialog('Rapport financier - $_selectedAppartementNumero', reportContent);
      }
    } catch (e) {
      if (_isMounted) {
        Navigator.pop(context);
        _showError('Erreur lors de la génération du rapport: $e');
      }
    }
  }

  Future<void> _generateAppartementReport() async {
    if (!_isMounted) return;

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
      await Future.delayed(const Duration(seconds: 1));
      final reportContent = await _buildAppartementReportContent();
      if (_isMounted) {
        Navigator.pop(context);
        _showReportDialog('Rapport appartement $_selectedAppartementNumero', reportContent);
      }
    } catch (e) {
      if (_isMounted) {
        Navigator.pop(context);
        _showError('Erreur lors de la génération du rapport: $e');
      }
    }
  }

  Future<String> _buildFinancialReportContent() async {
    final now = DateTime.now();
    final buffer = StringBuffer();

    buffer.writeln('=' * 50);
    buffer.writeln('RAPPORT FINANCIER');
    buffer.writeln('=' * 50);
    buffer.writeln('Date: ${now.day}/${now.month}/${now.year}');
    buffer.writeln('Appartement: $_selectedAppartementNumero');
    buffer.writeln('Propriétaire: $_userName');
    buffer.writeln('');
    buffer.writeln('--- SYNTHESE ---');
    buffer.writeln('Total des charges: ${_safeFormat(_myTotalDue)} DT');
    buffer.writeln('Total payé: ${_safeFormat(_myTotalPaid)} DT');
    buffer.writeln('Reste à payer: ${_safeFormat(_myTotalRestant)} DT');
    if (_myTotalAdvance > 0) {
      buffer.writeln('Crédit: ${_safeFormat(_myTotalAdvance)} DT');
    }
    buffer.writeln('Taux de recouvrement: ${_safeFormat(_myRecoveryRate, decimals: 1)}%');
    buffer.writeln('');
    buffer.writeln('--- STATISTIQUES ---');
    buffer.writeln('Paiements en attente: $_myPendingPayments');
    buffer.writeln('Paiements en retard: $_myLatePaymentsCount');
    buffer.writeln('');
    buffer.writeln('--- PAIEMENTS MENSUELS ---');
    const months = ['Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'];
    for (int i = 0; i < _monthlyPayments.length; i++) {
      if (_monthlyPayments[i] > 0 || _monthlyDue[i] > 0) {
        buffer.writeln('${months[i]}: ${_safeFormat(_monthlyPayments[i])} DT payé / ${_safeFormat(_monthlyDue[i])} DT dû');
      }
    }
    buffer.writeln('');
    buffer.writeln('=' * 50);

    return buffer.toString();
  }

  Future<String> _buildAppartementReportContent() async {
    final buffer = StringBuffer();
    final now = DateTime.now();

    final appartement = _userAppartements.isNotEmpty && _selectedAppartementIndex < _userAppartements.length
        ? _userAppartements[_selectedAppartementIndex]
        : null;

    buffer.writeln('=' * 50);
    buffer.writeln('RAPPORT DE MON APPARTEMENT');
    buffer.writeln('=' * 50);
    buffer.writeln('Date: ${now.day}/${now.month}/${now.year}');
    buffer.writeln('');
    buffer.writeln('--- INFORMATIONS ---');
    buffer.writeln('Numéro: ${appartement?['numero'] ?? _selectedAppartementNumero}');
    buffer.writeln('Résidence: ${appartement?['residenceName'] ?? 'N/A'}');
    buffer.writeln('Bâtiment: ${appartement?['batimentName'] ?? 'N/A'}');
    buffer.writeln('');
    buffer.writeln('--- SITUATION FINANCIERE ---');
    buffer.writeln('Total des charges: ${_safeFormat(_myTotalDue)} DT');
    buffer.writeln('Total payé: ${_safeFormat(_myTotalPaid)} DT');
    buffer.writeln('Reste à payer: ${_safeFormat(_myTotalRestant)} DT');
    if (_myTotalAdvance > 0) {
      buffer.writeln('Crédit: ${_safeFormat(_myTotalAdvance)} DT');
    }
    buffer.writeln('Taux de recouvrement: ${_safeFormat(_myRecoveryRate, decimals: 1)}%');
    buffer.writeln('');
    buffer.writeln('=' * 50);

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
          constraints: const BoxConstraints(maxHeight: 500),
          child: SingleChildScrollView(
            child: SelectableText(content, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }

  void _showError(String message) {
    if (!_isMounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red[400]),
    );
  }

  // ==================== PAGE PAIEMENTS ====================

  Widget _buildPaiementsPage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: _primaryGradient,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 12, offset: const Offset(0, 4))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.apartment, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                _selectedAppartementNumero.isEmpty ? 'Chargement...' : 'Appartement $_selectedAppartementNumero',
                                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              if (_userAppartements.length > 1)
                                IconButton(
                                  icon: const Icon(Icons.swap_horiz, color: Colors.white70, size: 18),
                                  onPressed: _showAppartementSelector,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                ),
                            ],
                          ),
                          Text(
                            'Situation financière de cet appartement',
                            style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _myRecoveryRate >= 80 ? Colors.green : (_myRecoveryRate >= 50 ? Colors.orange : Colors.red),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${_safeFormat(_myRecoveryRate, decimals: 1)}%',
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _buildPaiementStatCard(
                        title: 'Total dû',
                        value: '${_safeFormat(_myTotalDue)} DT',
                        icon: Icons.receipt,
                        color: Colors.orange[400]!,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildPaiementStatCard(
                        title: 'Total payé',
                        value: '${_safeFormat(_myTotalPaid)} DT',
                        icon: Icons.check_circle,
                        color: Colors.green[400]!,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildPaiementStatCard(
                        title: _myTotalAdvance > 0 ? 'Crédit' : 'Reste',
                        value: _myTotalAdvance > 0 ? '${_safeFormat(_myTotalAdvance)} DT' : '${_safeFormat(_myTotalRestant)} DT',
                        icon: _myTotalAdvance > 0 ? Icons.credit_score : Icons.warning,
                        color: _myTotalAdvance > 0 ? Colors.blue[400]! : (_myTotalRestant > 0 ? Colors.red[400]! : Colors.grey),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildPaiementInfoChip(label: 'En attente', value: '$_myPendingPayments', color: Colors.orange),
                    _buildPaiementInfoChip(label: 'En retard', value: '$_myLatePaymentsCount', color: Colors.red),
                    _buildPaiementInfoChip(label: 'Taux recouvrement', value: '${_safeFormat(_myRecoveryRate, decimals: 1)}%', color: _myRecoveryRate >= 80 ? Colors.green : (_myRecoveryRate >= 50 ? Colors.orange : Colors.red)),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _myTotalDue > 0 ? (_myTotalPaid / _myTotalDue).clamp(0.0, 1.0) : 1.0,
                    backgroundColor: Colors.white.withOpacity(0.2),
                    color: _myRecoveryRate >= 80 ? Colors.green : (_myRecoveryRate >= 50 ? Colors.orange : Colors.red),
                    minHeight: 6,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${_safeFormat(_myTotalPaid)} DT payés', style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 10)),
                    Text('sur ${_safeFormat(_myTotalDue)} DT', style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 10)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildLineChart(),
        ],
      ),
    );
  }

  Widget _buildPaiementStatCard({required String title, required String value, required IconData icon, required Color color}) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 6),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(title, style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 9)),
        ],
      ),
    );
  }

  Widget _buildPaiementInfoChip({required String label, required String value, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text('$label: ', style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 10)),
          Text(value, style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  // ==================== PAGE DOCUMENTS ====================

  Widget _buildDocumentsPage() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.folder_open, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text('Mes documents', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.grey[700])),
            const SizedBox(height: 8),
            Text('Factures, quittances et relevés', style: TextStyle(fontSize: 16, color: Colors.grey[600])),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _showGenerateReportDialog,
              icon: const Icon(Icons.description),
              label: const Text('Générer un rapport'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== PAGE NOTIFICATIONS ====================

  Widget _buildNotificationsPage() {
    if (_unreadNotifications == 0) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.notifications_none, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text('Aucune notification', style: TextStyle(fontSize: 18, color: Colors.grey[600])),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _unreadNotifications,
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5, offset: const Offset(0, 1))],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.primaryDark.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.notifications, color: AppColors.primaryDark),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Nouvelle notification', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text('Vous avez une nouvelle notification à lire', style: TextStyle(color: Colors.grey[600], fontSize: 14)),
                  ],
                ),
              ),
              Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.blue, shape: BoxShape.circle)),
            ],
          ),
        );
      },
    );
  }

  // ==================== DASHBOARD ====================

  Widget _buildDashboard() {
    return RefreshIndicator(
      onRefresh: () async {
        await _loadData();
      },
      child: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: _primaryGradient,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Bonjour, $_userName', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          GestureDetector(
                            onTap: _userAppartements.length > 1 ? _showAppartementSelector : null,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.apartment, size: 12, color: Colors.white70),
                                  const SizedBox(width: 4),
                                  Text(
                                    _selectedAppartementNumero.isEmpty ? 'Chargement...' : 'Appartement $_selectedAppartementNumero',
                                    style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 12),
                                  ),
                                  if (_userAppartements.length > 1)
                                    const Icon(Icons.arrow_drop_down, size: 16, color: Colors.white70),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.calendar_today, size: 12, color: Colors.white),
                                const SizedBox(width: 6),
                                Text(
                                  '${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}',
                                  style: const TextStyle(color: Colors.white, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.analytics, color: Colors.white, size: 32),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [Colors.purple.shade700, Colors.purple.shade900]),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.purple.withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 4))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('⚡ Performance - Appartement $_selectedAppartementNumero', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildDashboardMetric('Recouvrement', '${_safeFormat(_myRecoveryRate, decimals: 1)}%', Icons.percent, Colors.greenAccent),
                        _buildDashboardMetric('Croissance', '${_yearlyGrowth >= 0 ? "+" : ""}${_safeFormat(_yearlyGrowth, decimals: 1)}%', Icons.trending_up, _yearlyGrowth >= 0 ? Colors.greenAccent : Colors.redAccent),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _buildLineChart(),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.account_balance_wallet, color: AppColors.primaryDark),
                        SizedBox(width: 8),
                        Text('Situation financière', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: _buildDashboardCard('Dû', '${_safeFormat(_myTotalDue)} DT', Icons.receipt, Colors.orange)),
                        const SizedBox(width: 12),
                        Expanded(child: _buildDashboardCard('Payé', '${_safeFormat(_myTotalPaid)} DT', Icons.check_circle, Colors.green)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildDashboardCard(
                            _myTotalAdvance > 0 ? 'Crédit' : 'Reste',
                            _myTotalAdvance > 0 ? '${_safeFormat(_myTotalAdvance)} DT' : '${_safeFormat(_myTotalRestant)} DT',
                            _myTotalAdvance > 0 ? Icons.credit_score : Icons.warning,
                            _myTotalAdvance > 0 ? Colors.blue : (_myTotalRestant > 0 ? Colors.red : Colors.green),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildDashboardChip('En attente', '$_myPendingPayments', Colors.orange),
                        _buildDashboardChip('En retard', '$_myLatePaymentsCount', Colors.red),
                        _buildDashboardChip('Taux', '${_safeFormat(_myRecoveryRate, decimals: 1)}%', _myRecoveryRate >= 80 ? Colors.green : (_myRecoveryRate >= 50 ? Colors.orange : Colors.red)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDashboardMetric(String title, String value, IconData icon, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(height: 6),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
        Text(title, style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 10)),
      ],
    );
  }

  Widget _buildDashboardCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color), maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(title, style: TextStyle(fontSize: 10, color: Colors.grey[600])),
        ],
      ),
    );
  }

  Widget _buildDashboardChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text('$label: ', style: TextStyle(fontSize: 11, color: Colors.grey[600])),
          Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  // ==================== UI BUILD ====================

  String _getPageTitle() {
    const titles = [
      'Tableau de bord',
      'Mes paiements',
      'Documents',
      'Notifications',
    ];
    return titles[_selectedIndex];
  }

  Widget _buildContent() {
    switch (_selectedIndex) {
      case 0:
        return _buildDashboard();
      case 1:
        return _buildPaiementsPage();
      case 2:
        return _buildDocumentsPage();
      case 3:
        return _buildNotificationsPage();
      default:
        return _buildDashboard();
    }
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
              if (_isMounted) Navigator.pushReplacementNamed(context, '/login');
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            child: const Text('Déconnexion', style: TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }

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
      drawer: !isTablet
          ? AppDrawer(
        userName: _userName,
        userEmail: _userEmail,
        userRole: _userRole,
        userPhotoUrl: _userPhotoUrl,
        onLogout: _showLogoutDialog,
        adminMode: false,
        asDrawer: true,
        travauxUrgents: 0,
        travauxCritiques: 0,
      )
          : null,
      appBar: !isTablet
          ? AppBar(
        title: Text(_getPageTitle()),
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        elevation: _isScrolled ? 4 : 0,
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        actions: [
          if (_userAppartements.length > 1)
            IconButton(
              icon: const Icon(Icons.apartment, color: Colors.white),
              onPressed: _showAppartementSelector,
              tooltip: 'Changer d\'appartement',
            ),
          IconButton(
            icon: const Icon(Icons.description, color: Colors.white),
            onPressed: _showGenerateReportDialog,
            tooltip: 'Générer un rapport',
          ),
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined, color: Colors.white),
                onPressed: () => setState(() => _selectedIndex = 3),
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
      )
          : null,
      body: SafeArea(
        child: isTablet
            ? Row(
          children: [
            Container(
              width: 260,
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
                adminMode: false,
                asDrawer: false,
                travauxUrgents: 0,
                travauxCritiques: 0,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: _buildContent()),
          ],
        )
            : _buildContent(),
      ),
    );
  }
}

// ==================== PAINTER ====================

class _UserLineChartPainter extends CustomPainter {
  final List<double> payments;
  final List<double> dues;
  final double maxValue;
  final double chartHeight;
  final int mode;
  final double width;
  final double animationValue;

  _UserLineChartPainter({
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

    // Courbe des paiements (VERTE)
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

    // Courbe des dettes (ORANGE)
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
              text: TextSpan(text: '${_safeFormat2(payments[i], decimals: 0)}',
                  style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Colors.green)),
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
              text: TextSpan(text: '${_safeFormat2(dues[i], decimals: 0)}',
                  style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Colors.orange)),
              textDirection: TextDirection.ltr,
            );
            textPainter.layout();
            textPainter.paint(canvas, Offset(x - textPainter.width / 2, y - 18));
          }
        }
      }
    }
  }

  String _safeFormat2(double value, {int decimals = 0}) {
    if (value.isNaN || value.isInfinite) return '0';
    return value.toStringAsFixed(decimals);
  }

  @override
  bool shouldRepaint(covariant _UserLineChartPainter oldDelegate) {
    return oldDelegate.payments != payments ||
        oldDelegate.dues != dues ||
        oldDelegate.mode != mode ||
        oldDelegate.animationValue != animationValue;
  }
}