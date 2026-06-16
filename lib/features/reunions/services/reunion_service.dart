import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../data/models/reunion_model.dart';

class ReunionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'reunions';

  Future<List<ReunionModel>> getAllReunions() async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .orderBy('date', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => ReunionModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      print('❌ Erreur getAllReunions: $e');
      return [];
    }
  }

  Future<ReunionModel?> getReunionById(String id) async {
    try {
      final doc = await _firestore.collection(_collection).doc(id).get();
      if (doc.exists) {
        return ReunionModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      print('❌ Erreur getReunionById: $e');
      return null;
    }
  }

  Future<List<ReunionModel>> getReunionsByStatut(ReunionStatut statut) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('statut', isEqualTo: _statutToString(statut))
          .orderBy('date', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => ReunionModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      print('❌ Erreur getReunionsByStatut: $e');
      return [];
    }
  }

  Future<ReunionModel> createReunion(ReunionModel reunion) async {
    final docData = {
      'titre': reunion.titre,
      'type': _typeToString(reunion.type),
      'statut': _statutToString(reunion.statut),
      'date': Timestamp.fromDate(reunion.date),
      'heureDebut': reunion.heureDebut,
      'heureFin': reunion.heureFin,
      'lieu': reunion.lieu,
      'description': reunion.description,
      'ordre_du_jour': reunion.ordreDuJour.map((p) => p.toMap()).toList(),
      'participants': reunion.participants.map((p) => p.toMap()).toList(),
      'quorum': reunion.quorum,
      'createdAt': FieldValue.serverTimestamp(),
    };

    final docRef = await _firestore.collection(_collection).add(docData);

    return ReunionModel(
      id: docRef.id,
      titre: reunion.titre,
      type: reunion.type,
      statut: reunion.statut,
      date: reunion.date,
      heureDebut: reunion.heureDebut,
      heureFin: reunion.heureFin,
      lieu: reunion.lieu,
      description: reunion.description,
      ordreDuJour: reunion.ordreDuJour,
      participants: reunion.participants,
      quorum: reunion.quorum,
      createdAt: DateTime.now(),
    );
  }

  Future<void> updateReunion(String id, Map<String, dynamic> data) async {
    data['updatedAt'] = FieldValue.serverTimestamp();
    await _firestore.collection(_collection).doc(id).update(data);
  }

  Future<void> changerStatut(String id, ReunionStatut nouveauStatut) async {
    await _firestore.collection(_collection).doc(id).update({
      'statut': _statutToString(nouveauStatut),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> ajouterPV(String id, String pvTexte, {String? pvUrl}) async {
    final updateData = {
      'pvTexte': pvTexte,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (pvUrl != null) {
      updateData['pvUrl'] = pvUrl;
    }
    await _firestore.collection(_collection).doc(id).update(updateData);
  }

  Future<void> supprimerReunion(String id) async {
    await _firestore.collection(_collection).doc(id).delete();
  }

  Future<Map<String, dynamic>> getReunionStats() async {
    final reunions = await getAllReunions();

    final now = DateTime.now();
    final reunionsAVenir = reunions
        .where(
            (r) => r.statut == ReunionStatut.planifiee && r.date.isAfter(now))
        .length;

    final reunionsEnCours =
        reunions.where((r) => r.statut == ReunionStatut.enCours).length;

    final reunionsTerminees =
        reunions.where((r) => r.statut == ReunionStatut.terminee).length;

    final reunionsAnnulees =
        reunions.where((r) => r.statut == ReunionStatut.annulee).length;

    ReunionModel? prochaineReunion;
    for (var r in reunions) {
      if (r.statut == ReunionStatut.planifiee && r.date.isAfter(now)) {
        if (prochaineReunion == null ||
            r.date.isBefore(prochaineReunion.date)) {
          prochaineReunion = r;
        }
      }
    }

    return {
      'total': reunions.length,
      'aVenir': reunionsAVenir,
      'enCours': reunionsEnCours,
      'terminees': reunionsTerminees,
      'annulees': reunionsAnnulees,
      'prochaine': prochaineReunion,
    };
  }

  String _typeToString(ReunionType type) {
    switch (type) {
      case ReunionType.agOrdinaire:
        return 'AG_ORDINAIRE';
      case ReunionType.agExtraordinaire:
        return 'AG_EXTRAORDINAIRE';
      case ReunionType.conseil:
        return 'CONSEIL';
      case ReunionType.technique:
        return 'TECHNIQUE';
      case ReunionType.autre:
        return 'AUTRE';
    }
  }

  String _statutToString(ReunionStatut statut) {
    switch (statut) {
      case ReunionStatut.planifiee:
        return 'PLANIFIEE';
      case ReunionStatut.enCours:
        return 'EN_COURS';
      case ReunionStatut.terminee:
        return 'TERMINEE';
      case ReunionStatut.annulee:
        return 'ANNULEE';
    }
  }
}
