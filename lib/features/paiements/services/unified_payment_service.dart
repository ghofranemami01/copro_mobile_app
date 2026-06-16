import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class UnifiedPaymentService {
  static final UnifiedPaymentService _instance = UnifiedPaymentService._internal();
  factory UnifiedPaymentService() => _instance;
  UnifiedPaymentService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ==================== PAIEMENT FIFO ====================

  Future<Map<String, dynamic>> processPaymentFIFO({
    required String appartementId,
    required String coproprietaireId,
    required String coproprietaireNom,
    required double montant,
    required String modePaiement,
    String? reference,
    String? description,
    // Paramètres pour chèque (anciens)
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
      if (modePaiement == 'cheque') {
        debugPrint('📝 N° Chèque: $numCheque');
        debugPrint('🏦 Banque: $banqueEmettrice');
        debugPrint('📅 Date chèque: $dateCheque');
        debugPrint('🏢 Agence: $agence');
        debugPrint('👤 Titulaire: $titulaireCompte');
        debugPrint('🔢 RIB: $numeroCompte');
        debugPrint('👥 Bénéficiaire: $aLOrdreDe');
        debugPrint('📍 Lieu émission: $lieuEmission');
        debugPrint('✍️ Montant lettres: $montantLettres');
      }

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

      // Trier par date (plus ancienne d'abord)
      dettesList.sort((a, b) {
        final yearCompare = a['annee'].compareTo(b['annee']);
        if (yearCompare != 0) return yearCompare;
        return a['mois'].compareTo(b['mois']);
      });

      debugPrint('📋 Dettes impayées: ${dettesList.length}');
      for (var dette in dettesList) {
        debugPrint('  → ${_getMonthName(dette['mois'])} ${dette['annee']}: ${dette['montant_restant']} DT');
      }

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

        debugPrint('  ✅ Allocation #$ordre: ${montantAlloue.toStringAsFixed(3)} DT (${_getMonthName(mois)} $annee)');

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

        // Mettre à jour la dette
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

      // Créer le paiement
      final String paymentId = _firestore.collection('paiements').doc().id;
      final status = montantRestant <= 0.01 ? 'paid' : 'partial';

      // Construction du paymentData
      final Map<String, dynamic> paymentData = {
        'id': paymentId,
        'reference': referenceFinal,
        'amount': montant,
        'montant': montant,
        'modePaiement': modePaiement,
        'appartementId': appartementId,
        'coproprietaireId': coproprietaireId,
        'coproprietaireNom': coproprietaireNom,
        'payer': coproprietaireNom,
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

      // ✅ Ajout des informations de chèque (version améliorée avec tous les champs)
      if (modePaiement == 'cheque') {
        final Map<String, dynamic> checkInfoData = {
          'numCheque': numCheque?.trim() ?? '',
          'banqueEmettrice': banqueEmettrice?.trim() ?? '',
          'scannedAt': Timestamp.fromDate(now),
        };

        // Anciens champs
        if (dateCheque != null && dateCheque.isNotEmpty) {
          checkInfoData['dateCheque'] = dateCheque;
        }
        if (chequeImageUrl != null && chequeImageUrl.isNotEmpty) {
          checkInfoData['imageUrl'] = chequeImageUrl;
        }

        // ✅ Nouveaux champs pour l'extraction avancée
        if (agence != null && agence.isNotEmpty) {
          checkInfoData['agence'] = agence;
        }
        if (titulaireCompte != null && titulaireCompte.isNotEmpty) {
          checkInfoData['titulaireCompte'] = titulaireCompte;
        }
        if (numeroCompte != null && numeroCompte.isNotEmpty) {
          checkInfoData['numeroCompte'] = numeroCompte;
        }
        if (aLOrdreDe != null && aLOrdreDe.isNotEmpty) {
          checkInfoData['aLOrdreDe'] = aLOrdreDe;
        }
        if (lieuEmission != null && lieuEmission.isNotEmpty) {
          checkInfoData['lieuEmission'] = lieuEmission;
        }
        if (montantLettres != null && montantLettres.isNotEmpty) {
          checkInfoData['montantLettres'] = montantLettres;
        }

        paymentData['checkInfo'] = checkInfoData;
        paymentData['numCheque'] = numCheque?.trim() ?? '';
        paymentData['banqueEmettrice'] = banqueEmettrice?.trim() ?? '';
        if (dateCheque != null && dateCheque.isNotEmpty) {
          paymentData['dateCheque'] = dateCheque;
        }

        // ✅ Ajout des nouveaux champs au niveau racine pour faciliter les requêtes
        if (agence != null && agence.isNotEmpty) {
          paymentData['agence'] = agence;
        }
        if (numeroCompte != null && numeroCompte.isNotEmpty) {
          paymentData['numeroCompte'] = numeroCompte;
        }
        if (aLOrdreDe != null && aLOrdreDe.isNotEmpty) {
          paymentData['beneficiaire'] = aLOrdreDe;
        }
      }

      batch.set(_firestore.collection('paiements').doc(paymentId), paymentData);
      debugPrint('✅ Paiement créé: $paymentId');

      // Créer les allocations dans une collection séparée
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
      debugPrint('🟢 === FIN PAIEMENT FIFO ===');

      return {
        'success': true,
        'paymentId': paymentId,
        'reference': referenceFinal,
        'montantPaye': montant - montantRestant,
        'montantRestant': montantRestant,
        'moisPayes': monthsCovered.map((m) => {
          'mois': m['month'],
          'annee': m['year'],
          'montantPaye': m['amountPaid'],
          'estComplet': m['isFull'],
        }).toList(),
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

  String _getMonthName(int month) {
    const months = [
      'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
      'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
    ];
    return months[month - 1];
  }

  String _generateReference() {
    final now = DateTime.now();
    return 'PAY-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.millisecondsSinceEpoch.toString().substring(6, 12)}';
  }

  // ==================== READ ====================

  Future<List<Map<String, dynamic>>> getAllDettes() async {
    try {
      final snapshot = await _firestore.collection('dettes').get();
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          ...data,
          'montant_restant': (data['montant_restant'] as num? ?? 0).toDouble(),
        };
      }).toList();
    } catch (e) {
      debugPrint('❌ Erreur getAllDettes: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getAllPayments() async {
    try {
      final snapshot = await _firestore.collection('paiements').get();
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          ...data,
          'montant': (data['amount'] as num? ?? data['montant'] as num? ?? 0).toDouble(),
          'allocationDetails': data['allocationDetails'] ?? [],
          'monthsCovered': data['monthsCovered'] ?? [],
          'checkInfo': data['checkInfo'],
          'numCheque': data['numCheque'],
          'banqueEmettrice': data['banqueEmettrice'],
          'dateCheque': data['dateCheque'],
        };
      }).toList();
    } catch (e) {
      debugPrint('❌ Erreur getAllPayments: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>?> getPaymentById(String paymentId) async {
    try {
      final doc = await _firestore.collection('paiements').doc(paymentId).get();
      if (!doc.exists) return null;

      final data = doc.data()!;
      return {
        'id': doc.id,
        ...data,
        'montant': (data['amount'] as num? ?? data['montant'] as num? ?? 0).toDouble(),
        'allocationDetails': data['allocationDetails'] ?? [],
        'monthsCovered': data['monthsCovered'] ?? [],
        'checkInfo': data['checkInfo'],
      };
    } catch (e) {
      debugPrint('❌ Erreur getPaymentById: $e');
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getAllAppartements() async {
    try {
      final snapshot = await _firestore.collection('appartements').get();
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          ...data,
          'numero': data['numero']?.toString() ?? 'N/A',
          'coproprietaireNom': data['coproprietaireNom']?.toString() ?? 'Inconnu',
          'coproprietaireId': data['coproprietaireId']?.toString() ?? '',
        };
      }).toList();
    } catch (e) {
      debugPrint('❌ Erreur getAllAppartements: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getPaymentsByAppartement(String appartementId) async {
    try {
      final snapshot = await _firestore
          .collection('paiements')
          .where('appartementId', isEqualTo: appartementId)
          .orderBy('datePaiement', descending: true)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          ...data,
          'montant': (data['amount'] as num? ?? data['montant'] as num? ?? 0).toDouble(),
          'checkInfo': data['checkInfo'],
        };
      }).toList();
    } catch (e) {
      debugPrint('❌ Erreur getPaymentsByAppartement: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getPaymentsByCheckNumber(String numCheque) async {
    if (numCheque.isEmpty) return [];

    try {
      final snapshot = await _firestore
          .collection('paiements')
          .where('modePaiement', isEqualTo: 'cheque')
          .where('numCheque', isEqualTo: numCheque)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          ...data,
          'montant': (data['amount'] as num? ?? data['montant'] as num? ?? 0).toDouble(),
        };
      }).toList();
    } catch (e) {
      debugPrint('❌ Erreur getPaymentsByCheckNumber: $e');
      return [];
    }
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
    // ✅ Nouveaux paramètres pour l'édition avancée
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

        if (numCheque != null) {
          updateData['numCheque'] = numCheque.trim();
          updatedCheckInfo['numCheque'] = numCheque.trim();
        }
        if (banqueEmettrice != null) {
          updateData['banqueEmettrice'] = banqueEmettrice.trim();
          updatedCheckInfo['banqueEmettrice'] = banqueEmettrice.trim();
        }
        if (dateCheque != null) {
          updateData['dateCheque'] = dateCheque;
          updatedCheckInfo['dateCheque'] = dateCheque;
        }

        // ✅ Nouveaux champs
        if (agence != null && agence.isNotEmpty) {
          updatedCheckInfo['agence'] = agence;
          updateData['agence'] = agence;
        }
        if (titulaireCompte != null && titulaireCompte.isNotEmpty) {
          updatedCheckInfo['titulaireCompte'] = titulaireCompte;
        }
        if (numeroCompte != null && numeroCompte.isNotEmpty) {
          updatedCheckInfo['numeroCompte'] = numeroCompte;
          updateData['numeroCompte'] = numeroCompte;
        }
        if (aLOrdreDe != null && aLOrdreDe.isNotEmpty) {
          updatedCheckInfo['aLOrdreDe'] = aLOrdreDe;
          updateData['beneficiaire'] = aLOrdreDe;
        }
        if (lieuEmission != null && lieuEmission.isNotEmpty) {
          updatedCheckInfo['lieuEmission'] = lieuEmission;
        }
        if (montantLettres != null && montantLettres.isNotEmpty) {
          updatedCheckInfo['montantLettres'] = montantLettres;
        }

        updateData['checkInfo'] = updatedCheckInfo;
      }

      updateData['updatedAt'] = FieldValue.serverTimestamp();

      await _firestore.collection('paiements').doc(paymentId).update(updateData);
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
            final montantRestantActuel = (detteData['montant_restant'] as num?)?.toDouble() ?? 0;
            final montantPayeActuel = (detteData['montant_paye'] as num?)?.toDouble() ?? 0;
            final ancienStatut = detteData['statut'] as String? ?? 'PARTIELLE';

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

      return {'success': true, 'message': 'Paiement supprimé et dettes restaurées'};
    } catch (e) {
      debugPrint('❌ Erreur deletePayment: $e');
      return {'success': false, 'message': e.toString()};
    }
  }

  // ==================== STREAMS ====================

  Stream<List<Map<String, dynamic>>> streamPayments() {
    return _firestore.collection('paiements').snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          ...data,
          'montant': (data['amount'] as num? ?? data['montant'] as num? ?? 0).toDouble(),
          'allocationDetails': data['allocationDetails'] ?? [],
          'monthsCovered': data['monthsCovered'] ?? [],
          'checkInfo': data['checkInfo'],
          'numCheque': data['numCheque'],
          'banqueEmettrice': data['banqueEmettrice'],
          'dateCheque': data['dateCheque'],
        };
      }).toList();
    });
  }

  Stream<List<Map<String, dynamic>>> streamPaymentsByAppartement(String appartementId) {
    return _firestore
        .collection('paiements')
        .where('appartementId', isEqualTo: appartementId)
        .orderBy('datePaiement', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          ...data,
          'montant': (data['amount'] as num? ?? data['montant'] as num? ?? 0).toDouble(),
          'checkInfo': data['checkInfo'],
        };
      }).toList();
    });
  }

  Stream<Map<String, dynamic>?> streamPayment(String paymentId) {
    return _firestore.collection('paiements').doc(paymentId).snapshots().map((doc) {
      if (!doc.exists) return null;
      final data = doc.data()!;
      return {
        'id': doc.id,
        ...data,
        'montant': (data['amount'] as num? ?? data['montant'] as num? ?? 0).toDouble(),
        'checkInfo': data['checkInfo'],
      };
    });
  }

  // ==================== SYNC ====================

  Future<void> forceSync() async {
    try {
      await _firestore.disableNetwork();
      await Future.delayed(const Duration(milliseconds: 500));
      await _firestore.enableNetwork();
      debugPrint('✅ Synchronisation forcée');
    } catch (e) {
      debugPrint('Erreur sync: $e');
    }
  }

  // ==================== UTILITAIRES ====================

  String formatCurrency(double amount) => '${amount.toStringAsFixed(3)} DT';
  String getMonthName(int month) => _getMonthName(month);

  bool isCheckPayment(Map<String, dynamic> payment) {
    return payment['modePaiement'] == 'cheque';
  }

  Map<String, dynamic>? getCheckInfo(Map<String, dynamic> payment) {
    if (!isCheckPayment(payment)) return null;
    return payment['checkInfo'] as Map<String, dynamic>?;
  }

  String? getCheckNumber(Map<String, dynamic> payment) {
    final checkInfo = getCheckInfo(payment);
    if (checkInfo != null) {
      return checkInfo['numCheque'] as String?;
    }
    return payment['numCheque'] as String?;
  }

  String? getCheckBank(Map<String, dynamic> payment) {
    final checkInfo = getCheckInfo(payment);
    if (checkInfo != null) {
      return checkInfo['banqueEmettrice'] as String?;
    }
    return payment['banqueEmettrice'] as String?;
  }

  String? getCheckDate(Map<String, dynamic> payment) {
    final checkInfo = getCheckInfo(payment);
    if (checkInfo != null) {
      return checkInfo['dateCheque'] as String?;
    }
    return payment['dateCheque'] as String?;
  }

  // ✅ Nouveaux getters pour l'extraction avancée
  String? getCheckAgence(Map<String, dynamic> payment) {
    final checkInfo = getCheckInfo(payment);
    if (checkInfo != null) {
      return checkInfo['agence'] as String?;
    }
    return payment['agence'] as String?;
  }

  String? getCheckTitulaire(Map<String, dynamic> payment) {
    final checkInfo = getCheckInfo(payment);
    if (checkInfo != null) {
      return checkInfo['titulaireCompte'] as String?;
    }
    return null;
  }

  String? getCheckNumeroCompte(Map<String, dynamic> payment) {
    final checkInfo = getCheckInfo(payment);
    if (checkInfo != null) {
      return checkInfo['numeroCompte'] as String?;
    }
    return payment['numeroCompte'] as String?;
  }

  String? getCheckBeneficiaire(Map<String, dynamic> payment) {
    final checkInfo = getCheckInfo(payment);
    if (checkInfo != null) {
      return checkInfo['aLOrdreDe'] as String?;
    }
    return payment['beneficiaire'] as String?;
  }
}