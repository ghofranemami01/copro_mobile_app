import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

// ============================================================================
// ENUMS
// ============================================================================

enum VoteType {
  pour,
  contre,
  abstention,
  blanc,
}

enum VoteStatut {
  ouvert,
  ferme,
  annule,
  enAttente,
}

// ============================================================================
// CONSTANTES UI
// ============================================================================

const Map<VoteType, String> voteTypeLabels = {
  VoteType.pour: 'Pour',
  VoteType.contre: 'Contre',
  VoteType.abstention: 'Abstention',
  VoteType.blanc: 'Blanc',
};

const Map<VoteType, String> voteTypeIcons = {
  VoteType.pour: '✅',
  VoteType.contre: '❌',
  VoteType.abstention: '⏸️',
  VoteType.blanc: '⚪',
};

const Map<VoteType, Color> voteTypeColors = {
  VoteType.pour: Color(0xFF10B981),
  VoteType.contre: Color(0xFFEF4444),
  VoteType.abstention: Color(0xFFF59E0B),
  VoteType.blanc: Color(0xFF64748B),
};

const Map<VoteType, String> voteTypeBgColors = {
  VoteType.pour: 'bg-emerald-100 text-emerald-700',
  VoteType.contre: 'bg-red-100 text-red-700',
  VoteType.abstention: 'bg-amber-100 text-amber-700',
  VoteType.blanc: 'bg-slate-100 text-slate-600',
};

const Map<VoteStatut, String> voteStatutLabels = {
  VoteStatut.ouvert: 'Ouvert',
  VoteStatut.ferme: 'Fermé',
  VoteStatut.annule: 'Annulé',
  VoteStatut.enAttente: 'En attente',
};

const Map<VoteStatut, Color> voteStatutColors = {
  VoteStatut.ouvert: Color(0xFF10B981),
  VoteStatut.ferme: Color(0xFF64748B),
  VoteStatut.annule: Color(0xFFEF4444),
  VoteStatut.enAttente: Color(0xFFF59E0B),
};

const Map<VoteStatut, String> voteStatutBgColors = {
  VoteStatut.ouvert: 'bg-emerald-100 text-emerald-700',
  VoteStatut.ferme: 'bg-slate-100 text-slate-600',
  VoteStatut.annule: 'bg-red-100 text-red-700',
  VoteStatut.enAttente: 'bg-amber-100 text-amber-700',
};

class VoteOptionUi {
  final VoteType type;
  final String label;
  final String icon;
  final Color color;
  final String bgColorClass;

  const VoteOptionUi({
    required this.type,
    required this.label,
    required this.icon,
    required this.color,
    required this.bgColorClass,
  });

  static const List<VoteOptionUi> options = [
    VoteOptionUi(
      type: VoteType.pour,
      label: 'Pour',
      icon: '✅',
      color: Color(0xFF10B981),
      bgColorClass: 'bg-emerald-100 text-emerald-700',
    ),
    VoteOptionUi(
      type: VoteType.contre,
      label: 'Contre',
      icon: '❌',
      color: Color(0xFFEF4444),
      bgColorClass: 'bg-red-100 text-red-700',
    ),
    VoteOptionUi(
      type: VoteType.blanc,
      label: 'Blanc',
      icon: '⚪',
      color: Color(0xFF64748B),
      bgColorClass: 'bg-slate-100 text-slate-600',
    ),
  ];
}

// ============================================================================
// HELPERS
// ============================================================================

DateTime? _asDate(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}

String _formatDate(DateTime date) {
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}

VoteType _parseVoteType(dynamic value) {
  final str = value?.toString().toUpperCase() ?? '';
  switch (str) {
    case 'POUR':
      return VoteType.pour;
    case 'CONTRE':
      return VoteType.contre;
    case 'ABSTENTION':
      return VoteType.abstention;
    case 'BLANC':
      return VoteType.blanc;
    default:
      return VoteType.pour;
  }
}

VoteStatut _parseVoteStatut(dynamic value) {
  final str = value?.toString().toUpperCase() ?? '';
  switch (str) {
    case 'OUVERT':
      return VoteStatut.ouvert;
    case 'FERME':
      return VoteStatut.ferme;
    case 'ANNULE':
      return VoteStatut.annule;
    case 'EN_ATTENTE':
      return VoteStatut.enAttente;
    default:
      return VoteStatut.ouvert;
  }
}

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

