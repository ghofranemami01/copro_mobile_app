// lib/features/paiements/providers/paiements_provider.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../data/models/paiement_model.dart';
import '../services/payment_service.dart';

class PaymentProvider extends ChangeNotifier {
  final PaymentService _service = PaymentService();
  bool _disposed = false;

  // État
  List<AppartementWithDebt> _appartements = [];
  List<PaymentModel> _payments = [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _error;
  String _searchQuery = '';

  // Informations utilisateur
  String _currentUserId = '';
  String _currentUserName = '';
  String _currentUserRole = '';
  AppartementWithDebt? _selectedAppartement;

  // Getters
  List<AppartementWithDebt> get appartements => _appartements;
  List<PaymentModel> get payments => _payments;
  bool get isLoading => _isLoading;
  bool get isRefreshing => _isRefreshing;
  String? get error => _error;
  String get searchQuery => _searchQuery;
  String get currentUserId => _currentUserId;
  String get currentUserName => _currentUserName;
  String get currentUserRole => _currentUserRole;
  AppartementWithDebt? get selectedAppartement => _selectedAppartement;

  // Appartements filtrés par recherche
  List<AppartementWithDebt> get filteredAppartements {
    if (_searchQuery.isEmpty) return _appartements;
    final query = _searchQuery.toLowerCase();
    return _appartements.where((apt) {
      return apt.numero.toLowerCase().contains(query) ||
          apt.coproprietaireNom.toLowerCase().contains(query);
    }).toList();
  }

  // Vérifier si l'utilisateur est admin
  bool get isAdmin {
    final role = _currentUserRole.toUpperCase();
    return role == 'ADMIN' ||
        role == 'ADMINISTRATEUR' ||
        role == 'PRESIDENT' ||
        role == 'TRESORIER' ||
        role == 'SECRETAIRE_GENERAL';
  }

  // ==========================================================================
  // INITIALISATION
  // ==========================================================================

  void setCurrentUser({
    required String userId,
    required String userName,
    required String userRole,
  }) {
    debugPrint('👤 setCurrentUser: userId=$userId, role=$userRole');
    _currentUserId = userId;
    _currentUserName = userName;
    _currentUserRole = userRole;
    _loadData();
  }

  Future<void> _loadData() async {
    if (_currentUserId.isEmpty) {
      debugPrint('⚠️ _loadData: userId vide, chargement différé');
      return;
    }

    _setLoading(true);
    _clearError();

    try {
      debugPrint('🔄 Chargement des données pour userId: $_currentUserId, role: $_currentUserRole');

      await _service.forceSync();

      List<AppartementWithDebt> appartements;
      List<PaymentModel> payments;
      List<Map<String, dynamic>> dettes;

      if (isAdmin) {
        // ============================================================
        // ADMIN : Charger TOUTES les données
        // ============================================================
        debugPrint('👑 Mode ADMIN - Chargement de toutes les données');

        final appartementsSnapshot = await FirebaseFirestore.instance
            .collection('appartements')
            .get();

        final usersSnapshot = await FirebaseFirestore.instance
            .collection('users')
            .get();

        final userAppartementsSnapshot = await FirebaseFirestore.instance
            .collection('user_appartements')
            .where('actif', isEqualTo: true)
            .get();

        final Map<String, String> userNames = {};
        for (var doc in usersSnapshot.docs) {
          final data = doc.data();
          String name = '';
          if (data['fullname'] != null && data['fullname'].toString().isNotEmpty) {
            name = data['fullname'].toString();
          } else if (data['fullName'] != null && data['fullName'].toString().isNotEmpty) {
            name = data['fullName'].toString();
          } else if (data['name'] != null && data['name'].toString().isNotEmpty) {
            name = data['name'].toString();
          } else if (data['userName'] != null && data['userName'].toString().isNotEmpty) {
            name = data['userName'].toString();
          } else if (data['email'] != null && data['email'].toString().isNotEmpty) {
            name = data['email'].toString().split('@').first;
          } else {
            name = 'Inconnu';
          }
          userNames[doc.id] = name;
          debugPrint('  📝 Utilisateur: ${doc.id} -> $name');
        }

        final Map<String, String> appartementToUser = {};
        final Map<String, String> appartementToUserName = {};

        for (var doc in userAppartementsSnapshot.docs) {
          final data = doc.data();
          final aptId = data['appartementId']?.toString();
          final userId = data['userId']?.toString();
          final userName = data['userName']?.toString();
          final userFullName = data['userFullName']?.toString();

          if (aptId != null && aptId.isNotEmpty && userId != null && userId.isNotEmpty) {
            appartementToUser[aptId] = userId;
            if (userName != null && userName.isNotEmpty) {
              appartementToUserName[aptId] = userName;
            } else if (userFullName != null && userFullName.isNotEmpty) {
              appartementToUserName[aptId] = userFullName;
            } else if (userNames.containsKey(userId)) {
              appartementToUserName[aptId] = userNames[userId]!;
            }
          }
        }

        appartements = [];
        for (var doc in appartementsSnapshot.docs) {
          final data = doc.data();
          final aptId = doc.id;

          String coproName = 'Inconnu';

          if (appartementToUserName.containsKey(aptId)) {
            coproName = appartementToUserName[aptId]!;
          } else {
            final coproId = data['coproprietaireId']?.toString();
            if (coproId != null && coproId.isNotEmpty && userNames.containsKey(coproId)) {
              coproName = userNames[coproId]!;
            }
          }

          if (coproName == 'Inconnu') {
            final aptCopName = data['coproprietaireNom']?.toString();
            if (aptCopName != null && aptCopName.isNotEmpty) {
              coproName = aptCopName;
            }
          }

          debugPrint('  🏠 Appartement ${data['numero']}: copro="$coproName"');

          appartements.add(AppartementWithDebt(
            id: aptId,
            numero: data['numero']?.toString() ?? 'N/A',
            coproprietaireNom: coproName,
            coproprietaireId: data['coproprietaireId']?.toString() ?? '',
            chargeMensuelle: (data['chargeMensuelle'] as num?)?.toDouble() ?? 0,
          ));
        }

        final paymentsSnapshot = await FirebaseFirestore.instance
            .collection('paiements')
            .get();
        payments = paymentsSnapshot.docs
            .map((doc) => PaymentModel.fromFirestore(doc))
            .toList();

        final dettesSnapshot = await FirebaseFirestore.instance
            .collection('dettes')
            .get();
        dettes = dettesSnapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            ...data,
            'montant_restant': (data['montant_restant'] as num?)?.toDouble() ?? 0,
            'montant_original': (data['montant_original'] as num?)?.toDouble() ?? 0,
            'appartementId': data['appartementId']?.toString() ?? '',
            'annee': data['annee'] as int? ?? 0,
            'mois': data['mois'] as int? ?? 0,
          };
        }).toList();

      } else {
        debugPrint('👤 Mode COPROPRIETAIRE - Chargement des données personnelles');

        appartements = await _service.getAllAppartementsWithOwners(
          userId: _currentUserId,
          userRole: _currentUserRole,
          forceRefresh: true,
        );

        payments = await _service.getAllPayments(forceRefresh: true);

        final userAppartementIds = appartements.map((a) => a.id).toSet();
        payments = payments.where((p) => userAppartementIds.contains(p.appartementId)).toList();

        dettes = await _service.getAllDettes(forceRefresh: true);
        dettes = dettes.where((d) {
          final aptId = d['appartementId']?.toString();
          return aptId != null && userAppartementIds.contains(aptId);
        }).toList();
      }

