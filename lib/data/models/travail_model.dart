import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

DateTime? _asDate(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}

// ============================================================================
// ENUMS
// ============================================================================

enum TravailUrgence { basse, moyenne, haute, critique }

enum TravailStatut {
  enAttente,
  approuve,
  enCours,
  termine,
  rejete,
  annule,
  enAttenteFinancement,
  finance,
}

enum TravailCategorie {
  plomberie,
  electricite,
  chauffage,
  ascenseur,
  fenetre,
  porte,
  mur,
  sol,
  toiture,
  facade,
  jardin,
  autre,
}

// ============================================================================
// CONSTANTES UI
// ============================================================================

const Map<TravailUrgence, String> travailUrgenceLabels = {
  TravailUrgence.basse: 'Basse',
  TravailUrgence.moyenne: 'Moyenne',
  TravailUrgence.haute: 'Haute',
  TravailUrgence.critique: 'Critique',
};

const Map<TravailUrgence, Color> travailUrgenceColors = {
  TravailUrgence.basse: Colors.green,
  TravailUrgence.moyenne: Colors.blue,
  TravailUrgence.haute: Colors.orange,
  TravailUrgence.critique: Colors.red,
};

const Map<TravailUrgence, IconData> travailUrgenceIcons = {
  TravailUrgence.basse: Icons.circle,
  TravailUrgence.moyenne: Icons.pending,
  TravailUrgence.haute: Icons.warning,
  TravailUrgence.critique: Icons.error,
};

const Map<TravailStatut, String> travailStatutLabels = {
  TravailStatut.enAttente: 'En attente',
  TravailStatut.approuve: 'Approuvé',
  TravailStatut.enCours: 'En cours',
  TravailStatut.termine: 'Terminé',
  TravailStatut.rejete: 'Rejeté',
  TravailStatut.annule: 'Annulé',
  TravailStatut.enAttenteFinancement: 'En attente financement',
  TravailStatut.finance: 'Financé',
};

const Map<TravailStatut, Color> travailStatutColors = {
  TravailStatut.enAttente: Colors.orange,
  TravailStatut.approuve: Colors.blue,
  TravailStatut.enCours: Colors.purple,
  TravailStatut.termine: Colors.green,
  TravailStatut.rejete: Colors.red,
  TravailStatut.annule: Colors.grey,
  TravailStatut.enAttenteFinancement: Colors.amber,
  TravailStatut.finance: Colors.teal,
};

const Map<TravailCategorie, String> travailCategorieLabels = {
  TravailCategorie.plomberie: 'Plomberie',
  TravailCategorie.electricite: 'Électricité',
  TravailCategorie.chauffage: 'Chauffage',
  TravailCategorie.ascenseur: 'Ascenseur',
  TravailCategorie.fenetre: 'Fenêtre',
  TravailCategorie.porte: 'Porte',
  TravailCategorie.mur: 'Mur',
  TravailCategorie.sol: 'Sol',
  TravailCategorie.toiture: 'Toiture',
  TravailCategorie.facade: 'Façade',
  TravailCategorie.jardin: 'Jardin',
  TravailCategorie.autre: 'Autre',
};

const Map<TravailCategorie, IconData> travailCategorieIcons = {
  TravailCategorie.plomberie: Icons.water_damage,
  TravailCategorie.electricite: Icons.electrical_services,
  TravailCategorie.chauffage: Icons.whatshot,
  TravailCategorie.ascenseur: Icons.elevator,
  TravailCategorie.fenetre: Icons.branding_watermark,
  TravailCategorie.porte: Icons.door_front_door,
  TravailCategorie.mur: Icons.square_foot,
  TravailCategorie.sol: Icons.square_foot,
  TravailCategorie.toiture: Icons.roofing,
  TravailCategorie.facade: Icons.apartment,
  TravailCategorie.jardin: Icons.grass,
  TravailCategorie.autre: Icons.construction,
};

// ============================================================================
// SOUS-MODÈLES
// ============================================================================

