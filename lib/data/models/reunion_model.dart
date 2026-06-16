
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum ReunionType { agOrdinaire, agExtraordinaire, conseil, technique, autre }

enum ReunionStatut { planifiee, enCours, terminee, annulee }

class PointOdjModel {
  final String id;
  final String titre;
  final String? description;
  final int? dureeMinutes;
  final String? rapporteur;
  final bool necessiteVote;
  final String? decision;
  final String? resultatVote;

  PointOdjModel({
    required this.id,
    required this.titre,
    this.description,
    this.dureeMinutes,
    this.rapporteur,
    this.necessiteVote = false,
    this.decision,
    this.resultatVote,
  });

  factory PointOdjModel.fromMap(Map<String, dynamic> data, String id) {
    return PointOdjModel(
      id: id,
      titre: data['titre'] ?? '',
      description: data['description'],
      dureeMinutes: data['dureeMinutes'],
      rapporteur: data['rapporteur'],
      necessiteVote: data['necessite_vote'] ?? false,
      decision: data['decision'],
      resultatVote: data['resultat_vote'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'titre': titre,
      'description': description,
      'dureeMinutes': dureeMinutes,
      'rapporteur': rapporteur,
      'necessite_vote': necessiteVote,
      'decision': decision,
      'resultat_vote': resultatVote,
    };
  }
}

class ParticipantReunionModel {
  final String userId;
  final String nom;
  final String? role;
  final bool present;
  final String? procuration;

  ParticipantReunionModel({
    required this.userId,
    required this.nom,
    this.role,
    this.present = false,
    this.procuration,
  });

  factory ParticipantReunionModel.fromMap(Map<String, dynamic> data) {
    return ParticipantReunionModel(
      userId: data['userId'] ?? '',
      nom: data['nom'] ?? '',
      role: data['role'],
      present: data['present'] ?? false,
      procuration: data['procuration'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'nom': nom,
      'role': role,
      'present': present,
      'procuration': procuration,
    };
  }
}

class ReunionModel {
  final String? id;
  final String titre;
  final ReunionType type;
  final ReunionStatut statut;
  final DateTime date;
  final String heureDebut;
  final String? heureFin;
  final String lieu;
  final String? description;
  final List<PointOdjModel> ordreDuJour;
  final List<ParticipantReunionModel> participants;
  final int? quorum;
  final bool? quorumAtteint;
  final String? pvTexte;
  final String? pvUrl;
  final DateTime createdAt;
  final DateTime? updatedAt;

  ReunionModel({
    this.id,
    required this.titre,
    required this.type,
    required this.statut,
    required this.date,
    required this.heureDebut,
    this.heureFin,
    required this.lieu,
    this.description,
    this.ordreDuJour = const [],
    this.participants = const [],
    this.quorum,
    this.quorumAtteint,
    this.pvTexte,
    this.pvUrl,
    required this.createdAt,
    this.updatedAt,
  });

  factory ReunionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final odjList = (data['ordre_du_jour'] as List? ?? [])
        .asMap()
        .entries
        .map((e) => PointOdjModel.fromMap(e.value, 'point_${e.key}'))
        .toList();

    final participantsList = (data['participants'] as List? ?? [])
        .map((p) => ParticipantReunionModel.fromMap(p))
        .toList();

    return ReunionModel(
      id: doc.id,
      titre: data['titre'] ?? '',
      type: _parseType(data['type']),
      statut: _parseStatut(data['statut']),
      date: _parseFlexibleDate(data['date']),
      heureDebut: data['heureDebut'] ?? '09:00',
      heureFin: data['heureFin'],
      lieu: data['lieu'] ?? '',
      description: data['description'],
      ordreDuJour: odjList,
      participants: participantsList,
      quorum: data['quorum'],
      quorumAtteint: data['quorumAtteint'],
      pvTexte: data['pvTexte'],
      pvUrl: data['pvUrl'],
      createdAt: data['createdAt'] != null
          ? _parseFlexibleDate(data['createdAt'])
          : DateTime.now(),
      updatedAt: data['updatedAt'] != null
          ? _parseFlexibleDate(data['updatedAt'])
          : null,
    );
  }

  static DateTime _parseFlexibleDate(dynamic value) {
    if (value == null) return DateTime.now();
    try {
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
      if (value is String) {
        // Try ISO-8601 parse first
        final parsed = DateTime.tryParse(value);
        if (parsed != null) return parsed;

        // Fallback for simple YYYY-MM-DD
        final parts = value.split('-');
        if (parts.length >= 3) {
          final y = int.tryParse(parts[0]) ?? 1970;
          final m = int.tryParse(parts[1]) ?? 1;
          final d = int.tryParse(parts[2]) ?? 1;
          return DateTime(y, m, d);
        }
      }
    } catch (_) {}
    return DateTime.now();
  }

  static ReunionType _parseType(String? value) {
    switch (value) {
      case 'AG_ORDINAIRE':
        return ReunionType.agOrdinaire;
      case 'AG_EXTRAORDINAIRE':
        return ReunionType.agExtraordinaire;
      case 'CONSEIL':
        return ReunionType.conseil;
      case 'TECHNIQUE':
        return ReunionType.technique;
      default:
        return ReunionType.autre;
    }
  }

  static ReunionStatut _parseStatut(String? value) {
    switch (value) {
      case 'PLANIFIEE':
        return ReunionStatut.planifiee;
      case 'EN_COURS':
        return ReunionStatut.enCours;
      case 'TERMINEE':
        return ReunionStatut.terminee;
      case 'ANNULEE':
        return ReunionStatut.annulee;
      default:
        return ReunionStatut.planifiee;
    }
  }

  String get typeLabel {
    switch (type) {
      case ReunionType.agOrdinaire:
        return 'AG Ordinaire';
      case ReunionType.agExtraordinaire:
        return 'AG Extraordinaire';
      case ReunionType.conseil:
        return 'Conseil Syndical';
      case ReunionType.technique:
        return 'Réunion Technique';
      case ReunionType.autre:
        return 'Autre';
    }
  }

  String get statutLabel {
    switch (statut) {
      case ReunionStatut.planifiee:
        return 'Planifiée';
      case ReunionStatut.enCours:
        return 'En cours';
      case ReunionStatut.terminee:
        return 'Terminée';
      case ReunionStatut.annulee:
        return 'Annulée';
    }
  }

  Color get statutColor {
    switch (statut) {
      case ReunionStatut.planifiee:
        return Colors.blue;
      case ReunionStatut.enCours:
        return Colors.orange;
      case ReunionStatut.terminee:
        return Colors.green;
      case ReunionStatut.annulee:
        return Colors.red;
    }
  }

  String get dateFormatted {
    return '${date.day}/${date.month}/${date.year}';
  }

  String get heureFormatted {
    return '$heureDebut${heureFin != null ? ' - $heureFin' : ''}';
  }
}
