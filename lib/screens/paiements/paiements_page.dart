import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../models/paiement_model.dart';
import '../../services/unified_payment_service.dart';
import '../../utils/constants.dart';
import 'dialogs/payment_fifo_dialog.dart';
import 'dialogs/payment_edit_dialog.dart';
import 'dialogs/payment_history_dialog.dart';

class PaiementsPage extends StatefulWidget {
  const PaiementsPage({super.key});

  @override
  State<PaiementsPage> createState() => _PaiementsPageState();
}

class _PaiementsPageState extends State<PaiementsPage> {
  final UnifiedPaymentService _service = UnifiedPaymentService();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  List<Map<String, dynamic>> _appartements = [];
  List<Map<String, dynamic>> _payments = [];
  List<Map<String, dynamic>> _dettes = [];
  List<Map<String, dynamic>> _filteredData = [];

  bool _isLoading = true;
  bool _isRefreshing = false;
  String _searchQuery = '';

  String _currentUserId = '';
  String _currentUserName = '';
  String _currentUserRole = '';

  @override
  void initState() {
    super.initState();
    _getCurrentUser();
    _loadData();
    _setupRealtimeListeners();
  }

  // ==================== HELPERS NULL-SAFE ====================

  double _getDouble(Map<String, dynamic>? data, String key) {
    if (data == null) return 0.0;
    final value = data[key];
    if (value is num) return value.toDouble();
    return 0.0;
  }

  int _getInt(Map<String, dynamic>? data, String key) {
    if (data == null) return 0;
    final value = data[key];
    if (value is num) return value.toInt();
    return 0;
  }

  String _getString(Map<String, dynamic>? data, String key) {
    if (data == null) return '';
    final value = data[key];
    if (value is String) return value;
    return '';
  }

  List<dynamic> _getList(Map<String, dynamic>? data, String key) {
    if (data == null) return [];
    final value = data[key];
    if (value is List) return value;
    return [];
  }

  DateTime? _getDateTime(Map<String, dynamic>? data, String key) {
    if (data == null) return null;
    final value = data[key];
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  // ==================== AUTHENTIFICATION ====================

  Future<void> _getCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) return;

