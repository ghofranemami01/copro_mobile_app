import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../reunions/services/reunion_service.dart';
import 'package:copro_mobile_app/data/models/vote_model.dart';
import '../../notifications/services/notification_service.dart';

class VoteService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _votesCollection = 'votes';
  final String _sessionsCollection = 'vote_sessions';

  // ==========================================================================
  // GESTION DES SESSIONS
  // ==========================================================================

  Future<VoteSessionModel?> getSessionById(String sessionId) async {
    try {
      final doc =
          await _firestore.collection(_sessionsCollection).doc(sessionId).get();
      if (doc.exists) {
        return VoteSessionModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('Erreur getSessionById: $e');
      return null;
    }
  }

  Future<List<VoteSessionModel>> getSessionsByReunion(String reunionId) async {
    try {
      final snapshot = await _firestore
          .collection(_sessionsCollection)
          .where('reunionId', isEqualTo: reunionId)
          .orderBy('dateOuverture', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => VoteSessionModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      if (kDebugMode) print('Erreur getSessionsByReunion: $e');
      return [];
    }
  }

  Future<List<VoteSessionModel>> getAllSessions() async {
    try {
      final snapshot = await _firestore
          .collection(_sessionsCollection)
          .orderBy('dateOuverture', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => VoteSessionModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      if (kDebugMode) print('Erreur getAllSessions: $e');
      return [];
    }
  }

  Future<VoteSessionModel> createSession({
    required String reunionId,
    required String reunionTitre,
    required String pointOdjId,
    required String pointOdjTitre,
    String? description,
    int quorumRequis = 50,
    required String createdBy,
    required String createdByName,
  }) async {
    final now = DateTime.now();

    final payload = {
      'reunionId': reunionId,
      'reunionTitre': reunionTitre,
      'pointOdjId': pointOdjId,
      'pointOdjTitre': pointOdjTitre,
      if (description != null && description.trim().isNotEmpty)
        'description': description.trim(),
      'dateOuverture': Timestamp.fromDate(now),
      'statut': 'OUVERT',
      'quorumRequis': quorumRequis,
      'quorumAtteint': false,
      'resultats': <Map<String, dynamic>>[],
      'createdBy': createdBy,
      'createdByName': createdByName,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    final docRef =
        await _firestore.collection(_sessionsCollection).add(payload);

    return VoteSessionModel(
      id: docRef.id,
      reunionId: reunionId,
      reunionTitre: reunionTitre,
      pointOdjId: pointOdjId,
      pointOdjTitre: pointOdjTitre,
      description: description,
      dateOuverture: now,
      statut: VoteStatut.ouvert,
      quorumRequis: quorumRequis,
      quorumAtteint: false,
      resultats: const [],
      createdBy: createdBy,
      createdByName: createdByName,
      createdAt: now,
    );
  }

  // ==========================================================================
  // GESTION DES VOTES
  // ==========================================================================

  Future<List<VoteModel>> getVotesBySession(String sessionId) async {
    try {
      final snapshot = await _firestore
          .collection(_votesCollection)
          .where('sessionId', isEqualTo: sessionId)
          .get();

      return snapshot.docs.map((doc) => VoteModel.fromFirestore(doc)).toList();
    } catch (e) {
      if (kDebugMode) print('Erreur getVotesBySession: $e');
      return [];
    }
  }

  Future<VoteModel?> getVoteByUserAndSession(
      String userId, String sessionId) async {
    try {
      final snapshot = await _firestore
          .collection(_votesCollection)
          .where('userId', isEqualTo: userId)
          .where('sessionId', isEqualTo: sessionId)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        return VoteModel.fromFirestore(snapshot.docs.first);
      }
      return null;
    } catch (e) {
      if (kDebugMode) print('Erreur getVoteByUserAndSession: $e');
      return null;
    }
  }

  Future<List<VoteModel>> getHistoriqueVotesByUser(String userId,
      {int limit = 50}) async {
    try {
      final snapshot = await _firestore
          .collection(_votesCollection)
          .where('userId', isEqualTo: userId)
          .orderBy('dateVote', descending: true)
          .limit(limit)
          .get();

      return snapshot.docs.map((doc) => VoteModel.fromFirestore(doc)).toList();
    } catch (e) {
      if (kDebugMode) print('Erreur getHistoriqueVotesByUser: $e');
      return [];
    }
  }

  Future<VoteModel> voter({
    required String sessionId,
    required String reunionId,
    required String pointOdjId,
    required String pointOdjTitre,
    required VoteType type,
    required String userId,
    required String userName,
    String? userEmail,
    String? appartementId,
  }) async {
    final session = await getSessionById(sessionId);
    if (session == null) {
      throw Exception('Session de vote introuvable');
    }
    if (!session.estOuvert) {
      throw Exception('Cette session de vote est fermee');
    }

    final voteExistant = await getVoteByUserAndSession(userId, sessionId);
    if (voteExistant != null) {
      throw Exception('Vous avez deja vote pour cette session');
    }

    final now = DateTime.now();
    final voteData = {
      'sessionId': sessionId,
      'reunionId': reunionId,
      'pointOdjId': pointOdjId,
      'pointOdjTitre': pointOdjTitre,
      'type': _voteTypeToString(type),
      'userId': userId,
      'userName': userName,
      if (userEmail != null) 'userEmail': userEmail,
      if (appartementId != null) 'appartementId': appartementId,
      'dateVote': Timestamp.fromDate(now),
      'createdAt': FieldValue.serverTimestamp(),
    };

    final docRef = await _firestore.collection(_votesCollection).add(voteData);

    return VoteModel(
      id: docRef.id,
      sessionId: sessionId,
      reunionId: reunionId,
      pointOdjId: pointOdjId,
      pointOdjTitre: pointOdjTitre,
      type: type,
      userId: userId,
      userName: userName,
      userEmail: userEmail,
      appartementId: appartementId,
      dateVote: now,
      createdAt: now,
    );
  }

  Future<VoteModel> modifierVote(
      String voteId, VoteType nouveauType, String userId) async {
    final voteRef = _firestore.collection(_votesCollection).doc(voteId);
    final voteDoc = await voteRef.get();

    if (!voteDoc.exists) {
      throw Exception('Vote introuvable');
    }

    final vote = VoteModel.fromFirestore(voteDoc);

    if (vote.userId != userId) {
      throw Exception('Vous ne pouvez modifier que votre propre vote');
    }

    final session = await getSessionById(vote.sessionId);
    if (session == null || !session.estOuvert) {
      throw Exception('Cette session de vote est fermee');
    }

    await voteRef.update({
      'type': _voteTypeToString(nouveauType),
      'dateVote': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return vote.copyWith(
      type: nouveauType,
      dateVote: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }

  // ==========================================================================
  // ACTIONS SUR LES SESSIONS
  // ==========================================================================

  Future<VoteSessionModel> cloturerSession(
      String sessionId, String updatedBy) async {
    final session = await getSessionById(sessionId);
    if (session == null) {
      throw Exception('Session de vote introuvable');
    }

    // Calculer les votes et construire participantsVotes
    final votes = await getVotesBySession(sessionId);
    final reunionSvc = ReunionService();
    List<Map<String, dynamic>> participantsVotes = [];
    try {
      final reunion = await reunionSvc.getReunionById(session.reunionId);
      final participants = reunion?.participants ?? [];
      participantsVotes = participants.map((p) {
        final matches = votes.where((vv) => vv.userId == p.userId);
        final VoteModel? v = matches.isNotEmpty ? matches.first : null;
        return {
          'userId': p.userId,
          'nom': p.nom,
          'role': p.role,
          'vote': v != null ? _voteTypeToString(v.type) : 'ABSENT',
          'dateVote': v != null ? Timestamp.fromDate(v.dateVote) : null,
        };
      }).toList();
    } catch (e) {
      if (kDebugMode)
        print('[VoteService] Impossible de récupérer participants: $e');
    }

    final updateData = <String, dynamic>{
      'statut': 'FERME',
      'dateFermeture': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'participantsVotes': participantsVotes,
    };

    await _firestore
        .collection(_sessionsCollection)
        .doc(sessionId)
        .update(updateData);

    // Notifier les participants que les résultats sont disponibles
    try {
      final reunion = await reunionSvc.getReunionById(session.reunionId);
      final participantIds =
          reunion?.participants.map((p) => p.userId).toList() ?? [];
      await NotificationService().notifyResultatVote(
        sessionId: sessionId,
        reunionId: session.reunionId,
        titrePoint: session.pointOdjTitre,
        participantIds: participantIds,
      );
    } catch (e) {
      if (kDebugMode) print('[VoteService] Erreur notification résultats: $e');
    }

    final updatedSession = await getSessionById(sessionId);
    return updatedSession!;
  }

  Future<VoteSessionModel> modifierSession(
    String sessionId, {
    String? description,
    int? quorumRequis,
  }) async {
    final updateData = <String, dynamic>{};
    if (description != null) updateData['description'] = description;
    if (quorumRequis != null) updateData['quorumRequis'] = quorumRequis;
    updateData['updatedAt'] = FieldValue.serverTimestamp();

    await _firestore
        .collection(_sessionsCollection)
        .doc(sessionId)
        .update(updateData);

    final session = await getSessionById(sessionId);
    return session!;
  }

  // ==========================================================================
  // STATISTIQUES
  // ==========================================================================

  Future<VoteStatsModel> calculerStatsSession(String sessionId) async {
    final votes = await getVotesBySession(sessionId);
    final session = await getSessionById(sessionId);
    final quorumRequis = session?.quorumRequis ?? 50;

    return _calculerResultats(votes, quorumRequis);
  }

  VoteStatsModel _calculerResultats(List<VoteModel> votes, int quorumRequis) {
    final totalVotes = votes.length;
    final votesExprimes = votes.where((v) => v.type != VoteType.blanc).length;

    int pourCount = 0;
    int contreCount = 0;
    int abstentionCount = 0;
    int blancCount = 0;

    for (var vote in votes) {
      switch (vote.type) {
        case VoteType.pour:
          pourCount++;
          break;
        case VoteType.contre:
          contreCount++;
          break;
        case VoteType.abstention:
          abstentionCount++;
          break;
        case VoteType.blanc:
          blancCount++;
          break;
      }
    }

    final pourcentagePour =
        votesExprimes > 0 ? (pourCount / votesExprimes) * 100 : 0;
    final pourcentageContre =
        votesExprimes > 0 ? (contreCount / votesExprimes) * 100 : 0;
    final pourcentageAbstention =
        votesExprimes > 0 ? (abstentionCount / votesExprimes) * 100 : 0;
    final pourcentageBlanc =
        totalVotes > 0 ? (blancCount / totalVotes) * 100 : 0;

    final tauxParticipation =
        quorumRequis > 0 ? (totalVotes / quorumRequis) * 100 : 0;
    final quorumAtteint = totalVotes >= quorumRequis;

    return VoteStatsModel(
      totalVotants: totalVotes,
      totalVotesExprimes: votesExprimes,
      tauxParticipation: tauxParticipation.clamp(0, 100).toDouble(),
      quorumAtteint: quorumAtteint,
      resultats: {
        VoteType.pour: VoteResultatModel(
            type: VoteType.pour,
            count: pourCount,
            pourcentage: pourcentagePour.toDouble()),
        VoteType.contre: VoteResultatModel(
            type: VoteType.contre,
            count: contreCount,
            pourcentage: pourcentageContre.toDouble()),
        VoteType.abstention: VoteResultatModel(
            type: VoteType.abstention,
            count: abstentionCount,
            pourcentage: pourcentageAbstention.toDouble()),
        VoteType.blanc: VoteResultatModel(
            type: VoteType.blanc,
            count: blancCount,
            pourcentage: pourcentageBlanc.toDouble()),
      },
    );
  }

  // ==========================================================================
  // HELPERS
  // ==========================================================================

  String _voteTypeToString(VoteType type) {
    switch (type) {
      case VoteType.pour:
        return 'POUR';
      case VoteType.contre:
        return 'CONTRE';
      case VoteType.abstention:
        return 'ABSTENTION';
      case VoteType.blanc:
        return 'BLANC';
    }
  }
}