class TravailPhotoModel {
  final String? id;
  final String url;
  final String cloudinaryId;
  final String? description;
  final DateTime dateAjout;
  final String ajoutePar;

  TravailPhotoModel({
    this.id,
    required this.url,
    required this.cloudinaryId,
    this.description,
    required this.dateAjout,
    required this.ajoutePar,
  });

  factory TravailPhotoModel.fromMap(Map<String, dynamic> map) {
    return TravailPhotoModel(
      id: map['id']?.toString(),
      url: map['url']?.toString() ?? '',
      cloudinaryId: map['cloudinaryId']?.toString() ?? '',
      description: map['description']?.toString(),
      dateAjout: _asDate(map['dateAjout']) ?? DateTime.now(),
      ajoutePar: map['ajoutePar']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'url': url,
      'cloudinaryId': cloudinaryId,
      if (description != null) 'description': description,
      'dateAjout': Timestamp.fromDate(dateAjout),
      'ajoutePar': ajoutePar,
    };
  }
}

class TravailDevisModel {
  final String? id;
  final String numeroDevis;
  final String prestataire;
  final double montant;
  final DateTime dateDevis;
  final String? documentUrl;
  final String? cloudinaryId;
  final String? validePar;
  final DateTime? dateValidation;

  TravailDevisModel({
    this.id,
    required this.numeroDevis,
    required this.prestataire,
    required this.montant,
    required this.dateDevis,
    this.documentUrl,
    this.cloudinaryId,
    this.validePar,
    this.dateValidation,
  });

  factory TravailDevisModel.fromMap(Map<String, dynamic> map) {
    return TravailDevisModel(
      id: map['id']?.toString(),
      numeroDevis: map['numeroDevis']?.toString() ?? '',
      prestataire: map['prestataire']?.toString() ?? '',
      montant: (map['montant'] ?? 0).toDouble(),
      dateDevis: _asDate(map['dateDevis']) ?? DateTime.now(),
      documentUrl: map['documentUrl']?.toString(),
      cloudinaryId: map['cloudinaryId']?.toString(),
      validePar: map['validePar']?.toString(),
      dateValidation: _asDate(map['dateValidation']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'numeroDevis': numeroDevis,
      'prestataire': prestataire,
      'montant': montant,
      'dateDevis': Timestamp.fromDate(dateDevis),
      if (documentUrl != null) 'documentUrl': documentUrl,
      if (cloudinaryId != null) 'cloudinaryId': cloudinaryId,
      if (validePar != null) 'validePar': validePar,
      if (dateValidation != null)
        'dateValidation': Timestamp.fromDate(dateValidation!),
    };
  }
}

class TravailInterventionModel {
  final String? id;
  final DateTime? datePrevue;
  final DateTime? dateReelle;
  final int? duree;
  final String prestataire;
  final String? technicien;
  final String? notes;
  final double? cout;

  TravailInterventionModel({
    this.id,
    this.datePrevue,
    this.dateReelle,
    this.duree,
    required this.prestataire,
    this.technicien,
    this.notes,
    this.cout,
  });