    setState(() {
      _currentUserId = user.uid;
      _currentUserName = user.displayName ?? user.email?.split('@').first ?? 'Utilisateur';
      _currentUserRole = 'COPROPRIETAIRE';
    });

    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUserId)
          .get();

      if (userDoc.exists) {
        final data = userDoc.data();
        setState(() {
          _currentUserName = _getString(data, 'fullname') != '' ? _getString(data, 'fullname') :
          (_getString(data, 'name') != '' ? _getString(data, 'name') :
          (_getString(data, 'userName') != '' ? _getString(data, 'userName') : _currentUserName));
          _currentUserRole = _getString(data, 'selectedRole') != '' ? _getString(data, 'selectedRole') :
          (_getString(data, 'role') != '' ? _getString(data, 'role') : 'COPROPRIETAIRE');
        });
      }
    } catch (e) {
      debugPrint('Erreur récupération utilisateur: $e');
    }
  }

  void _setupRealtimeListeners() {
    _service.streamPayments().listen((payments) {
      if (mounted) {
        setState(() => _payments = payments);
        _processData();
      }
    });
  }

  // ==================== CHARGEMENT DES DONNÉES ====================

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _isRefreshing = true;
    });

    try {
      await _service.forceSync();

      final appartements = await _getAllAppartementsWithOwners();
      final payments = await _service.getAllPayments();
      final dettes = await _service.getAllDettes();

      setState(() {
        _appartements = appartements;
        _payments = payments;
        _dettes = dettes;
        _processData();
        _isLoading = false;
        _isRefreshing = false;
      });
    } catch (e) {
      debugPrint('Erreur: $e');
      setState(() {
        _isLoading = false;
        _isRefreshing = false;
      });
      _showError('Erreur lors du chargement des données');
    }
  }

  Future<List<Map<String, dynamic>>> _getAllAppartementsWithOwners() async {
    try {
      final appartementsSnapshot = await FirebaseFirestore.instance
          .collection('appartements')
          .get();

      final userAptSnapshot = await FirebaseFirestore.instance
          .collection('user_appartements')
          .where('actif', isEqualTo: true)
          .get();

      final Map<String, String> aptToUserId = {};
      final Map<String, String> aptToUserName = {};

      for (var doc in userAptSnapshot.docs) {
        final data = doc.data();
        final aptId = _getString(data, 'appartementId');
        final userId = _getString(data, 'userId');
        final userName = _getString(data, 'userName');

        if (aptId.isNotEmpty && userId.isNotEmpty) {
          aptToUserId[aptId] = userId;
          if (userName.isNotEmpty) {
            aptToUserName[aptId] = userName;
          }
        }
      }

      final userIds = aptToUserId.values.toList();
      final Map<String, String> userNames = {};

      if (userIds.isNotEmpty) {
        for (int i = 0; i < userIds.length; i += 10) {
          final batch = userIds.skip(i).take(10).toList();
          final usersSnapshot = await FirebaseFirestore.instance
              .collection('users')
              .where(FieldPath.documentId, whereIn: batch)
              .get();

          for (var doc in usersSnapshot.docs) {
            final data = doc.data();
            final name = _getString(data, 'fullname') != '' ? _getString(data, 'fullname') :
            (_getString(data, 'name') != '' ? _getString(data, 'name') :
            (_getString(data, 'userName') != '' ? _getString(data, 'userName') : 'Inconnu'));
            userNames[doc.id] = name;
          }
        }
      }

      final List<Map<String, dynamic>> appartements = [];

      for (var doc in appartementsSnapshot.docs) {
        final data = doc.data();
        final aptId = doc.id;
        final userId = aptToUserId[aptId] ?? '';

        String coproprietaireNom = aptToUserName[aptId] ?? 'Inconnu';
        if (userId.isNotEmpty && userNames.containsKey(userId)) {
          coproprietaireNom = userNames[userId]!;
        }

        if (_currentUserRole == 'ADMIN' ||
            _currentUserRole == 'PRESIDENT' ||
            _currentUserRole == 'TRESORIER') {
          appartements.add({
            'id': aptId,
            ...data,
            'numero': _getString(data, 'numero').isNotEmpty ? _getString(data, 'numero') : 'N/A',
            'coproprietaireNom': coproprietaireNom,
            'coproprietaireId': userId,
            'dateDebutCharges': _getDateTime(data, 'dateDebutCharges'),
          });
        } else if (userId == _currentUserId) {
          appartements.add({
            'id': aptId,
            ...data,
            'numero': _getString(data, 'numero').isNotEmpty ? _getString(data, 'numero') : 'N/A',
            'coproprietaireNom': coproprietaireNom,
            'coproprietaireId': userId,
            'dateDebutCharges': _getDateTime(data, 'dateDebutCharges'),
          });
        }
      }

      return appartements;

    } catch (e) {
      debugPrint('❌ Erreur _getAllAppartementsWithOwners: $e');
      return [];
    }
  }

  // ==================== TRAITEMENT DES DONNÉES ====================

  void _processData() {
    final Map<String, Map<String, dynamic>> appartementMap = {};
    final DateTime now = DateTime.now();
    final int currentMonth = now.month;
    final int currentYear = now.year;

    for (var apt in _appartements) {
      final aptId = apt['id'].toString();
      appartementMap[aptId] = {
        'id': aptId,
        'numero': apt['numero'] ?? 'N/A',
        'coproprietaire': apt['coproprietaireNom'] ?? 'Inconnu',
        'coproprietaireId': apt['coproprietaireId'] ?? '',
        'totalPaye': 0.0,
        'totalDu': 0.0,
        'avance': 0.0,
        'payments': [],
        'chargeMensuelle': apt['chargeMensuelle'] ?? 0.0,
        'dateDebutCharges': apt['dateDebutCharges'],
      };
    }

    for (var dette in _dettes) {
      final aptId = dette['appartementId']?.toString();
      if (aptId == null) continue;
      if (!appartementMap.containsKey(aptId)) continue;

      final anneeRaw = dette['annee'];
      final moisRaw = dette['mois'];

      if (anneeRaw == null || moisRaw == null) continue;

      final annee = anneeRaw is int ? anneeRaw : int.tryParse(anneeRaw.toString()) ?? 0;
      final mois = moisRaw is int ? moisRaw : int.tryParse(moisRaw.toString()) ?? 0;

      bool estDue = false;

      if (annee < currentYear) {
        estDue = true;
      } else if (annee == currentYear && mois <= currentMonth) {
        estDue = true;
      }

      if (estDue) {
        double montant = _getDouble(dette, 'montant_original') ;
        if (montant == 0) montant = _getDouble(dette, 'montantRestant') ;
        if (montant == 0) montant = _getDouble(dette, 'montant') ;

        if (montant > 0) {
          appartementMap[aptId]!['totalDu'] += montant;
        }
      }
    }

    for (var payment in _payments) {
      final aptId = payment['appartementId']?.toString();
      if (aptId == null) continue;
      if (!appartementMap.containsKey(aptId)) continue;

      final montant = _getDouble(payment, 'montant') ;
      if (montant > 0) {
        appartementMap[aptId]!['totalPaye'] += montant;
        appartementMap[aptId]!['payments'].add(payment);
      }
    }

    for (var entry in appartementMap.values) {
      final totalDu = entry['totalDu'] as double;
      final totalPaye = entry['totalPaye'] as double;
      final solde = totalPaye - totalDu;

      if (solde >= 0) {
        entry['avance'] = solde;
        entry['totalRestant'] = 0.0;
        entry['estAJour'] = true;
      } else {
        entry['avance'] = 0.0;
        entry['totalRestant'] = -solde;
        entry['estAJour'] = false;
      }

      if (totalDu > 0) {
        entry['tauxRecouvrement'] = ((totalPaye / totalDu) * 100).clamp(0, 100).toDouble();
      } else {
        entry['tauxRecouvrement'] = 100.0;
      }
    }

    _filteredData = appartementMap.values.where((apt) {
      if (_searchQuery.isEmpty) return true;
      final query = _searchQuery.toLowerCase();
      return apt['numero'].toLowerCase().contains(query) ||
          apt['coproprietaire'].toLowerCase().contains(query);
    }).toList();

    _filteredData.sort((a, b) => a['numero'].compareTo(b['numero']));
    setState(() {});
  }

  // ==================== RÉCUPÉRATION DE L'ÉTAT DES DETTES ====================

  Future<List<Map<String, dynamic>>> _getMonthsStatusForAppartement(String appartementId) async {
    final DateTime now = DateTime.now();
    final int currentMonth = now.month;
    final int currentYear = now.year;

    final dettesSnapshot = await FirebaseFirestore.instance
        .collection('dettes')
        .where('appartementId', isEqualTo: appartementId)
        .get();

    final paymentsSnapshot = await FirebaseFirestore.instance
        .collection('paiements')
        .where('appartementId', isEqualTo: appartementId)
        .get();

    final Map<String, Map<String, dynamic>> monthMap = {};

    for (var doc in dettesSnapshot.docs) {
      final data = doc.data();
      final annee = _getInt(data, 'annee');
      final mois = _getInt(data, 'mois');
      final key = '${annee}_${mois}';

      bool shouldInclude = false;
      if (annee < currentYear) {
        shouldInclude = true;
      } else if (annee == currentYear && mois <= currentMonth) {
        shouldInclude = true;
      }

      if (shouldInclude) {
        final montantDu = _getDouble(data, 'montant_original') ;
        if (montantDu == 0) continue;

        if (monthMap.containsKey(key)) {
          monthMap[key]!['montantDu'] = (monthMap[key]!['montantDu'] ?? 0) + montantDu;
        } else {
          monthMap[key] = {
            'mois': mois,
            'annee': annee,
            'montantDu': montantDu,
            'montantPaye': 0.0,
            'paiementsDetails': <Map<String, dynamic>>[],
          };
        }
      }
    }

    for (var doc in paymentsSnapshot.docs) {
      final data = doc.data();
      final allocationDetails = _getList(data, 'allocationDetails');
      final reference = _getString(data, 'reference');

      String dateStr = '';
      final datePaiement = data['datePaiement'];
      if (datePaiement is Timestamp) {
        dateStr = '${datePaiement.toDate().day}/${datePaiement.toDate().month}/${datePaiement.toDate().year}';
      } else if (datePaiement is String) {
        dateStr = datePaiement;
      } else if (datePaiement is DateTime) {
        dateStr = '${datePaiement.day}/${datePaiement.month}/${datePaiement.year}';
      }

      for (var alloc in allocationDetails) {
        if (alloc is Map<String, dynamic>) {
          final mois = _getInt(alloc, 'mois');
          final annee = _getInt(alloc, 'annee');
          final key = '${annee}_${mois}';
          final montantPaye = _getDouble(alloc, 'montant') ;

          if (monthMap.containsKey(key)) {
            monthMap[key]!['montantPaye'] = (monthMap[key]!['montantPaye'] ?? 0) + montantPaye;
            (monthMap[key]!['paiementsDetails'] as List<Map<String, dynamic>>).add({
              'montant': montantPaye,
              'reference': reference,
              'date': dateStr,
            });
          } else {
            monthMap[key] = {
              'mois': mois,
              'annee': annee,
              'montantDu': montantPaye,
              'montantPaye': montantPaye,
              'paiementsDetails': <Map<String, dynamic>>[
                {
                  'montant': montantPaye,
                  'reference': reference,
                  'date': dateStr,
                }
              ],
            };
          }
        }
      }
    }

    for (var entry in monthMap.values) {
      double montantPaye = entry['montantPaye'] as double;
      double montantDu = entry['montantDu'] as double;
      if (montantPaye > montantDu) {
        montantPaye = montantDu;
        entry['montantPaye'] = montantPaye;
      }
    }

    List<Map<String, dynamic>> monthsList = monthMap.values.toList();
    monthsList.sort((a, b) {
      final yearCompare = a['annee'].compareTo(b['annee']);
      if (yearCompare != 0) return yearCompare;
      return a['mois'].compareTo(b['mois']);
    });

    for (int i = 0; i < monthsList.length; i++) {
      final month = monthsList[i];
      final montantPaye = (month['montantPaye'] as double?) ?? 0;
      final montantDu = (month['montantDu'] as double?) ?? 0;
      month['estComplet'] = montantPaye >= montantDu - 0.01;
      month['ordre'] = i + 1;
    }

    return monthsList;
  }

  // ==================== DIALOGUES ====================

  void _showAddPaymentDialog(Map<String, dynamic> appartement) {
    final coproprietaireNom = appartement['coproprietaire']?.toString() ?? _currentUserName;
    final coproprietaireId = appartement['coproprietaireId']?.toString() ?? _currentUserId;

    FIFOPaymentDialog.show(
      context: context,
      appartementId: appartement['id'],
      appartementNumero: appartement['numero'],
      coproprietaireId: coproprietaireId,
      coproprietaireNom: coproprietaireNom,
      onSuccess: _loadData,
    );
  }

  void _showEditPaymentDialog(Map<String, dynamic> payment) {
    PaymentEditDialog.show(
      context: context,
      payment: payment,
      onSuccess: _loadData,
    );
  }

  void _showPaymentHistoryDialog(Map<String, dynamic> appartement) async {
    setState(() => _isRefreshing = true);

    try {
      final paymentsSnapshot = await FirebaseFirestore.instance
          .collection('paiements')
          .where('appartementId', isEqualTo: appartement['id'])
          .get();

      final List<PaymentModel> paymentModels = [];

      for (var doc in paymentsSnapshot.docs) {
        final data = doc.data();

        DateTime datePaiement;
        if (data['datePaiement'] is Timestamp) {
          datePaiement = (data['datePaiement'] as Timestamp).toDate();
        } else if (data['datePaiement'] is DateTime) {
          datePaiement = data['datePaiement'] as DateTime;
        } else {
          datePaiement = DateTime.now();
        }

        DateTime createdAt;
        if (data['createdAt'] is Timestamp) {
          createdAt = (data['createdAt'] as Timestamp).toDate();
        } else {
          createdAt = datePaiement;
        }

        DateTime updatedAt;
        if (data['updatedAt'] is Timestamp) {
          updatedAt = (data['updatedAt'] as Timestamp).toDate();
        } else {
          updatedAt = datePaiement;
        }

        List<MonthCovered> monthsCovered = [];
        final monthsCoveredList = _getList(data, 'monthsCovered');
        for (var m in monthsCoveredList) {
          if (m is Map<String, dynamic>) {
            monthsCovered.add(MonthCovered.fromJson(m));
          }
        }

        List<AllocationDetail>? allocationDetails;
        final allocationDetailsList = _getList(data, 'allocationDetails');
        if (allocationDetailsList.isNotEmpty) {
          allocationDetails = [];
          for (var a in allocationDetailsList) {
            if (a is Map<String, dynamic>) {
              allocationDetails!.add(AllocationDetail.fromJson(a));
            }
          }
        }

        final payment = PaymentModel(
          id: doc.id,
          reference: _getString(data, 'reference'),
          montant: (_getDouble(data, 'montant') != 0 ? _getDouble(data, 'montant') : _getDouble(data, 'amount')) ,
          modePaiement: _getString(data, 'modePaiement').isNotEmpty ? _getString(data, 'modePaiement') : 'especes',
          appartementId: _getString(data, 'appartementId'),
          coproprietaireId: _getString(data, 'coproprietaireId'),
          coproprietaireNom: _getString(data, 'coproprietaireNom').isNotEmpty ? _getString(data, 'coproprietaireNom') : _getString(data, 'payer'),
          datePaiement: datePaiement,
          status: PaymentStatus.fromString(_getString(data, 'status').isNotEmpty ? _getString(data, 'status') : 'pending'),
          description: _getString(data, 'description'),
          createdAt: createdAt,
          updatedAt: updatedAt,
          monthsCovered: monthsCovered,
          allocationDetails: allocationDetails,
        );
        paymentModels.add(payment);
      }

      setState(() => _isRefreshing = false);

      paymentModels.sort((a, b) => b.datePaiement.compareTo(a.datePaiement));

      if (paymentModels.isEmpty) {
        _showError('Aucun paiement enregistré pour cet appartement');
        return;
      }

      showPaymentHistoryDialog(
        context: context,
        row: appartement,
        payments: paymentModels,
        formatCurrency: _service.formatCurrency,
        getMonthName: _service.getMonthName,
      );

    } catch (e) {
      setState(() => _isRefreshing = false);
      debugPrint('❌ Erreur chargement paiements: $e');
      _showError('Erreur lors du chargement des paiements: $e');
    }
  }

  void _showDebtsStatusDialog(Map<String, dynamic> appartement) async {
    final totalDu = appartement['totalDu'] as double;
    final totalPaye = appartement['totalPaye'] as double;
    final reste = appartement['totalRestant'] as double;
    final avance = appartement['avance'] as double;
    final chargeMensuelle = appartement['chargeMensuelle'] as double? ?? 0;

    showDialog(
      context: context,
      builder: (context) => FutureBuilder<List<Map<String, dynamic>>>(
        future: _getMonthsStatusForAppartement(appartement['id']),
        builder: (context, snapshot) {
          return LayoutBuilder(
            builder: (context, constraints) {
              final isSmallScreen = constraints.maxWidth < 600;
              return Dialog(
                insetPadding: EdgeInsets.symmetric(
                  horizontal: isSmallScreen ? 16 : 24,
                  vertical: isSmallScreen ? 16 : 24,
                ),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isSmallScreen ? double.infinity : 550,
                    maxHeight: isSmallScreen ? MediaQuery.of(context).size.height * 0.85 : 600,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header compact
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                        decoration: BoxDecoration(
                          color: AppColors.primaryDark,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(24),
                            topRight: Radius.circular(24),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                avance > 0 ? Icons.credit_score : (reste <= 0.01 ? Icons.check_circle : Icons.warning),
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Appartement ${appartement['numero']}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    appartement['coproprietaire'],
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.white.withOpacity(0.7),
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            GestureDetector(
                              onTap: () => Navigator.pop(context),
                              child: Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: const Icon(Icons.close, color: Colors.white, size: 14),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Statistiques en ligne
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            _buildStatItem('Payé', _service.formatCurrency(totalPaye), Colors.green, Icons.paid),
                            const SizedBox(width: 8),
                            _buildStatItem('Dû', _service.formatCurrency(totalDu), totalDu > 0 ? AppColors.primaryDark : Colors.grey, Icons.receipt),
                            const SizedBox(width: 8),
                            _buildStatItem(
                              avance > 0 ? 'Avance' : (reste > 0 ? 'Reste' : 'Soldé'),
                              _service.formatCurrency(avance > 0 ? avance : reste),
                              avance > 0 ? Colors.blue : (reste > 0 ? Colors.red : Colors.green),
                              avance > 0 ? Icons.credit_score : (reste > 0 ? Icons.warning : Icons.check_circle),
                            ),
                          ],
                        ),
                      ),

                      // Titre
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            Icon(Icons.receipt_long, size: 14, color: AppColors.primaryDark),
                            const SizedBox(width: 6),
                            Text(
                              'DÉTAIL DES DETTES',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                                color: AppColors.primaryDark.withOpacity(0.8),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${snapshot.data?.length ?? 0} mois',
                                style: TextStyle(fontSize: 9, color: Colors.grey[600]),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Liste
                      Expanded(
                        child: _buildExpansionDebtsList(snapshot),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

// Petit widget pour les stats
  Widget _buildStatItem(String label, String value, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color),
            ),
            Text(
              label,
              style: TextStyle(fontSize: 8, color: Colors.grey[500]),
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildExpansionDebtsList(AsyncSnapshot<List<Map<String, dynamic>>> snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()));
    }
    if (snapshot.hasError) {
      return Center(child: Text('Erreur: ${snapshot.error}', style: const TextStyle(fontSize: 12, color: Colors.red)));
    }
    if (snapshot.data == null || snapshot.data!.isEmpty) {
      return const Center(child: Text('Aucune dette associée', style: TextStyle(fontSize: 12, color: Colors.grey)));
    }
    return ListView.builder(
      itemCount: snapshot.data!.length,
      itemBuilder: (context, index) => _buildExpansionDebtStatusCard(context, snapshot.data![index]),
    );
  }

  Widget _buildExpansionDebtStatusCard(BuildContext context, Map<String, dynamic> month) {
    final mois = month['mois'] as int;
    final annee = month['annee'] as int;
    final montantPaye = (month['montantPaye'] as num?)?.toDouble() ?? 0;
    final montantDu = (month['montantDu'] as num?)?.toDouble() ?? 0;
    final estComplet = month['estComplet'] as bool;
    final ordre = month['ordre'] as int;
    final isFirst = ordre == 1;
    final paiementsDetails = month['paiementsDetails'] as List<Map<String, dynamic>>? ?? [];

    Map<String, dynamic> statusInfo;
    if (estComplet && montantPaye >= montantDu - 0.01) {
      statusInfo = {
        'text': 'PAYÉ',
        'color': Colors.green,
        'icon': Icons.check_circle,
      };
    } else if (montantPaye > 0 && montantPaye < montantDu - 0.01) {
      statusInfo = {
        'text': 'PARTIEL',
        'color': Colors.orange,
        'icon': Icons.warning,
      };
    } else {
      statusInfo = {
        'text': 'IMP',
        'color': Colors.red,
        'icon': Icons.cancel,
      };
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade200, width: 0.5),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          childrenPadding: const EdgeInsets.all(12),
          backgroundColor: Colors.white,
          leading: Container(
            width: 32,
            height: 32,

            child: Center(
              child: Text(
                '$ordre',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[600],
                ),
              ),
            ),
          ),
          title: Text(
            '${_getMonthName(mois)} $annee',
            style: TextStyle(
              fontWeight: isFirst ? FontWeight.w600 : FontWeight.normal,
              fontSize: 13,
            ),
          ),
          subtitle: LayoutBuilder(
            builder: (context, constraints) {
              final isSmall = constraints.maxWidth < 300;
              return isSmall
                  ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_service.formatCurrency(montantPaye)} / ${_service.formatCurrency(montantDu)}',
                    style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: statusInfo['color'].withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(statusInfo['icon'], size: 10, color: statusInfo['color']),
                        const SizedBox(width: 4),
                        Text(
                          statusInfo['text'],
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: statusInfo['color'],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              )
                  : Row(
                children: [
                  Text(
                    '${_service.formatCurrency(montantPaye)} / ${_service.formatCurrency(montantDu)}',
                    style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: statusInfo['color'].withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(statusInfo['icon'], size: 10, color: statusInfo['color']),
                        const SizedBox(width: 4),
                        Text(
                          statusInfo['text'],
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: statusInfo['color'],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          trailing: paiementsDetails.isNotEmpty
              ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.primaryDark.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${paiementsDetails.length}',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryDark,
              ),
            ),
          )
              : null,
          children: [
            if (paiementsDetails.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: Text(
                    'Aucun paiement associé',
                    style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                  ),
                ),
              )
            else
              Column(
                children: paiementsDetails.asMap().entries.map((entry) {
                  final index = entry.key;
                  final paiement = entry.value;
                  final montantPaiement = paiement['montant'] as double? ?? 0;
                  final referencePaiement = paiement['reference'] as String? ?? 'N/R';
                  final datePaiement = paiement['date'] as String? ?? '';
                  final isFirstPaiement = index == 0;

                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final isSmall = constraints.maxWidth < 400;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isFirstPaiement ? AppColors.primaryDark.withOpacity(0.04) : Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: isSmall
                            ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    gradient: isFirstPaiement
                                        ? const LinearGradient(colors: [AppColors.primaryDark, Color(0xFF0B2B5E)])
                                        : null,
                                    color: isFirstPaiement ? null : Colors.grey.shade300,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '${index + 1}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    referencePaiement,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey[600],
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _service.formatCurrency(montantPaiement),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                    color: isFirstPaiement ? AppColors.primaryDark : Colors.black87,
                                  ),
                                ),
                                if (datePaiement.isNotEmpty)
                                  Text(
                                    datePaiement,
                                    style: TextStyle(fontSize: 9, color: Colors.grey[500]),
                                  ),
                              ],
                            ),
                          ],
                        )
                            : Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                gradient: isFirstPaiement
                                    ? const LinearGradient(colors: [AppColors.primaryDark, Color(0xFF0B2B5E)])
                                    : null,
                                color: isFirstPaiement ? null : Colors.grey.shade300,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: Text(
                                  '${index + 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _service.formatCurrency(montantPaiement),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                      color: isFirstPaiement ? AppColors.primaryDark : Colors.black87,
                                    ),
                                  ),
                                  if (datePaiement.isNotEmpty)
                                    Text(
                                      datePaiement,
                                      style: TextStyle(fontSize: 9, color: Colors.grey[500]),
                                    ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                referencePaiement,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.grey[700],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }
  Future<void> _showDeletePaymentConfirmDialog(Map<String, dynamic> payment) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmation'),
        content: Text('Supprimer le paiement ${payment['reference']} ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.red), child: const Text('Supprimer')),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isRefreshing = true);
    final result = await _service.deletePayment(payment['id']);
    setState(() => _isRefreshing = false);

    if (!mounted) return;

    if (result['success'] == true) {
      _showSuccess('Paiement supprimé');
      _loadData();
    } else {
      _showError(result['message'] ?? 'Erreur');
    }
  }

  Future<void> _showMarkAsPaidDialog(Map<String, dynamic> payment) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmation'),
        content: Text('Marquer ${payment['reference']} comme payé ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.green), child: const Text('Confirmer')),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isRefreshing = true);
    final result = await _service.updatePayment(paymentId: payment['id'], status: 'paid');
    setState(() => _isRefreshing = false);

    if (!mounted) return;

    if (result['success'] == true) {
      _showSuccess('Paiement marqué payé');
      _loadData();
    } else {
      _showError(result['message'] ?? 'Erreur');
    }
  }

  // ==================== UTILITAIRES ====================

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: Colors.green));
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: Colors.red));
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

  String _getMonthName(int month) {
    const months = ['Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'];
    return months[month - 1];
  }

  Widget _buildStatRow(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
          Text(value, style: TextStyle(fontWeight: FontWeight.w500, fontSize: 11, color: color)),
        ],
      ),
    );
  }

  Widget _buildAppartementCard(Map<String, dynamic> apt) {
    final totalDu = apt['totalDu'] as double;
    final totalPaye = apt['totalPaye'] as double;
    final reste = apt['totalRestant'] as double;
    final avance = apt['avance'] as double;
    final estAJour = apt['estAJour'] as bool;
    final taux = apt['tauxRecouvrement'] as double;
    final chargeMensuelle = apt['chargeMensuelle'] as double? ?? 0;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: estAJour ? Colors.green : Colors.orange,
                  child: Text(
                    apt['numero'].toString().replaceAll(RegExp(r'[^0-9]'), ''),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Appartement ${apt['numero']}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        apt['coproprietaire'],
                        style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 20),
                  onSelected: (value) {
                    switch (value) {
                      case 'details':
                        _showDebtsStatusDialog(apt);
                        break;
                      case 'add_payment':
                        _showAddPaymentDialog(apt);
                        break;
                      case 'history':
                        _showPaymentHistoryDialog(apt);
                        break;
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'details',
                      child: Row(
                        children: [
                          Icon(Icons.receipt, size: 18, color: AppColors.primaryDark),
                          SizedBox(width: 8),
                          Text('État des dettes'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'add_payment',
                      child: Row(
                        children: [
                          Icon(Icons.payment, size: 18, color: Colors.green),
                          SizedBox(width: 8),
                          Text('Ajouter paiement'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'history',
                      child: Row(
                        children: [
                          Icon(Icons.history, size: 18, color: Colors.blue),
                          SizedBox(width: 8),
                          Text('Historique'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Affichage responsive avec Column pour petits écrans
            LayoutBuilder(
              builder: (context, constraints) {
                final isSmall = constraints.maxWidth < 400;
                return isSmall
                    ? Column(
                  children: [
                    // Ligne 1: Charge mensuelle et Total dû
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Total dû', style: TextStyle(fontSize: 9, color: Colors.grey[600])),
                              Text(
                                _service.formatCurrency(totalDu),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.red),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('Total payé', style: TextStyle(fontSize: 9, color: Colors.grey[600])),
                              Text(
                                _service.formatCurrency(totalPaye),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.green),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                avance > 0 ? 'Avance (crédit)' : 'Reste à payer',
                                style: TextStyle(fontSize: 9, color: Colors.grey[600]),
                              ),
                              Text(
                                _service.formatCurrency(avance > 0 ? avance : reste),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: avance > 0 ? Colors.blue : (reste > 0 ? Colors.red : Colors.green),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                )
                    : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    SizedBox(
                      width: 80,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Total dû', style: TextStyle(fontSize: 9, color: Colors.grey[600])),
                          Text(
                            _service.formatCurrency(totalDu),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.red),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 80,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text('Total payé', style: TextStyle(fontSize: 9, color: Colors.grey[600])),
                          Text(
                            _service.formatCurrency(totalPaye),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.green),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 90,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            avance > 0 ? 'Avance' : 'Reste',
                            style: TextStyle(fontSize: 9, color: Colors.grey[600]),
                          ),
                          Text(
                            _service.formatCurrency(avance > 0 ? avance : reste),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: avance > 0 ? Colors.blue : (reste > 0 ? Colors.red : Colors.green),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: taux / 100,
              backgroundColor: Colors.grey[200],
              color: estAJour ? Colors.green : Colors.orange,
              borderRadius: BorderRadius.circular(4),
              minHeight: 4,
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Progression: ${taux.toStringAsFixed(1)}%', style: const TextStyle(fontSize: 10)),
                if (avance > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.credit_score, size: 10, color: Colors.blue),
                        const SizedBox(width: 2),
                        Text(
                          'Avance: ${_service.formatCurrency(avance)}',
                          style: const TextStyle(fontSize: 9, color: Colors.blue),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                  _processData();
                });
              },
              decoration: InputDecoration(
                hintText: 'Rechercher par appartement ou copropriétaire...',
                prefixIcon: const Icon(Icons.search, size: 18),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: _filteredData.isEmpty
                ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.receipt_long, size: 48, color: Colors.grey),
                  SizedBox(height: 12),
                  Text('Aucune donnée'),
                ],
              ),
            )
                : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView.builder(
                itemCount: _filteredData.length,
                itemBuilder: (context, index) => _buildAppartementCard(_filteredData[index]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}