String _voteStatutToString(VoteStatut statut) {
  switch (statut) {
    case VoteStatut.ouvert:
      return 'OUVERT';
    case VoteStatut.ferme:
      return 'FERME';
    case VoteStatut.annule:
      return 'ANNULE';
    case VoteStatut.enAttente:
      return 'EN_ATTENTE';
  }
}

// ============================================================================
// MODÈLE VOTE_RESULTAT
// ============================================================================

class VoteResultatModel {
  final VoteType type;
  final int count;
  final double pourcentage;
  final List<String>? users;

  VoteResultatModel({
    required this.type,
    required this.count,
    required this.pourcentage,
    this.users,
  });

  factory VoteResultatModel.fromMap(Map<String, dynamic> map) {
    return VoteResultatModel(
      type: _parseVoteType(map['type']),
      count: (map['count'] ?? 0).toInt(),
      pourcentage: (map['pourcentage'] ?? 0.0).toDouble(),
      users: map['users'] != null ? List<String>.from(map['users']) : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': _voteTypeToString(type),
      'count': count,
      'pourcentage': pourcentage,
      if (users != null) 'users': users,
    };
  }

  VoteResultatModel copyWith({
    VoteType? type,
    int? count,
    double? pourcentage,
    List<String>? users,
  }) {
    return VoteResultatModel(
      type: type ?? this.type,
      count: count ?? this.count,
      pourcentage: pourcentage ?? this.pourcentage,
      users: users ?? this.users,
    );
  }

  String get label => voteTypeLabels[type]!;
  String get icon => voteTypeIcons[type]!;
  Color get color => voteTypeColors[type]!;
  String get bgColorClass => voteTypeBgColors[type]!;
}

// ============================================================================
// MODÈLE VOTE_STATS
// ============================================================================

class VoteStatsModel {
  final int totalVotants;
  final int totalVotesExprimes;
  final double tauxParticipation;
  final bool quorumAtteint;
  final Map<VoteType, VoteResultatModel> resultats;

  VoteStatsModel({
    required this.totalVotants,
    required this.totalVotesExprimes,
    required this.tauxParticipation,
    required this.quorumAtteint,
    required this.resultats,
  });

  factory VoteStatsModel.fromMap(Map<String, dynamic> map) {
    final resultatsMap = <VoteType, VoteResultatModel>{};
    if (map['resultats'] is Map) {
      final raw = map['resultats'] as Map;
      for (var entry in raw.entries) {
        final type = _parseVoteType(entry.key);
        final value = entry.value as Map<String, dynamic>;
        resultatsMap[type] = VoteResultatModel.fromMap(value);
      }
    }
    return VoteStatsModel(
      totalVotants: map['totalVotants'] ?? 0,
      totalVotesExprimes: map['totalVotesExprimes'] ?? 0,
      tauxParticipation: (map['tauxParticipation'] ?? 0.0).toDouble(),
      quorumAtteint: map['quorumAtteint'] ?? false,
      resultats: resultatsMap,
    );
  }
}

// ============================================================================
// MODÈLE VOTE_SESSION
// ============================================================================

class VoteSessionModel {
  final String id;
  final String reunionId;
  final String reunionTitre;
  final String pointOdjId;
  final String pointOdjTitre;
  final String? description;
  final DateTime dateOuverture;
  final DateTime? dateFermeture;
  final VoteStatut statut;
  final int quorumRequis;
  final bool quorumAtteint;
  final List<VoteResultatModel> resultats;
  final String createdBy;
  final String createdByName;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final List<Map<String, dynamic>>? participantsVotes;
  final VoteModel? userVote;

  VoteSessionModel({
    required this.id,
    required this.reunionId,
    required this.reunionTitre,
    required this.pointOdjId,
    required this.pointOdjTitre,
    this.description,
    required this.dateOuverture,
    this.dateFermeture,
    required this.statut,
    required this.quorumRequis,
    required this.quorumAtteint,
    this.resultats = const [],
    required this.createdBy,
    required this.createdByName,
    required this.createdAt,
    this.updatedAt,
    this.participantsVotes,
    this.userVote,
  });

