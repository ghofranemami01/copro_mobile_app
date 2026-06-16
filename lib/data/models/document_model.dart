import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum DocumentCategorie {
  pvAg,
  pvConseil,
  contrat,
  reglement,
  facture,
  recu,
  devis,
  rapportFinancier,
  assurance,
  convocation,
  correspondance,
  photo,
  autre,
}

enum DocumentStatut { brouillon, aValider, valide, archive, rejete }

enum DocumentVisibilite { public, prive, admin, conseil }

class DocumentModel {
  final String id;
  final String titre;
  final String? description;
  final DocumentCategorie categorie;
  final DocumentStatut statut;
  final DocumentVisibilite visibilite;
  final String fileUrl;
  final String cloudinaryId;
  final String? cloudinaryDeleteToken; // ✅ AJOUTÉ
  final String fileName;
  final double fileSize;
  final String fileType;
  final DateTime? dateDocument;
  final DateTime dateUpload;
  final DateTime? dateExpiration;
  final DateTime? dateDebut; // ✅ AJOUTÉ
  final DateTime? dateFin; // ✅ AJOUTÉ
  final String uploaderId;
  final String uploaderNom;
  final String? uploaderEmail;
  final String? residenceId;
  final String? residenceNom;
  final String? appartementId;
  final String? appartementNumero;
  final String? batimentId;
  final List<String> tags;
  final int? annee;
  final int? mois;
  final int version;
  final int nbVues;
  final int nbTelechargements;
  final DateTime createdAt;
  final DateTime? updatedAt;

  DocumentModel({
    required this.id,
    required this.titre,
    this.description,
    required this.categorie,
    required this.statut,
    required this.visibilite,
    required this.fileUrl,
    required this.cloudinaryId,
    this.cloudinaryDeleteToken,
    required this.fileName,
    required this.fileSize,
    required this.fileType,
    this.dateDocument,
    required this.dateUpload,
    this.dateExpiration,
    this.dateDebut,
    this.dateFin,
    required this.uploaderId,
    required this.uploaderNom,
    this.uploaderEmail,
    this.residenceId,
    this.residenceNom,
    this.appartementId,
    this.appartementNumero,
    this.batimentId,
    this.tags = const [],
    this.annee,
    this.mois,
    this.version = 1,
    this.nbVues = 0,
    this.nbTelechargements = 0,
    required this.createdAt,
    this.updatedAt,
  });

