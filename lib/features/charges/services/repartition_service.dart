import 'package:cloud_firestore/cloud_firestore.dart';

class RepartitionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Récupère la répartition d'une charge pour un mois donné
  Future<List<RepartitionItem>> getRepartitionParMois(
    String chargeId,
    int annee,
    int mois,
  ) async {
    try {
      // Récupérer toutes les dettes pour cette charge, cette période
      final snapshot = await _firestore
          .collection('dettes')
          .where('chargeId', isEqualTo: chargeId)
          .where('annee', isEqualTo: annee)
          .where('mois', isEqualTo: mois)
          .get();

      final List<RepartitionItem> repartitions = [];

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final coproprietaireId = data['coproprietaireId'] ?? '';
        final appartementId = data['appartementId'] ?? '';

        // Récupérer le nom du copropriétaire
        String nomCoproprietaire = 'Inconnu';
        try {
          final userDoc =
              await _firestore.collection('users').doc(coproprietaireId).get();
          if (userDoc.exists) {
            final userData = userDoc.data()!;
            nomCoproprietaire = userData['fullName'] ??
                userData['name'] ??
                userData['email'] ??
                'Inconnu';
          }
        } catch (e) {
          print('Erreur chargement user: $e');
        }

        // Récupérer le numéro d'appartement
        String numeroAppartement = '';
        try {
          final aptDoc = await _firestore
              .collection('appartements')
              .doc(appartementId)
              .get();
          if (aptDoc.exists) {
            final aptData = aptDoc.data()!;
            numeroAppartement = aptData['numero']?.toString() ?? '';
          }
        } catch (e) {
          print('Erreur chargement appartement: $e');
        }

        repartitions.add(RepartitionItem(
          coproprietaireId: coproprietaireId,
          nomCoproprietaire: nomCoproprietaire,
          appartementId: appartementId,
          numeroAppartement: numeroAppartement,
          montantDu: (data['montant_original'] ?? 0).toDouble(),
          montantPaye: (data['montant_paye'] ?? 0).toDouble(),
          montantRestant: (data['montant_restant'] ?? 0).toDouble(),
          statut: data['statut'] ?? 'IMPAYEE',
        ));
      }

      // Trier par nom
      repartitions
          .sort((a, b) => a.nomCoproprietaire.compareTo(b.nomCoproprietaire));

      return repartitions;
    } catch (e) {
      print('❌ Erreur getRepartitionParMois: $e');
      return [];
    }
  }

  /// Récupère le résumé de répartition pour une charge (tous mois confondus)
  Future<RepartitionResume> getRepartitionResume(String chargeId) async {
    try {
      final snapshot = await _firestore
          .collection('dettes')
          .where('chargeId', isEqualTo: chargeId)
          .get();

      double totalDu = 0;
      double totalPaye = 0;
      double totalRestant = 0;
      final Map<String, double> parCoproprietaire = {};

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final coproId = data['coproprietaireId'] ?? 'inconnu';
        final montantDu = (data['montant_original'] ?? 0).toDouble();
        final montantPaye = (data['montant_paye'] ?? 0).toDouble();
        final montantRestant = (data['montant_restant'] ?? 0).toDouble();

        totalDu += montantDu;
        totalPaye += montantPaye;
        totalRestant += montantRestant;

        parCoproprietaire[coproId] =
            (parCoproprietaire[coproId] ?? 0) + montantRestant;
      }

      return RepartitionResume(
        totalDu: totalDu,
        totalPaye: totalPaye,
        totalRestant: totalRestant,
        parCoproprietaire: parCoproprietaire,
      );
    } catch (e) {
      print('❌ Erreur getRepartitionResume: $e');
      return RepartitionResume(
        totalDu: 0,
        totalPaye: 0,
        totalRestant: 0,
        parCoproprietaire: {},
      );
    }
  }
}

class RepartitionItem {
  final String coproprietaireId;
  final String nomCoproprietaire;
  final String appartementId;
  final String numeroAppartement;
  final double montantDu;
  final double montantPaye;
  final double montantRestant;
  final String statut;

  RepartitionItem({
    required this.coproprietaireId,
    required this.nomCoproprietaire,
    required this.appartementId,
    required this.numeroAppartement,
    required this.montantDu,
    required this.montantPaye,
    required this.montantRestant,
    required this.statut,
  });

  double get tauxPaiement =>
      montantDu > 0 ? (montantPaye / montantDu) * 100 : 0;
  String get formattedMontantDu => '${montantDu.toStringAsFixed(2)} DT';
  String get formattedMontantPaye => '${montantPaye.toStringAsFixed(2)} DT';
  String get formattedMontantRestant =>
      '${montantRestant.toStringAsFixed(2)} DT';
  bool get estPaye => montantRestant <= 0;
}

class RepartitionResume {
  final double totalDu;
  final double totalPaye;
  final double totalRestant;
  final Map<String, double> parCoproprietaire;

  RepartitionResume({
    required this.totalDu,
    required this.totalPaye,
    required this.totalRestant,
    required this.parCoproprietaire,
  });

  double get tauxRecouvrement => totalDu > 0 ? (totalPaye / totalDu) * 100 : 0;
  String get formattedTotalDu => '${totalDu.toStringAsFixed(2)} DT';
  String get formattedTotalPaye => '${totalPaye.toStringAsFixed(2)} DT';
  String get formattedTotalRestant => '${totalRestant.toStringAsFixed(2)} DT';
}