  factory TravailInterventionModel.fromMap(Map<String, dynamic> map) {
    return TravailInterventionModel(
      id: map['id']?.toString(),
      datePrevue: _asDate(map['datePrevue']),
      dateReelle: _asDate(map['dateReelle']),
      duree: map['duree'] as int?,
      prestataire: map['prestataire']?.toString() ?? '',
      technicien: map['technicien']?.toString(),
      notes: map['notes']?.toString(),
      cout: (map['cout'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      if (datePrevue != null) 'datePrevue': Timestamp.fromDate(datePrevue!),
      if (dateReelle != null) 'dateReelle': Timestamp.fromDate(dateReelle!),
      if (duree != null) 'duree': duree,
      'prestataire': prestataire,
      if (technicien != null) 'technicien': technicien,
      if (notes != null) 'notes': notes,
      if (cout != null) 'cout': cout,
    };
  }
}

// ============================================================================
// MODÈLE PRINCIPAL
// ============================================================================

class TravailModel {
  final String id;
  final String titre;
  final String description;
  final TravailCategorie categorie;
  final TravailUrgence urgence;
  final TravailStatut statut;
  final String demandeurId;
  final String? demandeurNom;
  final String? demandeurEmail;
  final String? demandeurTelephone;
  final String? residenceId;
  final String? residenceNom;
  final String? batimentId;
  final String? batimentNom;
  final String? appartementId;
  final String? appartementNumero;
  final DateTime dateDemande;
  final DateTime? dateSouhaitee;
  final DateTime? dateDebut;
  final DateTime? dateFin;
  final String? approbateurId;
  final String? approbateurNom;
  final DateTime? dateApprobation;
  final String? motifRejet;
  final List<TravailPhotoModel> photos;
  final List<TravailDevisModel> devis;
  final TravailInterventionModel? intervention;
  final double? coutEstime;
  final double? coutReel;
  final String? factureId;
  final String? chargeId;
  final String? factureUrl;
  final String? cotisationExceptionnelleId;
  final String? notesInternes;
  final String? notesPublic;
  final DateTime createdAt;
  final String? createdBy;
  final DateTime? updatedAt;
  final String? updatedBy;

  const TravailModel({
    required this.id,
    required this.titre,
    required this.description,
    required this.categorie,
    required this.urgence,
    required this.statut,
    required this.demandeurId,
    this.demandeurNom,
    this.demandeurEmail,
    this.demandeurTelephone,
    this.residenceId,
    this.residenceNom,
    this.batimentId,
    this.batimentNom,
    this.appartementId,
    this.appartementNumero,
    required this.dateDemande,
    this.dateSouhaitee,
    this.dateDebut,
    this.dateFin,
    this.approbateurId,
    this.approbateurNom,
    this.dateApprobation,
    this.motifRejet,
    this.photos = const [],
    this.devis = const [],
    this.intervention,
    this.coutEstime,
    this.coutReel,
    this.factureId,
    this.chargeId,
    this.factureUrl,
    this.cotisationExceptionnelleId,
    this.notesInternes,
    this.notesPublic,
    required this.createdAt,
    this.createdBy,
    this.updatedAt,
    this.updatedBy,
  });

  factory TravailModel.fromFirestore(DocumentSnapshot doc) {
    return TravailModel.fromMap(doc.data() as Map<String, dynamic>, id: doc.id);
  }

  factory TravailModel.fromMap(
    Map<String, dynamic> map, {
    String? id,
  }) {
    return TravailModel(
      id: id ?? map['id']?.toString() ?? '',
      titre: map['titre']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      categorie: _parseCategorie(map['categorie']),
      urgence: _parseUrgence(map['urgence']),
      statut: _parseStatut(map['statut']),
      demandeurId: map['demandeurId']?.toString() ?? '',
      demandeurNom: map['demandeurNom']?.toString(),
      demandeurEmail: map['demandeurEmail']?.toString(),
      demandeurTelephone: map['demandeurTelephone']?.toString(),
      residenceId: map['residenceId']?.toString(),
      residenceNom: map['residenceNom']?.toString(),
      batimentId: map['batimentId']?.toString(),
      batimentNom: map['batimentNom']?.toString(),
      appartementId: map['appartementId']?.toString(),
      appartementNumero: map['appartementNumero']?.toString(),
      dateDemande: _asDate(map['dateDemande']) ?? DateTime.now(),
      dateSouhaitee: _asDate(map['dateSouhaitee']),
      dateDebut: _asDate(map['dateDebut']),
      dateFin: _asDate(map['dateFin']),
      approbateurId: map['approbateurId']?.toString(),
      approbateurNom: map['approbateurNom']?.toString(),
      dateApprobation: _asDate(map['dateApprobation']),
      motifRejet: map['motifRejet']?.toString(),
      photos: _parsePhotos(map['photos']),
      devis: _parseDevis(map['devis']),
      intervention: _parseIntervention(map['intervention']),
      coutEstime: (map['coutEstime'] as num?)?.toDouble(),
      coutReel: (map['coutReel'] as num?)?.toDouble(),
      factureId: map['factureId']?.toString(),
      chargeId: map['chargeId']?.toString(),
      factureUrl: map['factureUrl']?.toString(),
      cotisationExceptionnelleId: map['cotisationExceptionnelleId']?.toString(),
      notesInternes: map['notesInternes']?.toString(),
      notesPublic: map['notesPublic']?.toString(),
      createdAt: _asDate(map['createdAt']) ?? DateTime.now(),
      createdBy: map['createdBy']?.toString(),
      updatedAt: _asDate(map['updatedAt']),
      updatedBy: map['updatedBy']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'titre': titre,
      'description': description,
      'categorie': _categorieToString(categorie),
      'urgence': _urgenceToString(urgence),
      'statut': _statutToString(statut),
      'demandeurId': demandeurId,
      if (demandeurNom != null) 'demandeurNom': demandeurNom,
      if (demandeurEmail != null) 'demandeurEmail': demandeurEmail,
      if (demandeurTelephone != null) 'demandeurTelephone': demandeurTelephone,
      if (residenceId != null) 'residenceId': residenceId,
      if (residenceNom != null) 'residenceNom': residenceNom,
      if (batimentId != null) 'batimentId': batimentId,
      if (batimentNom != null) 'batimentNom': batimentNom,
      if (appartementId != null) 'appartementId': appartementId,
      if (appartementNumero != null) 'appartementNumero': appartementNumero,
      'dateDemande': Timestamp.fromDate(dateDemande),
      if (dateSouhaitee != null)
        'dateSouhaitee': Timestamp.fromDate(dateSouhaitee!),
      if (dateDebut != null) 'dateDebut': Timestamp.fromDate(dateDebut!),
      if (dateFin != null) 'dateFin': Timestamp.fromDate(dateFin!),
      if (approbateurId != null) 'approbateurId': approbateurId,
      if (approbateurNom != null) 'approbateurNom': approbateurNom,
      if (dateApprobation != null)
        'dateApprobation': Timestamp.fromDate(dateApprobation!),
      if (motifRejet != null) 'motifRejet': motifRejet,
      'photos': photos.map((p) => p.toMap()).toList(),
      'devis': devis.map((d) => d.toMap()).toList(),
      if (intervention != null) 'intervention': intervention!.toMap(),
      if (coutEstime != null) 'coutEstime': coutEstime,
      if (coutReel != null) 'coutReel': coutReel,
      if (factureId != null) 'factureId': factureId,
      if (chargeId != null) 'chargeId': chargeId,
      if (factureUrl != null) 'factureUrl': factureUrl,
      if (cotisationExceptionnelleId != null)
        'cotisationExceptionnelleId': cotisationExceptionnelleId,
      if (notesInternes != null) 'notesInternes': notesInternes,
      if (notesPublic != null) 'notesPublic': notesPublic,
      'createdAt': FieldValue.serverTimestamp(),
      if (createdBy != null) 'createdBy': createdBy,
      'updatedAt': FieldValue.serverTimestamp(),
      if (updatedBy != null) 'updatedBy': updatedBy,
    };
  }

  TravailModel copyWith({
    String? id,
    String? titre,
    String? description,
    TravailCategorie? categorie,
    TravailUrgence? urgence,
    TravailStatut? statut,
    String? demandeurId,
    String? demandeurNom,
    String? demandeurEmail,
    String? demandeurTelephone,
    String? residenceId,
    String? residenceNom,
    String? batimentId,
    String? batimentNom,
    String? appartementId,
    String? appartementNumero,
    DateTime? dateDemande,
    DateTime? dateSouhaitee,
    DateTime? dateDebut,
    DateTime? dateFin,
    String? approbateurId,
    String? approbateurNom,
    DateTime? dateApprobation,
    String? motifRejet,
    List<TravailPhotoModel>? photos,
    List<TravailDevisModel>? devis,
    TravailInterventionModel? intervention,
    double? coutEstime,
    double? coutReel,
    String? factureId,
    String? chargeId,
    String? factureUrl,
    String? cotisationExceptionnelleId,
    String? notesInternes,
    String? notesPublic,
    DateTime? createdAt,
    String? createdBy,
    DateTime? updatedAt,
    String? updatedBy,
  }) {
    return TravailModel(
      id: id ?? this.id,
      titre: titre ?? this.titre,
      description: description ?? this.description,
      categorie: categorie ?? this.categorie,
      urgence: urgence ?? this.urgence,
      statut: statut ?? this.statut,
      demandeurId: demandeurId ?? this.demandeurId,
      demandeurNom: demandeurNom ?? this.demandeurNom,
      demandeurEmail: demandeurEmail ?? this.demandeurEmail,
      demandeurTelephone: demandeurTelephone ?? this.demandeurTelephone,
      residenceId: residenceId ?? this.residenceId,
      residenceNom: residenceNom ?? this.residenceNom,
      batimentId: batimentId ?? this.batimentId,
      batimentNom: batimentNom ?? this.batimentNom,
      appartementId: appartementId ?? this.appartementId,
      appartementNumero: appartementNumero ?? this.appartementNumero,
      dateDemande: dateDemande ?? this.dateDemande,
      dateSouhaitee: dateSouhaitee ?? this.dateSouhaitee,
      dateDebut: dateDebut ?? this.dateDebut,
      dateFin: dateFin ?? this.dateFin,
      approbateurId: approbateurId ?? this.approbateurId,
      approbateurNom: approbateurNom ?? this.approbateurNom,
      dateApprobation: dateApprobation ?? this.dateApprobation,
      motifRejet: motifRejet ?? this.motifRejet,
      photos: photos ?? this.photos,
      devis: devis ?? this.devis,
      intervention: intervention ?? this.intervention,
      coutEstime: coutEstime ?? this.coutEstime,
      coutReel: coutReel ?? this.coutReel,
      factureId: factureId ?? this.factureId,
      chargeId: chargeId ?? this.chargeId,
      factureUrl: factureUrl ?? this.factureUrl,
      cotisationExceptionnelleId:
          cotisationExceptionnelleId ?? this.cotisationExceptionnelleId,
      notesInternes: notesInternes ?? this.notesInternes,
      notesPublic: notesPublic ?? this.notesPublic,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
      updatedAt: updatedAt ?? this.updatedAt,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }

  // Getters UI
  String get urgenceLabel => travailUrgenceLabels[urgence]!;
  Color get urgenceColor => travailUrgenceColors[urgence]!;
  IconData get urgenceIcon => travailUrgenceIcons[urgence]!;
  String get statutLabel => travailStatutLabels[statut]!;
  Color get statutColor => travailStatutColors[statut]!;
  String get categorieLabel => travailCategorieLabels[categorie]!;
  IconData get categorieIcon => travailCategorieIcons[categorie]!;
  String get formattedCoutEstime =>
      coutEstime != null ? '${coutEstime!.toStringAsFixed(2)} DT' : '—';
  String get formattedCoutReel =>
      coutReel != null ? '${coutReel!.toStringAsFixed(2)} DT' : '—';
  String get formattedDateDemande => _formatDate(dateDemande);
  String get formattedDateSouhaitee =>
      dateSouhaitee != null ? _formatDate(dateSouhaitee!) : '—';
  String get formattedDateDebut =>
      dateDebut != null ? _formatDate(dateDebut!) : '—';
  String get formattedDateFin => dateFin != null ? _formatDate(dateFin!) : '—';

  static TravailUrgence _parseUrgence(dynamic value) {
    final str = value?.toString().toUpperCase() ?? '';
    switch (str) {
      case 'BASSE':
        return TravailUrgence.basse;
      case 'MOYENNE':
        return TravailUrgence.moyenne;
      case 'HAUTE':
        return TravailUrgence.haute;
      case 'CRITIQUE':
        return TravailUrgence.critique;
      default:
        return TravailUrgence.moyenne;
    }
  }

  static TravailStatut _parseStatut(dynamic value) {
    final str = value?.toString().toUpperCase() ?? '';
    switch (str) {
      case 'APPROUVE':
        return TravailStatut.approuve;
      case 'EN_COURS':
        return TravailStatut.enCours;
      case 'TERMINE':
        return TravailStatut.termine;
      case 'REJETE':
        return TravailStatut.rejete;
      case 'ANNULE':
        return TravailStatut.annule;
      case 'EN_ATTENTE_FINANCEMENT':
        return TravailStatut.enAttenteFinancement;
      case 'FINANCE':
        return TravailStatut.finance;
      default:
        return TravailStatut.enAttente;
    }
  }

  static TravailCategorie _parseCategorie(dynamic value) {
    final str = value?.toString().toUpperCase() ?? '';
    switch (str) {
      case 'PLOMBERIE':
        return TravailCategorie.plomberie;
      case 'ELECTRICITE':
        return TravailCategorie.electricite;
      case 'CHAUFFAGE':
        return TravailCategorie.chauffage;
      case 'ASCENSEUR':
        return TravailCategorie.ascenseur;
      case 'FENETRE':
        return TravailCategorie.fenetre;
      case 'PORTE':
        return TravailCategorie.porte;
      case 'MUR':
        return TravailCategorie.mur;
      case 'SOL':
        return TravailCategorie.sol;
      case 'TOITURE':
        return TravailCategorie.toiture;
      case 'FACADE':
        return TravailCategorie.facade;
      case 'JARDIN':
        return TravailCategorie.jardin;
      default:
        return TravailCategorie.autre;
    }
  }

  static String _urgenceToString(TravailUrgence urgence) {
    switch (urgence) {
      case TravailUrgence.basse:
        return 'BASSE';
      case TravailUrgence.moyenne:
        return 'MOYENNE';
      case TravailUrgence.haute:
        return 'HAUTE';
      case TravailUrgence.critique:
        return 'CRITIQUE';
    }
  }

  static String _statutToString(TravailStatut statut) {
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

  static String _categorieToString(TravailCategorie categorie) {
    switch (categorie) {
      case TravailCategorie.plomberie:
        return 'PLOMBERIE';
      case TravailCategorie.electricite:
        return 'ELECTRICITE';
      case TravailCategorie.chauffage:
        return 'CHAUFFAGE';
      case TravailCategorie.ascenseur:
        return 'ASCENSEUR';
      case TravailCategorie.fenetre:
        return 'FENETRE';
      case TravailCategorie.porte:
        return 'PORTE';
      case TravailCategorie.mur:
        return 'MUR';
      case TravailCategorie.sol:
        return 'SOL';
      case TravailCategorie.toiture:
        return 'TOITURE';
      case TravailCategorie.facade:
        return 'FACADE';
      case TravailCategorie.jardin:
        return 'JARDIN';
      case TravailCategorie.autre:
        return 'AUTRE';
    }
  }

  static List<TravailPhotoModel> _parsePhotos(dynamic value) {
    if (value is! List) return [];
    return value
        .whereType<Map<String, dynamic>>()
        .map((p) => TravailPhotoModel.fromMap(p))
        .toList();
  }

  static List<TravailDevisModel> _parseDevis(dynamic value) {
    if (value is! List) return [];
    return value
        .whereType<Map<String, dynamic>>()
        .map((d) => TravailDevisModel.fromMap(d))
        .toList();
  }

  static TravailInterventionModel? _parseIntervention(dynamic value) {
    if (value is! Map<String, dynamic>) return null;
    return TravailInterventionModel.fromMap(value);
  }

  static String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}