  factory VoteSessionModel.fromFirestore(DocumentSnapshot doc,
      {VoteModel? userVote}) {
    final data = doc.data() as Map<String, dynamic>;
    return VoteSessionModel(
      id: doc.id,
      reunionId: data['reunionId']?.toString() ?? '',
      reunionTitre: data['reunionTitre']?.toString() ?? '',
      pointOdjId: data['pointOdjId']?.toString() ?? '',
      pointOdjTitre: data['pointOdjTitre']?.toString() ?? '',
      description: data['description']?.toString(),
      dateOuverture: _asDate(data['dateOuverture']) ?? DateTime.now(),
      dateFermeture: _asDate(data['dateFermeture']),
      statut: _parseVoteStatut(data['statut']),
      quorumRequis: (data['quorumRequis'] ?? 50).toInt(),
      quorumAtteint: data['quorumAtteint'] ?? false,
      resultats: _parseResultats(data['resultats']),
      createdBy: data['createdBy']?.toString() ?? '',
      createdByName: data['createdByName']?.toString() ?? '',
      createdAt: _asDate(data['createdAt']) ?? DateTime.now(),
      updatedAt: _asDate(data['updatedAt']),
      participantsVotes: (data['participantsVotes'] is List)
          ? List<Map<String, dynamic>>.from((data['participantsVotes'] as List)
              .map((e) => Map<String, dynamic>.from(e)))
          : null,
      userVote: userVote,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'reunionId': reunionId,
      'reunionTitre': reunionTitre,
      'pointOdjId': pointOdjId,
      'pointOdjTitre': pointOdjTitre,
      if (description != null) 'description': description,
      'dateOuverture': Timestamp.fromDate(dateOuverture),
      if (dateFermeture != null)
        'dateFermeture': Timestamp.fromDate(dateFermeture!),
      'statut': _voteStatutToString(statut),
      'quorumRequis': quorumRequis,
      'quorumAtteint': quorumAtteint,
      'resultats': resultats.map((r) => r.toMap()).toList(),
      'createdBy': createdBy,
      'createdByName': createdByName,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  VoteSessionModel copyWith({
    String? id,
    String? reunionId,
    String? reunionTitre,
    String? pointOdjId,
    String? pointOdjTitre,
    String? description,
    DateTime? dateOuverture,
    DateTime? dateFermeture,
    VoteStatut? statut,
    int? quorumRequis,
    bool? quorumAtteint,
    List<VoteResultatModel>? resultats,
    List<Map<String, dynamic>>? participantsVotes,
    String? createdBy,
    String? createdByName,
    DateTime? createdAt,
    DateTime? updatedAt,
    VoteModel? userVote,
  }) {
    return VoteSessionModel(
      id: id ?? this.id,
      reunionId: reunionId ?? this.reunionId,
      reunionTitre: reunionTitre ?? this.reunionTitre,
      pointOdjId: pointOdjId ?? this.pointOdjId,
      pointOdjTitre: pointOdjTitre ?? this.pointOdjTitre,
      description: description ?? this.description,
      dateOuverture: dateOuverture ?? this.dateOuverture,
      dateFermeture: dateFermeture ?? this.dateFermeture,
      statut: statut ?? this.statut,
      quorumRequis: quorumRequis ?? this.quorumRequis,
      quorumAtteint: quorumAtteint ?? this.quorumAtteint,
      resultats: resultats ?? this.resultats,
      createdBy: createdBy ?? this.createdBy,
      createdByName: createdByName ?? this.createdByName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      participantsVotes: participantsVotes ?? this.participantsVotes,
      userVote: userVote ?? this.userVote,
    );
  }

  // Getters UI
  String get statutLabel => voteStatutLabels[statut]!;
  Color get statutColor => voteStatutColors[statut]!;
  String get statutBgColor => voteStatutBgColors[statut]!;
  bool get estOuvert => statut == VoteStatut.ouvert;
  bool get estFerme => statut == VoteStatut.ferme;
  bool get estAnnule => statut == VoteStatut.annule;
  bool get estEnAttente => statut == VoteStatut.enAttente;

  String get formattedDateOuverture => _formatDate(dateOuverture);
  String get formattedDateFermeture =>
      dateFermeture != null ? _formatDate(dateFermeture!) : '—';

  VoteResultatModel? get resultatPour =>
      resultats.cast<VoteResultatModel?>().firstWhere(
            (r) => r?.type == VoteType.pour,
            orElse: () => null,
          );
  VoteResultatModel? get resultatContre =>
      resultats.cast<VoteResultatModel?>().firstWhere(
            (r) => r?.type == VoteType.contre,
            orElse: () => null,
          );
  VoteResultatModel? get resultatAbstention =>
      resultats.cast<VoteResultatModel?>().firstWhere(
            (r) => r?.type == VoteType.abstention,
            orElse: () => null,
          );
  VoteResultatModel? get resultatBlanc =>
      resultats.cast<VoteResultatModel?>().firstWhere(
            (r) => r?.type == VoteType.blanc,
            orElse: () => null,
          );

  VoteType? get typeGagnant {
    if (!quorumAtteint) return null;
    final pour = resultatPour?.count ?? 0;
    final contre = resultatContre?.count ?? 0;
    if (pour > contre) return VoteType.pour;
    if (contre > pour) return VoteType.contre;
    return null;
  }

  String get resultatLabel {
    if (!quorumAtteint) return 'Quorum non atteint';
    final gagnant = typeGagnant;
    if (gagnant == VoteType.pour) return 'Approuve ✓';
    if (gagnant == VoteType.contre) return 'Rejete ✗';
    return 'Egalite';
  }

  Color get resultatColor {
    if (!quorumAtteint) return const Color(0xFFF59E0B);
    final gagnant = typeGagnant;
    if (gagnant == VoteType.pour) return const Color(0xFF10B981);
    if (gagnant == VoteType.contre) return const Color(0xFFEF4444);
    return const Color(0xFF64748B);
  }

  String get resultatBgColor {
    if (!quorumAtteint) return 'bg-amber-100 text-amber-700';
    final gagnant = typeGagnant;
    if (gagnant == VoteType.pour) return 'bg-emerald-100 text-emerald-700';
    if (gagnant == VoteType.contre) return 'bg-red-100 text-red-700';
    return 'bg-slate-100 text-slate-600';
  }

  static List<VoteResultatModel> _parseResultats(dynamic value) {
    if (value is! List) return [];
    return value
        .whereType<Map<String, dynamic>>()
        .map((r) => VoteResultatModel.fromMap(r))
        .toList();
  }
}

// ============================================================================
// MODÈLE VOTE
// ============================================================================

class VoteModel {
  final String id;
  final String sessionId;
  final String reunionId;
  final String pointOdjId;
  final String pointOdjTitre;
  final VoteType type;
  final String userId;
  final String userName;
  final String? userEmail;
  final String? appartementId;
  final DateTime dateVote;
  final DateTime createdAt;
  final DateTime? updatedAt;

  VoteModel({
    required this.id,
    required this.sessionId,
    required this.reunionId,
    required this.pointOdjId,
    required this.pointOdjTitre,
    required this.type,
    required this.userId,
    required this.userName,
    this.userEmail,
    this.appartementId,
    required this.dateVote,
    required this.createdAt,
    this.updatedAt,
  });

  factory VoteModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return VoteModel(
      id: doc.id,
      sessionId: data['sessionId']?.toString() ?? '',
      reunionId: data['reunionId']?.toString() ?? '',
      pointOdjId: data['pointOdjId']?.toString() ?? '',
      pointOdjTitre: data['pointOdjTitre']?.toString() ?? '',
      type: _parseVoteType(data['type']),
      userId: data['userId']?.toString() ?? '',
      userName: data['userName']?.toString() ?? '',
      userEmail: data['userEmail']?.toString(),
      appartementId: data['appartementId']?.toString(),
      dateVote: _asDate(data['dateVote']) ?? DateTime.now(),
      createdAt: _asDate(data['createdAt']) ?? DateTime.now(),
      updatedAt: _asDate(data['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'sessionId': sessionId,
      'reunionId': reunionId,
      'pointOdjId': pointOdjId,
      'pointOdjTitre': pointOdjTitre,
      'type': _voteTypeToString(type),
      'userId': userId,
      'userName': userName,
      if (userEmail != null) 'userEmail': userEmail,
      if (appartementId != null) 'appartementId': appartementId,
      'dateVote': Timestamp.fromDate(dateVote),
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  VoteModel copyWith({
    String? id,
    String? sessionId,
    String? reunionId,
    String? pointOdjId,
    String? pointOdjTitre,
    VoteType? type,
    String? userId,
    String? userName,
    String? userEmail,
    String? appartementId,
    DateTime? dateVote,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return VoteModel(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      reunionId: reunionId ?? this.reunionId,
      pointOdjId: pointOdjId ?? this.pointOdjId,
      pointOdjTitre: pointOdjTitre ?? this.pointOdjTitre,
      type: type ?? this.type,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userEmail: userEmail ?? this.userEmail,
      appartementId: appartementId ?? this.appartementId,
      dateVote: dateVote ?? this.dateVote,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // Getters UI
  String get typeLabel => voteTypeLabels[type]!;
  String get typeIcon => voteTypeIcons[type]!;
  Color get typeColor => voteTypeColors[type]!;
  String get typeBgColor => voteTypeBgColors[type]!;
  String get formattedDateVote => _formatDate(dateVote);
}
