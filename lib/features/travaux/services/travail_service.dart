import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:copro_mobile_app/data/models/travail_model.dart';

class TravailService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'travaux';

  // ── Lecture ───────────────────────────────────────────────────────────────

  Future<List<TravailModel>> getAllTravaux({
    String? residenceId,
    TravailStatut? statut,
    String? demandeurId,
  }) async {
    try {
      Query query = _firestore.collection(_collection);

      if (residenceId != null && residenceId.isNotEmpty) {
        query = query.where('residenceId', isEqualTo: residenceId);
      }
      if (statut != null) {
        query = query.where('statut', isEqualTo: _statutToString(statut));
      }
      if (demandeurId != null && demandeurId.isNotEmpty) {
        query = query.where('demandeurId', isEqualTo: demandeurId);
      }

      final snapshot =
          await query.orderBy('dateDemande', descending: true).get();
      return snapshot.docs
          .map((doc) => TravailModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      print('❌ Erreur getAllTravaux: $e');
      return [];
    }
  }

  Future<TravailModel?> getTravailById(String id) async {
    try {
      final doc = await _firestore.collection(_collection).doc(id).get();
      if (!doc.exists) return null;
      return TravailModel.fromFirestore(doc);
    } catch (e) {
      print('❌ Erreur getTravailById: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>> getStats({String? residenceId}) async {
    final travaux = await getAllTravaux(residenceId: residenceId);
    return {
      'total': travaux.length,
      'enAttente':
          travaux.where((t) => t.statut == TravailStatut.enAttente).length,
      'approuve':
          travaux.where((t) => t.statut == TravailStatut.approuve).length,
      'enCours': travaux.where((t) => t.statut == TravailStatut.enCours).length,
      'termine': travaux.where((t) => t.statut == TravailStatut.termine).length,
      'rejete': travaux.where((t) => t.statut == TravailStatut.rejete).length,
      'annule': travaux.where((t) => t.statut == TravailStatut.annule).length,
      'coutTotal':
          travaux.fold(0.0, (s, t) => s + (t.coutReel ?? t.coutEstime ?? 0)),
    };
  }

  // ── Création / Modification ───────────────────────────────────────────────

  Future<TravailModel> createTravail(TravailModel travail) async {
    final docRef =
        await _firestore.collection(_collection).add(travail.toMap());
    final created = await getTravailById(docRef.id);
    return created!;
  }

  Future<void> updateTravail(String id, Map<String, dynamic> data) async {
    data['updatedAt'] = FieldValue.serverTimestamp();
    await _firestore.collection(_collection).doc(id).update(data);
  }

  // ── Transitions de statut ─────────────────────────────────────────────────

  Future<void> approuverTravail({
    required String id,
    required String approbateurId,
    required String approbateurNom,
    double? coutEstime,
    DateTime? datePrevue,
  }) async {
    await _firestore.collection(_collection).doc(id).update({
      'statut': _statutToString(TravailStatut.approuve),
      'approbateurId': approbateurId,
      'approbateurNom': approbateurNom,
      'dateApprobation': FieldValue.serverTimestamp(),
      'coutEstime': coutEstime,
      'dateDebut': datePrevue != null ? Timestamp.fromDate(datePrevue) : null,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> rejeterTravail({
    required String id,
    required String approbateurId,
    required String approbateurNom,
    required String motif,
  }) async {
    await _firestore.collection(_collection).doc(id).update({
      'statut': _statutToString(TravailStatut.rejete),
      'approbateurId': approbateurId,
      'approbateurNom': approbateurNom,
      'dateApprobation': FieldValue.serverTimestamp(),
      'motifRejet': motif,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> demarrerTravail(String id) async {
    await _firestore.collection(_collection).doc(id).update({
      'statut': _statutToString(TravailStatut.enCours),
      'dateDebut': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> terminerTravail({
    required String id,
    required double coutReel,
    String? factureUrl,
    String? notes,
  }) async {
    await _firestore.collection(_collection).doc(id).update({
      'statut': _statutToString(TravailStatut.termine),
      'coutReel': coutReel,
      'factureUrl': factureUrl,
      'dateFin': FieldValue.serverTimestamp(),
      'notesPublic': notes,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> annulerTravail(String id, String motif) async {
    await _firestore.collection(_collection).doc(id).update({
      'statut': _statutToString(TravailStatut.annule),
      'motifRejet': motif,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ── Suppression ───────────────────────────────────────────────────────────

  Future<void> deleteTravail(String id) async {
    await _firestore.collection(_collection).doc(id).delete();
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  String _statutToString(TravailStatut statut) {
    switch (statut) {
      case TravailStatut.enAttente:
        return 'EN_ATTENTE';
      case TravailStatut.approuve:
        return 'APPROUVE';
      case TravailStatut.enCours:
        return 'EN_COURS';
      case TravailStatut.termine:
        return 'TERMINE';
      case TravailStatut.rejete:
        return 'REJETE';
      case TravailStatut.annule:
        return 'ANNULE';
      case TravailStatut.enAttenteFinancement:
        return 'EN_ATTENTE_FINANCEMENT';
      case TravailStatut.finance:
        return 'FINANCE';
    }
  }
}