      // ============================================================
      // CALCUL DES TOTAUX
      // ============================================================

      final DateTime now = DateTime.now();
      final int currentMonth = now.month;
      final int currentYear = now.year;

      final Map<String, double> totalAPayer = {};
      final Map<String, double> totalPaye = {};
      final Map<String, double> totalRestant = {};

      for (var apt in appartements) {
        totalAPayer[apt.id] = 0.0;
        totalPaye[apt.id] = 0.0;
        totalRestant[apt.id] = 0.0;
      }

      for (var dette in dettes) {
        final aptId = dette['appartementId']?.toString();
        final annee = dette['annee'] as int? ?? 0;
        final mois = dette['mois'] as int? ?? 0;

        if (aptId == null || annee == 0 || mois == 0) continue;
        if (!totalAPayer.containsKey(aptId)) continue;

        final bool estDue = (annee < currentYear) || (annee == currentYear && mois <= currentMonth);

        if (estDue) {
          final montantOriginal = (dette['montant_original'] as num?)?.toDouble() ?? 0;
          if (montantOriginal > 0) {
            totalAPayer[aptId] = (totalAPayer[aptId] ?? 0) + montantOriginal;
          }
        }
      }

      for (var dette in dettes) {
        final aptId = dette['appartementId']?.toString();
        final annee = dette['annee'] as int? ?? 0;
        final mois = dette['mois'] as int? ?? 0;

        if (aptId == null || annee == 0 || mois == 0) continue;
        if (!totalRestant.containsKey(aptId)) continue;

        final bool estDue = (annee < currentYear) || (annee == currentYear && mois <= currentMonth);

        if (estDue) {
          final montantRestant = (dette['montant_restant'] as num?)?.toDouble() ?? 0;
          if (montantRestant > 0) {
            totalRestant[aptId] = (totalRestant[aptId] ?? 0) + montantRestant;
          }
        }
      }