  factory DocumentModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final dateUpload = _readDateTime(data['dateUpload']) ?? DateTime.now();
    final createdAt = _readDateTime(data['createdAt']) ?? dateUpload;
    return DocumentModel(
      id: doc.id,
      titre: data['titre'] ?? '',
      description: data['description'],
      categorie: _parseCategorie(data['categorie']),
      statut: _parseStatut(data['statut']),
      visibilite: _parseVisibilite(data['visibilite']),
      fileUrl: data['fileUrl'] ?? '',
      cloudinaryId: data['cloudinaryId'] ?? '',
      cloudinaryDeleteToken: data['cloudinaryDeleteToken'],
      fileName: data['fileName'] ?? '',
      fileSize: _parseDouble(data['fileSize']) ?? 0,
      fileType: data['fileType'] ?? '',
      dateDocument: _readDateTime(data['dateDocument']),
      dateUpload: dateUpload,
      dateExpiration: _readDateTime(data['dateExpiration']),
      dateDebut: _readDateTime(data['dateDebut']),
      dateFin: _readDateTime(data['dateFin']),
      uploaderId: data['uploaderId'] ?? '',
      uploaderNom: data['uploaderNom'] ?? '',
      uploaderEmail: data['uploaderEmail'],
      residenceId: data['residenceId'],
      residenceNom: data['residenceNom'],
      appartementId: data['appartementId'],
      appartementNumero: data['appartementNumero'],
      batimentId: data['batimentId'],
      tags: List<String>.from(data['tags'] ?? []),
      annee: _parseInt(data['annee']),
      mois: _parseInt(data['mois']),
      version: _parseInt(data['version']) ?? 1,
      nbVues: _parseInt(data['nbVues']) ?? 0,
      nbTelechargements: _parseInt(data['nbTelechargements']) ?? 0,
      createdAt: createdAt,
      updatedAt: _readDateTime(data['updatedAt']),
    );
  }

  // ✅ SIMPLIFICATION: version robuste et sans try-catch problématique
  static DateTime? _readDateTime(dynamic value) {
    if (value == null) return null;

    // Cas: Timestamp Firestore
    if (value is Timestamp) return value.toDate();

    // Cas: DateTime natif
    if (value is DateTime) return value;

    // Cas: String ISO
    if (value is String) {
      return DateTime.tryParse(value);
    }

    // Cas: int (milliseconds)
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }

    return null;
  }

  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static DocumentCategorie _parseCategorie(String? value) {
    switch (value) {
      case 'PV_AG':
        return DocumentCategorie.pvAg;
      case 'PV_CONSEIL':
        return DocumentCategorie.pvConseil;
      case 'CONTRAT':
        return DocumentCategorie.contrat;
      case 'REGLEMENT':
        return DocumentCategorie.reglement;
      case 'FACTURE':
        return DocumentCategorie.facture;
      case 'RECU':
        return DocumentCategorie.recu;
      case 'DEVIS':
        return DocumentCategorie.devis;
      case 'RAPPORT_FINANCIER':
        return DocumentCategorie.rapportFinancier;
      case 'ASSURANCE':
        return DocumentCategorie.assurance;
      case 'CONVOCATION':
        return DocumentCategorie.convocation;
      case 'CORRESPONDANCE':
        return DocumentCategorie.correspondance;
      case 'PHOTO':
        return DocumentCategorie.photo;
      default:
        return DocumentCategorie.autre;
    }
  }

  static DocumentStatut _parseStatut(String? value) {
    switch (value) {
      case 'BROUILLON':
        return DocumentStatut.brouillon;
      case 'A_VALIDER':
        return DocumentStatut.aValider;
      case 'VALIDE':
        return DocumentStatut.valide;
      case 'ARCHIVE':
        return DocumentStatut.archive;
      case 'REJETE':
        return DocumentStatut.rejete;
      default:
        return DocumentStatut.brouillon;
    }
  }

  static DocumentVisibilite _parseVisibilite(String? value) {
    switch (value) {
      case 'PUBLIC':
        return DocumentVisibilite.public;
      case 'PRIVE':
        return DocumentVisibilite.prive;
      case 'ADMIN':
        return DocumentVisibilite.admin;
      case 'CONSEIL':
        return DocumentVisibilite.conseil;
      default:
        return DocumentVisibilite.prive;
    }
  }

  String get categorieLabel {
    switch (categorie) {
      case DocumentCategorie.pvAg:
        return 'PV AG';
      case DocumentCategorie.pvConseil:
        return 'PV Conseil';
      case DocumentCategorie.contrat:
        return 'Contrat';
      case DocumentCategorie.reglement:
        return 'Règlement';
      case DocumentCategorie.facture:
        return 'Facture';
      case DocumentCategorie.recu:
        return 'Reçu';
      case DocumentCategorie.devis:
        return 'Devis';
      case DocumentCategorie.rapportFinancier:
        return 'Rapport financier';
      case DocumentCategorie.assurance:
        return 'Assurance';
      case DocumentCategorie.convocation:
        return 'Convocation';
      case DocumentCategorie.correspondance:
        return 'Correspondance';
      case DocumentCategorie.photo:
        return 'Photo';
      case DocumentCategorie.autre:
        return 'Autre';
    }
  }

  String get statutLabel {
    switch (statut) {
      case DocumentStatut.brouillon:
        return 'Brouillon';
      case DocumentStatut.aValider:
        return 'À valider';
      case DocumentStatut.valide:
        return 'Validé';
      case DocumentStatut.archive:
        return 'Archivé';
      case DocumentStatut.rejete:
        return 'Rejeté';
    }
  }

  Color get statutColor {
    switch (statut) {
      case DocumentStatut.brouillon:
        return Colors.grey;
      case DocumentStatut.aValider:
        return Colors.orange;
      case DocumentStatut.valide:
        return Colors.green;
      case DocumentStatut.archive:
        return Colors.blue;
      case DocumentStatut.rejete:
        return Colors.red;
    }
  }

  DocumentModel copyWith({
    String? id,
    String? titre,
    String? description,
    DocumentCategorie? categorie,
    DocumentStatut? statut,
    DocumentVisibilite? visibilite,
    String? fileUrl,
    String? cloudinaryId,
    String? cloudinaryDeleteToken,
    String? fileName,
    double? fileSize,
    String? fileType,
    DateTime? dateDocument,
    DateTime? dateUpload,
    DateTime? dateExpiration,
    DateTime? dateDebut,
    DateTime? dateFin,
    String? uploaderId,
    String? uploaderNom,
    String? uploaderEmail,
    String? residenceId,
    String? residenceNom,
    String? appartementId,
    String? appartementNumero,
    String? batimentId,
    List<String>? tags,
    int? annee,
    int? mois,
    int? version,
    int? nbVues,
    int? nbTelechargements,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DocumentModel(
      id: id ?? this.id,
      titre: titre ?? this.titre,
      description: description ?? this.description,
      categorie: categorie ?? this.categorie,
      statut: statut ?? this.statut,
      visibilite: visibilite ?? this.visibilite,
      fileUrl: fileUrl ?? this.fileUrl,
      cloudinaryId: cloudinaryId ?? this.cloudinaryId,
      cloudinaryDeleteToken:
          cloudinaryDeleteToken ?? this.cloudinaryDeleteToken,
      fileName: fileName ?? this.fileName,
      fileSize: fileSize ?? this.fileSize,
      fileType: fileType ?? this.fileType,
      dateDocument: dateDocument ?? this.dateDocument,
      dateUpload: dateUpload ?? this.dateUpload,
      dateExpiration: dateExpiration ?? this.dateExpiration,
      dateDebut: dateDebut ?? this.dateDebut,
      dateFin: dateFin ?? this.dateFin,
      uploaderId: uploaderId ?? this.uploaderId,
      uploaderNom: uploaderNom ?? this.uploaderNom,
      uploaderEmail: uploaderEmail ?? this.uploaderEmail,
      residenceId: residenceId ?? this.residenceId,
      residenceNom: residenceNom ?? this.residenceNom,
      appartementId: appartementId ?? this.appartementId,
      appartementNumero: appartementNumero ?? this.appartementNumero,
      batimentId: batimentId ?? this.batimentId,
      tags: tags ?? this.tags,
      annee: annee ?? this.annee,
      mois: mois ?? this.mois,
      version: version ?? this.version,
      nbVues: nbVues ?? this.nbVues,
      nbTelechargements: nbTelechargements ?? this.nbTelechargements,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // ✅ GETTERS UTILES
  String get formattedFileSize {
    if (fileSize <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB'];
    var value = fileSize;
    var unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024;
      unit++;
    }
    return '${value.toStringAsFixed(value >= 10 ? 0 : 1)} ${units[unit]}';
  }

  String get formattedDateUpload => _formatDate(dateUpload);
  String get formattedCreatedAt => _formatDateTime(createdAt);

  bool get peutEtreValide => statut == DocumentStatut.aValider;
  bool get peutEtreArchive => statut != DocumentStatut.archive;
  bool get estExpirant {
    if (dateExpiration == null) return false;
    final diff = dateExpiration!.difference(DateTime.now()).inDays;
    return diff >= 0 && diff <= 30;
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _formatDateTime(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}
