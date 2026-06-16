import 'package:cloud_firestore/cloud_firestore.dart';

class ChargeVersionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Récupère l'historique des montants en lisant les dettes existantes
  /// Cette méthode utilise la structure existante des dettes pour reconstruire l'historique
  Future<List<ChargeVersion>> getHistoriqueMontants(String chargeId) async {
    try {
      final List<ChargeVersion> historique = [];

      // 1. Récupérer toutes les dettes pour cette charge
      final dettesSnapshot = await _firestore
          .collection('dettes')
          .where('chargeId', isEqualTo: chargeId)
          .orderBy('annee', descending: false)
          .orderBy('mois', descending: false)
          .get();

      if (dettesSnapshot.docs.isEmpty) {
        print('⚠️ Aucune dette trouvée pour la charge $chargeId');
        return _getFallbackHistorique(chargeId);
      }

      // 2. Grouper par montant et période pour détecter les changements
      final Map<String, VersionData> versionsMap = {};

      for (final doc in dettesSnapshot.docs) {
        final data = doc.data();
        final montant = (data['montant_original'] ?? 0).toDouble();
        final annee = data['annee'] ?? 0;
        final mois = data['mois'] ?? 0;
        final date = DateTime(annee, mois);
        
        final versionKey = montant.toString();
        
        if (!versionsMap.containsKey(versionKey)) {
          versionsMap[versionKey] = VersionData(
            montant: montant,
            dateDebut: date,
            dateFin: null,
          );
        } else {
          // Mettre à jour la date de fin
          final existing = versionsMap[versionKey]!;
          if (date.isBefore(existing.dateDebut)) {
            existing.dateDebut = date;
          }
          if (existing.dateFin == null || date.isAfter(existing.dateFin!)) {
            existing.dateFin = date;
          }
        }
      }

      // 3. Convertir en liste de versions
      for (final entry in versionsMap.entries) {
        final version = entry.value;
        historique.add(ChargeVersion(
          id: 'version_${version.montant}',
          chargeId: chargeId,
          montant: version.montant,
          dateDebut: version.dateDebut,
          dateFin: version.dateFin,
          motif: _genererMotif(version.montant, version.dateDebut),
          dureeMois: version.dateFin != null
              ? _calculerDureeMois(version.dateDebut, version.dateFin!)
              : null,
        ));
      }

      // 4. Trier par date (plus récent en premier)
      historique.sort((a, b) => b.dateDebut.compareTo(a.dateDebut));

      print('✅ ${historique.length} versions trouvées pour la charge $chargeId');
      return historique;
    } catch (e) {
      print('❌ Erreur getHistoriqueMontants: $e');
      return _getFallbackHistorique(chargeId);
    }
  }

  /// Récupère l'historique depuis la collection charge_versions si elle existe
  /// ou depuis les détails des charges
  Future<List<ChargeVersion>> getHistoriqueDepuisCharge(String chargeId) async {
    try {
      // Méthode 1: Essayer la collection charge_versions
      final versionsSnapshot = await _firestore
          .collection('charge_versions')
          .where('chargeId', isEqualTo: chargeId)
          .orderBy('dateDebut', descending: true)
          .get();

      if (versionsSnapshot.docs.isNotEmpty) {
        print('✅ Historique trouvé dans charge_versions: ${versionsSnapshot.docs.length} entrées');
        return versionsSnapshot.docs.map((doc) {
          final data = doc.data();
          return ChargeVersion(
            id: doc.id,
            chargeId: data['chargeId'] ?? '',
            montant: (data['montant'] ?? 0).toDouble(),
            dateDebut: (data['dateDebut'] as Timestamp).toDate(),
            dateFin: data['dateFin'] != null
                ? (data['dateFin'] as Timestamp).toDate()
                : null,
            motif: data['motif'],
            dureeMois: data['dureeMois'],
          );
        }).toList();
      }

      // Méthode 2: Lire depuis les détails de la charge
      final chargeDoc = await _firestore.collection('charges').doc(chargeId).get();
      if (!chargeDoc.exists) {
        return [];
      }

      final chargeData = chargeDoc.data()!;
      final List<ChargeVersion> historique = [];

      // Vérifier s'il y a un ancien montant stocké
      final ancienMontant = (chargeData['ancien_montant'] as num?)?.toDouble();
      final dateChangement = (chargeData['date_changement'] as Timestamp?)?.toDate();
      final montantActuel = (chargeData['montant'] ?? 0).toDouble();
      final dateDebut = (chargeData['date_debut'] as Timestamp?)?.toDate() ?? DateTime.now();

      // Ajouter l'ancienne version si elle existe
      if (ancienMontant != null && dateChangement != null) {
        historique.add(ChargeVersion(
          id: 'old_$chargeId',
          chargeId: chargeId,
          montant: ancienMontant,
          dateDebut: DateTime(dateChangement.year - 1, dateChangement.month, dateChangement.day),
          dateFin: dateChangement.subtract(const Duration(days: 1)),
          motif: chargeData['motif_changement'] ?? 'Montant initial',
          dureeMois: 12,
        ));
      }

      // Ajouter la version actuelle
      historique.add(ChargeVersion(
        id: 'current_$chargeId',
        chargeId: chargeId,
        montant: montantActuel,
        dateDebut: dateChangement ?? dateDebut,
        dateFin: null,
        motif: ancienMontant != null ? 'Changement de montant' : 'Montant actuel',
        dureeMois: null,
      ));

      if (historique.isNotEmpty) {
        print('✅ Historique reconstruit depuis charge: ${historique.length} entrées');
        return historique;
      }

      // Méthode 3: Utiliser les dettes comme fallback
      return await getHistoriqueMontants(chargeId);
    } catch (e) {
      print('❌ Erreur getHistoriqueDepuisCharge: $e');
      return _getFallbackHistorique(chargeId);
    }
  }

  /// Récupère le montant applicable à une date donnée
  Future<double> getMontantPourDate(String chargeId, DateTime date) async {
    try {
      // Chercher la version applicable à cette date
      final snapshot = await _firestore
          .collection('dettes')
          .where('chargeId', isEqualTo: chargeId)
          .where('annee', isEqualTo: date.year)
          .where('mois', isEqualTo: date.month)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        final data = snapshot.docs.first.data();
        return (data['montant_original'] ?? 0).toDouble();
      }

      // Fallback: chercher dans les versions
      final versions = await getHistoriqueDepuisCharge(chargeId);
      for (final version in versions) {
        if (version.dateDebut.isBefore(date) || version.dateDebut.isAtSameMomentAs(date)) {
          if (version.dateFin == null || date.isBefore(version.dateFin!)) {
            return version.montant;
          }
        }
      }

      return 0;
    } catch (e) {
      print('❌ Erreur getMontantPourDate: $e');
      return 0;
    }
  }

  /// Fallback quand aucune donnée n'est trouvée
  Future<List<ChargeVersion>> _getFallbackHistorique(String chargeId) async {
    try {
      // Récupérer la charge pour avoir le montant actuel
      final chargeDoc = await _firestore.collection('charges').doc(chargeId).get();
      if (chargeDoc.exists) {
        final data = chargeDoc.data()!;
        final montantActuel = (data['montant'] ?? 0).toDouble();
        final dateDebut = (data['date_debut'] as Timestamp?)?.toDate() ?? DateTime.now();
        
        return [
          ChargeVersion(
            id: 'current',
            chargeId: chargeId,
            montant: montantActuel,
            dateDebut: dateDebut,
            dateFin: null,
            motif: 'Montant actuel',
            dureeMois: null,
          ),
        ];
      }
      return [];
    } catch (e) {
      print('❌ Erreur _getFallbackHistorique: $e');
      return [];
    }
  }

  /// Génère un motif basé sur le montant et la date
  String _genererMotif(double montant, DateTime dateDebut) {
    const montantInitial = 60.0;
    if (montant == montantInitial) {
      return 'Montant initial';
    } else if (montant > montantInitial) {
      return 'Augmentation à partir de ${_formatDate(dateDebut)}';
    } else {
      return 'Modification à partir de ${_formatDate(dateDebut)}';
    }
  }

  /// Calcule la durée en mois entre deux dates
  int? _calculerDureeMois(DateTime debut, DateTime fin) {
    if (debut.isAfter(fin)) return null;
    final mois = (fin.year - debut.year) * 12 + (fin.month - debut.month) + 1;
    return mois;
  }

  /// Formate une date pour l'affichage
  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}

/// Classe utilitaire pour stocker les données de version
class VersionData {
  double montant;
  DateTime dateDebut;
  DateTime? dateFin;

  VersionData({
    required this.montant,
    required this.dateDebut,
    this.dateFin,
  });
}

/// Modèle de version de charge
class ChargeVersion {
  final String id;
  final String chargeId;
  final double montant;
  final DateTime dateDebut;
  final DateTime? dateFin;
  final String? motif;
  final int? dureeMois;

  ChargeVersion({
    required this.id,
    required this.chargeId,
    required this.montant,
    required this.dateDebut,
    this.dateFin,
    this.motif,
    this.dureeMois,
  });

  String get formattedMontant => '${montant.toStringAsFixed(2)} DT';
  String get formattedDateDebut => _formatDate(dateDebut);
  String get formattedDateFin => dateFin != null ? _formatDate(dateFin!) : '...';

  String get periodeLabel {
    if (dateFin == null) return 'Depuis le ${_formatDate(dateDebut)}';
    return 'Du ${_formatDate(dateDebut)} au ${_formatDate(dateFin!)}';
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}