      for (var payment in payments) {
        final aptId = payment.appartementId;
        if (totalPaye.containsKey(aptId)) {
          totalPaye[aptId] = (totalPaye[aptId] ?? 0) + payment.montant;
        }
      }

      final processedAppartements = appartements.map((apt) {
        final totalAPayerValue = totalAPayer[apt.id] ?? 0.0;
        final totalPayeValue = totalPaye[apt.id] ?? 0.0;
        final totalRestantValue = totalRestant[apt.id] ?? 0.0;
        final avance = totalPayeValue > totalAPayerValue ? totalPayeValue - totalAPayerValue : 0.0;
        final estAJour = totalRestantValue <= 0.01;
        final tauxRecouvrement = totalAPayerValue > 0
            ? (totalPayeValue / totalAPayerValue) * 100
            : 100.0;

        debugPrint('📊 ${apt.numero} (${apt.coproprietaireNom}): À payer=$totalAPayerValue, Payé=$totalPayeValue, Restant=$totalRestantValue');

        return apt.copyWith(
          totalDu: totalAPayerValue,
          totalPaye: totalPayeValue,
          totalRestant: totalRestantValue,
          avance: avance,
          estAJour: estAJour,
          tauxRecouvrement: tauxRecouvrement,
        );
      }).toList();

      processedAppartements.sort((a, b) => a.numero.compareTo(b.numero));

      _appartements = processedAppartements;
      _payments = payments;
      _error = null;

