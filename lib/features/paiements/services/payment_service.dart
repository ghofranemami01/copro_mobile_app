// lib/features/paiements/services/payment_service.dart

import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../../data/models/paiement_model.dart';

class PaymentService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Cache pour les données
  List<Map<String, dynamic>> _dettesCache = [];
  List<PaymentModel> _paymentsCache = [];
  List<AppartementWithDebt> _appartementsCache = [];
  DateTime? _lastCacheUpdate;
  final Duration _cacheDuration = const Duration(minutes: 5);

  List<Map<String, dynamic>> get dettesCache => _dettesCache;
  List<PaymentModel> get paymentsCache => _paymentsCache;
  List<AppartementWithDebt> get appartementsCache => _appartementsCache;

  bool get hasCache => _appartementsCache.isNotEmpty &&
      (_lastCacheUpdate == null ||
          DateTime.now().difference(_lastCacheUpdate!) < _cacheDuration);

  // ==================== PAIEMENT FIFO ====================

  Future<Map<String, dynamic>> processPaymentFIFO({
    required String appartementId,
    required String coproprietaireId,
    required String coproprietaireNom,
    required double montant,
    required String modePaiement,
    String? reference,
    String? description,
    // Paramètres pour chèque
    String? numCheque,
    String? banqueEmettrice,
    String? dateCheque,
    String? chequeImageUrl,
    // Paramètres avancés pour chèque
    String? agence,
    String? titulaireCompte,
    String? numeroCompte,
    String? aLOrdreDe,
    String? lieuEmission,
    String? montantLettres,
  }) async {
    final batch = _firestore.batch();
    final now = DateTime.now();
    final referenceFinal = reference ?? _generateReference();
    final String dateStr = now.toIso8601String().split('T').first;
    final String dateSolde = dateStr;

    try {
      debugPrint('🟢 === DÉBUT PAIEMENT FIFO ===');
      debugPrint('💰 Montant: $montant DT');
      debugPrint('👤 Copropriétaire: $coproprietaireNom');
      debugPrint('🏠 Appartement: $appartementId');
      debugPrint('💳 Mode: $modePaiement');

      // Récupérer les dettes non payées
      final dettesSnapshot = await _firestore
          .collection('dettes')
          .where('appartementId', isEqualTo: appartementId)
          .get();

      List<Map<String, dynamic>> dettesList = [];
      for (var doc in dettesSnapshot.docs) {
        final data = doc.data();
        final statut = data['statut'] as String? ?? '';
        if (statut != 'PAYEE') {
          dettesList.add({
            'id': doc.id,
            'annee': (data['annee'] as num?)?.toInt() ?? 0,
            'mois': (data['mois'] as num?)?.toInt() ?? 0,
            'montant_original': (data['montant_original'] as num?)?.toDouble() ?? 0,
            'montant_restant': (data['montant_restant'] as num?)?.toDouble() ?? 0,
            'montant_paye': (data['montant_paye'] as num?)?.toDouble() ?? 0,
          });
        }
      }

      dettesList.sort((a, b) {
        final yearCompare = a['annee'].compareTo(b['annee']);
        if (yearCompare != 0) return yearCompare;
        return a['mois'].compareTo(b['mois']);
      });

      debugPrint('📋 Dettes impayées: ${dettesList.length}');

      double montantRestant = montant;
      final List<Map<String, dynamic>> allocationDetails = [];
      final List<Map<String, dynamic>> monthsCovered = [];

      int ordre = 1;
      for (var dette in dettesList) {
        if (montantRestant <= 0.01) break;

        final double montantRestantDette = dette['montant_restant'] as double;
        final int annee = dette['annee'] as int;
        final int mois = dette['mois'] as int;
        final String detteId = dette['id'] as String;
        final double montantOriginal = dette['montant_original'] as double;

        final double montantAlloue = montantRestant >= montantRestantDette
            ? montantRestantDette
            : montantRestant;

        final double nouveauPaye = (dette['montant_paye'] as double) + montantAlloue;
        final double nouveauRestant = montantRestantDette - montantAlloue;
        final String nouveauStatut = nouveauRestant <= 0.01 ? 'PAYEE' : 'PARTIELLE';
        final bool estComplet = nouveauStatut == 'PAYEE';

        allocationDetails.add({
          'ordre': ordre,
          'montant': montantAlloue,
          'mois': mois,
          'annee': annee,
          'detteId': detteId,
        });

        monthsCovered.add({
          'month': mois,
          'year': annee,
          'amountPaid': montantAlloue,
          'expectedAmount': montantOriginal,
          'isFull': estComplet,
        });

        batch.update(_firestore.collection('dettes').doc(detteId), {
          'montant_paye': nouveauPaye,
          'montant_restant': nouveauRestant,
          'statut': nouveauStatut,
          if (nouveauStatut == 'PAYEE') 'date_solde': dateSolde,
          'updated_at': FieldValue.serverTimestamp(),
        });

        montantRestant -= montantAlloue;
        ordre++;
      }

      final String paymentId = _firestore.collection('paiements').doc().id;
      final status = montantRestant <= 0.01 ? 'paid' : 'partial';

      final Map<String, dynamic> paymentData = {
        'id': paymentId,
        'reference': referenceFinal,
        'amount': montant,
        'montant': montant,
        'modePaiement': modePaiement,
        'appartementId': appartementId,
        'coproprietaireId': coproprietaireId,
        'coproprietaireNom': coproprietaireNom,
        'datePaiement': Timestamp.fromDate(now),
        'date': dateStr,
        'status': status,
        'mois': now.month,
        'annee': now.year,
        'label': 'Paiement - $dateStr',
        'description': description ?? '',
        'category': 'Charges courantes',
        'type': 'charge',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'allocationDetails': allocationDetails,
        'monthsCovered': monthsCovered,
        'montantRestantApresPaiement': montantRestant,
      };

      // Ajout des informations de chèque
      if (modePaiement == 'cheque') {
        final Map<String, dynamic> checkInfoData = {
          'numeroCheque': numCheque?.trim() ?? '',
          'banque': banqueEmettrice?.trim() ?? '',
          'agence': agence?.trim() ?? '',
          'titulaireCompte': titulaireCompte?.trim() ?? '',
          'numeroCompte': numeroCompte?.trim() ?? '',
          'dateEmission': dateCheque?.trim() ?? '',
          'dateExpiration': '',
          'montantLettres': montantLettres?.trim() ?? '',
          'lieuEmission': lieuEmission?.trim() ?? '',
          'aLOrdreDe': aLOrdreDe?.trim() ?? '',
        };

        if (montant > 0) {
          checkInfoData['montant'] = montant;
        }

        if (chequeImageUrl != null && chequeImageUrl.isNotEmpty) {
          checkInfoData['imageUrl'] = chequeImageUrl;
        }

        checkInfoData['scannedAt'] = Timestamp.fromDate(now);

        paymentData['checkInfo'] = checkInfoData;
      }

      batch.set(_firestore.collection('paiements').doc(paymentId), paymentData);

      for (int i = 0; i < allocationDetails.length; i++) {
        final allocRef = _firestore.collection('paiement_allocations').doc();
        batch.set(allocRef, {
          'id': allocRef.id,
          'paiementId': paymentId,
          'detteId': allocationDetails[i]['detteId'],
          'montant_alloue': allocationDetails[i]['montant'],
          'ordre_priorite': allocationDetails[i]['ordre'],
          'date_allocation': Timestamp.fromDate(now),
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();
      await _updateAllCaches();

      debugPrint('🟢 === FIN PAIEMENT FIFO ===');

      return {
        'success': true,
        'paymentId': paymentId,
        'reference': referenceFinal,
        'montantPaye': montant - montantRestant,
        'montantRestant': montantRestant,
        'moisPayes': monthsCovered.map((m) => ({
          'mois': m['month'],
          'annee': m['year'],
          'montantPaye': m['amountPaid'],
          'estComplet': m['isFull'],
        })).toList(),
        'allocationDetails': allocationDetails,
        'message': 'Paiement effectué avec succès',
      };
    } catch (e, stackTrace) {
      debugPrint('❌ Erreur processPaymentFIFO: $e');
      debugPrint(stackTrace.toString());
      return {
        'success': false,
        'error': e.toString(),
        'message': 'Erreur lors du paiement: ${e.toString()}',
      };
    }
  }

  // ==================== MISE À JOUR CACHE ====================

  Future<void> _updateAllCaches() async {
    await Future.wait([
      _updateDettesCache(),
      _updatePaymentsCache(),
      _updateAppartementsCache(),
    ]);
    _lastCacheUpdate = DateTime.now();
    debugPrint('✅ Tous les caches mis à jour');
  }

  Future<void> _updateDettesCache() async {
    try {
      final snapshot = await _firestore.collection('dettes').get();
      _dettesCache = snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          ...data,
          'montant_restant': (data['montant_restant'] as num?)?.toDouble() ?? 0,
          'montant_paye': (data['montant_paye'] as num?)?.toDouble() ?? 0,
          'montant_original': (data['montant_original'] as num?)?.toDouble() ?? 0,
          'appartementId': data['appartementId']?.toString() ?? '',
        };
      }).toList();
      debugPrint('✅ Cache dettes: ${_dettesCache.length} dettes');
    } catch (e) {
      debugPrint('❌ Erreur mise à jour cache dettes: $e');
    }
  }

  Future<void> _updatePaymentsCache() async {
    try {
      final snapshot = await _firestore.collection('paiements').get();
      _paymentsCache = snapshot.docs.map((doc) => PaymentModel.fromFirestore(doc)).toList();
      debugPrint('✅ Cache paiements: ${_paymentsCache.length} paiements');
    } catch (e) {
      debugPrint('❌ Erreur mise à jour cache paiements: $e');
    }
  }

  Future<void> _updateAppartementsCache() async {
    try {
      final snapshot = await _firestore.collection('appartements').get();
      _appartementsCache = [];
      for (var doc in snapshot.docs) {
        final data = doc.data();
        _appartementsCache.add(AppartementWithDebt(
          id: doc.id,
          numero: data['numero']?.toString() ?? 'N/A',
          coproprietaireNom: data['coproprietaireNom']?.toString() ?? 'Inconnu',
          coproprietaireId: data['coproprietaireId']?.toString() ?? '',
          chargeMensuelle: (data['chargeMensuelle'] as num?)?.toDouble() ?? 0,
          dateDebutCharges: data['dateDebutCharges'] is Timestamp
              ? (data['dateDebutCharges'] as Timestamp).toDate()
              : null,
        ));
      }
      debugPrint('✅ Cache appartements: ${_appartementsCache.length} appartements');
    } catch (e) {
      debugPrint('❌ Erreur mise à jour cache appartements: $e');
    }
  }

  // ==================== READ AVEC CACHE ====================

  Future<List<AppartementWithDebt>> getAllAppartementsWithOwners({
    required String userId,
    required String userRole,
    bool forceRefresh = false,
  }) async {
    try {
      if (!forceRefresh && hasCache) {
        debugPrint('📦 Utilisation du cache pour les appartements');
        return _appartementsCache;
      }

      debugPrint('🔄 Chargement depuis Firestore...');

      final appartementsSnapshot = await _firestore
          .collection('appartements')
          .get();

      final userAptSnapshot = await _firestore
          .collection('user_appartements')
          .where('actif', isEqualTo: true)
          .get();

      final Map<String, String> aptToUserId = {};
      final Map<String, String> aptToUserName = {};

      for (var doc in userAptSnapshot.docs) {
        final data = doc.data();
        final aptId = data['appartementId'] as String? ?? '';
        final userAptId = data['userId'] as String? ?? '';
        final userName = data['userName'] as String? ?? '';

        if (aptId.isNotEmpty && userAptId.isNotEmpty) {
          aptToUserId[aptId] = userAptId;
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
          final usersSnapshot = await _firestore
              .collection('users')
              .where(FieldPath.documentId, whereIn: batch)
              .get();

          for (var doc in usersSnapshot.docs) {
            final data = doc.data();
            final name = _getString(data, 'fullname') != ''
                ? _getString(data, 'fullname')
                : (_getString(data, 'name') != ''
                ? _getString(data, 'name')
                : (_getString(data, 'userName') != ''
                ? _getString(data, 'userName')
                : 'Inconnu'));
            userNames[doc.id] = name;
          }
        }
      }

      final List<AppartementWithDebt> appartements = [];

      for (var doc in appartementsSnapshot.docs) {
        final data = doc.data();
        final aptId = doc.id;
        final userIdApt = aptToUserId[aptId] ?? '';

        String coproprietaireNom = aptToUserName[aptId] ?? 'Inconnu';
        if (userIdApt.isNotEmpty && userNames.containsKey(userIdApt)) {
          coproprietaireNom = userNames[userIdApt]!;
        }

        final isAdmin = userRole == 'ADMIN' || userRole == 'PRESIDENT' || userRole == 'TRESORIER';

        if (isAdmin || userIdApt == userId) {
          appartements.add(AppartementWithDebt(
            id: aptId,
            numero: _getString(data, 'numero').isNotEmpty ? _getString(data, 'numero') : 'N/A',
            coproprietaireNom: coproprietaireNom,
            coproprietaireId: userIdApt,
            chargeMensuelle: _getDouble(data, 'chargeMensuelle'),
            dateDebutCharges: _getDateTime(data, 'dateDebutCharges'),
          ));
        }
      }

      _appartementsCache = appartements;
      await _updateDettesCache();
      await _updatePaymentsCache();
      _lastCacheUpdate = DateTime.now();

      debugPrint('✅ ${appartements.length} appartements chargés');
      return appartements;
    } catch (e) {
      debugPrint('❌ Erreur getAllAppartementsWithOwners: $e');
      return _appartementsCache;
    }
  }

  Future<List<PaymentModel>> getAllPayments({bool forceRefresh = false}) async {
    if (!forceRefresh && _paymentsCache.isNotEmpty) {
      debugPrint('📦 Utilisation du cache paiements: ${_paymentsCache.length}');
      return _paymentsCache;
    }

    try {
      final snapshot = await _firestore.collection('paiements').get();
      _paymentsCache = snapshot.docs.map((doc) => PaymentModel.fromFirestore(doc)).toList();
      debugPrint('✅ ${_paymentsCache.length} paiements chargés');
      return _paymentsCache;
    } catch (e) {
      debugPrint('❌ Erreur getAllPayments: $e');
      return _paymentsCache;
    }
  }

  Future<List<Map<String, dynamic>>> getAllDettes({bool forceRefresh = false}) async {
    if (!forceRefresh && _dettesCache.isNotEmpty) {
      debugPrint('📦 Utilisation du cache dettes: ${_dettesCache.length}');
      return _dettesCache;
    }

    await _updateDettesCache();
    return _dettesCache;
  }

  Future<List<PaymentModel>> getPaymentsForAppartement(String appartementId) async {
    try {
      final cachedPayments = _paymentsCache
          .where((p) => p.appartementId == appartementId)
          .toList();

      if (cachedPayments.isNotEmpty) {
        debugPrint('📦 Cache: ${cachedPayments.length} paiements pour $appartementId');
        return cachedPayments;
      }

      final snapshot = await _firestore
          .collection('paiements')
          .where('appartementId', isEqualTo: appartementId)
          .orderBy('datePaiement', descending: true)
          .get();

      return snapshot.docs.map((doc) => PaymentModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('❌ Erreur getPaymentsForAppartement: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getMonthsStatusForAppartement(String appartementId) async {
    final DateTime now = DateTime.now();
    final int currentMonth = now.month;
    final int currentYear = now.year;

    final dettesSnapshot = await _firestore
        .collection('dettes')
        .where('appartementId', isEqualTo: appartementId)
        .get();

    final paymentsSnapshot = await _firestore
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
        final montantDu = _getDouble(data, 'montant_original');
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
      }

      for (var alloc in allocationDetails) {
        if (alloc is Map<String, dynamic>) {
          final mois = _getInt(alloc, 'mois');
          final annee = _getInt(alloc, 'annee');
          final key = '${annee}_${mois}';
          final montantPaye = _getDouble(alloc, 'montant');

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
                {'montant': montantPaye, 'reference': reference, 'date': dateStr}
              ],
            };
          }
        }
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
      final montantPaye = (month['montantPaye'] as num?)?.toDouble() ?? 0;
      final montantDu = (month['montantDu'] as num?)?.toDouble() ?? 0;
      month['estComplet'] = montantPaye >= montantDu - 0.01;
      month['ordre'] = i + 1;
    }

    return monthsList;
  }

  // ==================== UPDATE / DELETE ====================

  Future<Map<String, dynamic>> updatePayment({
    required String paymentId,
    double? montant,
    String? status,
    String? modePaiement,
    String? numCheque,
    String? banqueEmettrice,
    String? dateCheque,
    String? agence,
    String? titulaireCompte,
    String? numeroCompte,
    String? aLOrdreDe,
    String? lieuEmission,
    String? montantLettres,
  }) async {
    try {
      final updateData = <String, dynamic>{};

      if (montant != null) {
        updateData['amount'] = montant;
        updateData['montant'] = montant;
      }
      if (status != null) updateData['status'] = status;
      if (modePaiement != null) updateData['modePaiement'] = modePaiement;

      if (numCheque != null || banqueEmettrice != null || dateCheque != null ||
          agence != null || titulaireCompte != null || numeroCompte != null ||
          aLOrdreDe != null || lieuEmission != null || montantLettres != null) {

        final doc = await _firestore.collection('paiements').doc(paymentId).get();
        final existingCheckInfo = doc.data()?['checkInfo'] as Map<String, dynamic>? ?? {};

        final updatedCheckInfo = {...existingCheckInfo};

        if (numCheque != null) updatedCheckInfo['numeroCheque'] = numCheque.trim();
        if (banqueEmettrice != null) updatedCheckInfo['banque'] = banqueEmettrice.trim();
        if (dateCheque != null) updatedCheckInfo['dateEmission'] = dateCheque;
        if (agence != null && agence.isNotEmpty) updatedCheckInfo['agence'] = agence;
        if (titulaireCompte != null && titulaireCompte.isNotEmpty) updatedCheckInfo['titulaireCompte'] = titulaireCompte;
        if (numeroCompte != null && numeroCompte.isNotEmpty) updatedCheckInfo['numeroCompte'] = numeroCompte;
        if (aLOrdreDe != null && aLOrdreDe.isNotEmpty) updatedCheckInfo['aLOrdreDe'] = aLOrdreDe;
        if (lieuEmission != null && lieuEmission.isNotEmpty) updatedCheckInfo['lieuEmission'] = lieuEmission;
        if (montantLettres != null && montantLettres.isNotEmpty) updatedCheckInfo['montantLettres'] = montantLettres;

        updateData['checkInfo'] = updatedCheckInfo;
      }

      updateData['updatedAt'] = FieldValue.serverTimestamp();

      await _firestore.collection('paiements').doc(paymentId).update(updateData);
      await _updatePaymentsCache();

      return {'success': true, 'message': 'Paiement mis à jour'};
    } catch (e) {
      debugPrint('❌ Erreur updatePayment: $e');
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> deletePayment(String paymentId) async {
    try {
      final paymentDoc = await _firestore.collection('paiements').doc(paymentId).get();
      if (!paymentDoc.exists) {
        return {'success': false, 'message': 'Paiement non trouvé'};
      }

      final paymentData = paymentDoc.data()!;
      final allocationDetails = paymentData['allocationDetails'] as List<dynamic>? ?? [];

      final batch = _firestore.batch();

      for (var allocation in allocationDetails) {
        final detteId = allocation['detteId'] as String?;
        final montantAlloue = (allocation['montant'] as num?)?.toDouble() ?? 0;

        if (detteId != null && montantAlloue > 0) {
          final detteDoc = await _firestore.collection('dettes').doc(detteId).get();
          if (detteDoc.exists) {
            final detteData = detteDoc.data()!;
            final montantRestantActuel = _getDouble(detteData, 'montant_restant');
            final montantPayeActuel = _getDouble(detteData, 'montant_paye');
            final ancienStatut = _getString(detteData, 'statut');

            batch.update(_firestore.collection('dettes').doc(detteId), {
              'montant_restant': montantRestantActuel + montantAlloue,
              'montant_paye': montantPayeActuel - montantAlloue,
              'statut': ancienStatut == 'PAYEE' ? 'PARTIELLE' : ancienStatut,
              'updated_at': FieldValue.serverTimestamp(),
            });
          }
        }
      }

      final allocations = await _firestore
          .collection('paiement_allocations')
          .where('paiementId', isEqualTo: paymentId)
          .get();

      for (var alloc in allocations.docs) {
        batch.delete(alloc.reference);
      }

      batch.delete(_firestore.collection('paiements').doc(paymentId));
      await batch.commit();

      await _updateAllCaches();

      return {'success': true, 'message': 'Paiement supprimé et dettes restaurées'};
    } catch (e) {
      debugPrint('❌ Erreur deletePayment: $e');
      return {'success': false, 'message': e.toString()};
    }
  }

  // ==================== STREAMS ====================

  Stream<List<PaymentModel>> streamPayments() {
    return _firestore.collection('paiements').snapshots().map((snapshot) {
      _paymentsCache = snapshot.docs.map((doc) => PaymentModel.fromFirestore(doc)).toList();
      return _paymentsCache;
    });
  }

  // ==================== SYNC ====================

  Future<void> forceSync() async {
    try {
      await _firestore.disableNetwork();
      await Future.delayed(const Duration(milliseconds: 500));
      await _firestore.enableNetwork();
      await _updateAllCaches();
      debugPrint('✅ Synchronisation forcée et caches mis à jour');
    } catch (e) {
      debugPrint('Erreur sync: $e');
    }
  }

  // ==================== UTILITAIRES ====================

  String formatCurrency(double amount) => '${amount.toStringAsFixed(3)} DT';

  String getMonthName(int month) {
    const months = [
      'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
      'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
    ];
    return months[month - 1];
  }

  String getModePaiementLabel(String mode) {
    switch (mode) {
      case 'carte': return 'Carte bancaire';
      case 'cheque': return 'Chèque';
      case 'especes': return 'Espèces';
      case 'virement': return 'Virement';
      default: return mode;
    }
  }

  String _generateReference() {
    final now = DateTime.now();
    return 'PAY-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.millisecondsSinceEpoch.toString().substring(6, 12)}';
  }

  // Helpers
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
}