      debugPrint('✅ Données chargées avec succès');
      debugPrint('   Appartements: ${_appartements.length}');

    } catch (e) {
      debugPrint('❌ Erreur _loadData: $e');
      _error = 'Erreur lors du chargement: $e';
    } finally {
      _setLoading(false);
    }
  }

  String _getMonthName(int month) {
    const months = [
      'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
      'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
    ];
    return months[month - 1];
  }

  // ==========================================================================
  // ACTIONS UTILISATEUR
  // ==========================================================================

  void selectAppartement(AppartementWithDebt? appartement) {
    _selectedAppartement = appartement;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void clearSearch() {
    _searchQuery = '';
    notifyListeners();
  }

  Future<void> refresh() async {
    if (_isRefreshing) return;

    _isRefreshing = true;
    _clearError();
    notifyListeners();

    try {
      debugPrint('🔄 Rafraîchissement manuel...');
      await _service.forceSync();
      await _loadData();
    } catch (e) {
      debugPrint('❌ Erreur refresh: $e');
      _error = 'Erreur lors du rafraîchissement: $e';
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  // ==========================================================================
  // CRUD OPERATIONS
  // ==========================================================================

  // ✅ MISE À JOUR avec les nouveaux paramètres pour chèque
  Future<Map<String, dynamic>> processPaymentFIFO({
    required String appartementId,
    required String coproprietaireId,
    required String coproprietaireNom,
    required double montant,
    required String modePaiement,
    String? reference,
    String? description,
    String? numCheque,
    String? banqueEmettrice,
    String? dateCheque,
    String? chequeImageUrl,
    // ✅ Nouveaux paramètres pour l'extraction avancée
    String? agence,
    String? titulaireCompte,
    String? numeroCompte,
    String? aLOrdreDe,
    String? lieuEmission,
    String? montantLettres,
  }) async {
    try {
      debugPrint('💳 Traitement paiement FIFO: $montant DT pour $coproprietaireNom');
      if (modePaiement == 'cheque') {
        debugPrint('   📝 Infos chèque: num=$numCheque, banque=$banqueEmettrice, agence=$agence');
      }

      final result = await _service.processPaymentFIFO(
        appartementId: appartementId,
        coproprietaireId: coproprietaireId,
        coproprietaireNom: coproprietaireNom,
        montant: montant,
        modePaiement: modePaiement,
        reference: reference,
        description: description,
        numCheque: numCheque,
        banqueEmettrice: banqueEmettrice,
        dateCheque: dateCheque,
        chequeImageUrl: chequeImageUrl,
        agence: agence,
        titulaireCompte: titulaireCompte,
        numeroCompte: numeroCompte,
        aLOrdreDe: aLOrdreDe,
        lieuEmission: lieuEmission,
        montantLettres: montantLettres,
      );

      if (result['success'] == true) {
        debugPrint('✅ Paiement réussi, rafraîchissement des données...');
        await refresh();
      }

      return result;
    } catch (e) {
      debugPrint('❌ Erreur processPaymentFIFO: $e');
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> updatePayment({
    required String paymentId,
    double? montant,
    String? status,
    String? modePaiement,
    String? numCheque,
    String? banqueEmettrice,
    String? dateCheque,
    // ✅ Nouveaux paramètres pour l'édition avancée
    String? agence,
    String? titulaireCompte,
    String? numeroCompte,
    String? aLOrdreDe,
    String? lieuEmission,
    String? montantLettres,
  }) async {
    try {
      final result = await _service.updatePayment(
        paymentId: paymentId,
        montant: montant,
        status: status,
        modePaiement: modePaiement,
        numCheque: numCheque,
        banqueEmettrice: banqueEmettrice,
        dateCheque: dateCheque,
        agence: agence,
        titulaireCompte: titulaireCompte,
        numeroCompte: numeroCompte,
        aLOrdreDe: aLOrdreDe,
        lieuEmission: lieuEmission,
        montantLettres: montantLettres,
      );

      if (result['success'] == true) {
        await refresh();
      }

      return result;
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> deletePayment(String paymentId) async {
    try {
      final result = await _service.deletePayment(paymentId);
      if (result['success'] == true) {
        await refresh();
      }
      return result;
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  // ==========================================================================
  // MÉTHODES UTILITAIRES
  // ==========================================================================

  Future<List<Map<String, dynamic>>> getMonthsStatusForAppartement(String appartementId) async {
    return await _service.getMonthsStatusForAppartement(appartementId);
  }

  Future<List<PaymentModel>> getPaymentsForAppartement(String appartementId) async {
    return await _service.getPaymentsForAppartement(appartementId);
  }

  String formatCurrency(double amount) => _service.formatCurrency(amount);
  String getMonthName(int month) => _service.getMonthName(month);
  String getModePaiementLabel(String mode) => _service.getModePaiementLabel(mode);

  // ==========================================================================
  // GESTION D'ÉTAT PRIVÉE
  // ==========================================================================

  void _setLoading(bool value) {
    _isLoading = value;
    _safeNotify();
  }

  void _clearError() {
    _error = null;
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}