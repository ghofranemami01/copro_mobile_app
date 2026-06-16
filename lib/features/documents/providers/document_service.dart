import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import '../../../data/models/document_model.dart';

class DocumentService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'documents';

  // Cloudinary configuration (à mettre dans .env)
  final String _cloudName = 'ddp41xqud';
  final String _uploadPreset = 'syndicpro';

  Future<List<DocumentModel>> getAllDocuments({String? residenceId}) async {
    try {
      Query query = _firestore
          .collection(_collection)
          .orderBy('createdAt', descending: true);

      if (residenceId != null && residenceId.isNotEmpty) {
        query = query.where('residenceId', isEqualTo: residenceId);
      }

      final snapshot = await query.get();

      return snapshot.docs
          .map((doc) => DocumentModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      print('❌ Erreur getAllDocuments: $e');
      return [];
    }
  }

  Future<List<DocumentModel>> getDocumentsByCategorie(
      DocumentCategorie categorie,
      {String? residenceId}) async {
    try {
      Query query = _firestore
          .collection(_collection)
          .where('categorie', isEqualTo: _categorieToString(categorie))
          .orderBy('createdAt', descending: true);

      if (residenceId != null && residenceId.isNotEmpty) {
        query = query.where('residenceId', isEqualTo: residenceId);
      }

      final snapshot = await query.get();

      return snapshot.docs
          .map((doc) => DocumentModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      print('❌ Erreur getDocumentsByCategorie: $e');
      return [];
    }
  }

  Future<List<DocumentModel>> getDocumentsAValider(
      {String? residenceId}) async {
    try {
      Query query = _firestore
          .collection(_collection)
          .where('statut', isEqualTo: 'A_VALIDER')
          .orderBy('createdAt');

      if (residenceId != null && residenceId.isNotEmpty) {
        query = query.where('residenceId', isEqualTo: residenceId);
      }

      final snapshot = await query.get();

      return snapshot.docs
          .map((doc) => DocumentModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      print('❌ Erreur getDocumentsAValider: $e');
      return [];
    }
  }

  Future<DocumentModel?> getDocumentById(String id) async {
    try {
      final doc = await _firestore.collection(_collection).doc(id).get();
      if (doc.exists) {
        return DocumentModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      print('❌ Erreur getDocumentById: $e');
      return null;
    }
  }

  Future<String?> uploadToCloudinary(File file) async {
    try {
      final uri =
          Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/auto/upload');
      final request = http.MultipartRequest('POST', uri);

      request.fields['upload_preset'] = _uploadPreset;
      request.fields['folder'] = 'syndic/documents';

      request.files.add(
        await http.MultipartFile.fromPath('file', file.path),
      );

      final response = await request.send();
      final responseData = await http.Response.fromStream(response);

      if (response.statusCode == 200) {
        final data = _parseResponse(responseData.body);
        return data['secure_url'];
      }
      return null;
    } catch (e) {
      print('❌ Erreur uploadToCloudinary: $e');
      return null;
    }
  }

  Future<String?> uploadBytesToCloudinary(
    Uint8List bytes, {
    required String fileName,
  }) async {
    try {
      final uri =
          Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/auto/upload');
      final request = http.MultipartRequest('POST', uri);

      request.fields['upload_preset'] = _uploadPreset;
      request.fields['folder'] = 'syndic/documents';

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: fileName,
        ),
      );

      final response = await request.send();
      final responseData = await http.Response.fromStream(response);

      if (response.statusCode == 200) {
        final data = _parseResponse(responseData.body);
        return data['secure_url'];
      }
      return null;
    } catch (e) {
      print('❌ Erreur uploadBytesToCloudinary: $e');
      return null;
    }
  }

  Future<DocumentModel> createDocument({
    required String titre,
    required String? description,
    required DocumentCategorie categorie,
    required DocumentVisibilite visibilite,
    File? file,
    Uint8List? fileBytes,
    String? fileName,
    required String userId,
    required String userName,
    String? residenceId,
    String? residenceNom,
    String? appartementId,
    int? annee,
    int? mois,
  }) async {
    String? cloudinaryUrl;
    String resolvedFileName;
    double fileSize;
    String fileType;

    if (file != null) {
      cloudinaryUrl = await uploadToCloudinary(file);
      resolvedFileName = path.basename(file.path);
      fileSize = (await file.length()).toDouble();
      fileType = _getMimeType(resolvedFileName);
    } else if (fileBytes != null && fileName != null && fileName.isNotEmpty) {
      cloudinaryUrl =
          await uploadBytesToCloudinary(fileBytes, fileName: fileName);
      resolvedFileName = fileName;
      fileSize = fileBytes.length.toDouble();
      fileType = _getMimeType(fileName);
    } else {
      throw Exception('Aucun fichier valide fourni');
    }

    if (cloudinaryUrl == null) {
      throw Exception('Erreur upload du fichier');
    }

    final now = DateTime.now();
    final docData = {
      'titre': titre,
      'description': description,
      'categorie': _categorieToString(categorie),
      'statut': 'A_VALIDER',
      'visibilite': _visibiliteToString(visibilite),
      'fileUrl': cloudinaryUrl,
      'cloudinaryId': _extractPublicId(cloudinaryUrl),
      'fileName': resolvedFileName,
      'fileSize': fileSize,
      'fileType': fileType,
      'dateUpload': Timestamp.fromDate(now),
      'uploaderId': userId,
      'uploaderNom': userName,
      'residenceId': residenceId,
      'residenceNom': residenceNom,
      'appartementId': appartementId,
      'tags': [],
      'annee': annee,
      'mois': mois,
      'version': 1,
      'nbVues': 0,
      'nbTelechargements': 0,
      'createdAt': FieldValue.serverTimestamp(),
    };

    final docRef = await _firestore.collection(_collection).add(docData);

    return DocumentModel(
      id: docRef.id,
      titre: titre,
      description: description,
      categorie: categorie,
      statut: DocumentStatut.aValider,
      visibilite: visibilite,
      fileUrl: cloudinaryUrl,
      cloudinaryId: _extractPublicId(cloudinaryUrl),
      fileName: resolvedFileName,
      fileSize: fileSize,
      fileType: fileType,
      dateUpload: now,
      uploaderId: userId,
      uploaderNom: userName,
      uploaderEmail: null,
      residenceId: residenceId,
      residenceNom: residenceNom,
      appartementId: appartementId,
      tags: [],
      annee: annee,
      mois: mois,
      createdAt: now,
    );
  }

  Future<void> validerDocument(String documentId,
      {String? commentaire, DocumentVisibilite? visibilite}) async {
    final updateData = {
      'statut': 'VALIDE',
      'dateValidation': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (commentaire != null) {
      updateData['workflow.commentaireValidation'] = commentaire;
    }

    if (visibilite != null) {
      updateData['visibilite'] = _visibiliteToString(visibilite);
    }

    await _firestore.collection(_collection).doc(documentId).update(updateData);
  }

  Future<void> rejeterDocument(String documentId, String motif) async {
    await _firestore.collection(_collection).doc(documentId).update({
      'statut': 'REJETE',
      'workflow.commentaireValidation': motif,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> archiverDocument(String documentId) async {
    await _firestore.collection(_collection).doc(documentId).update({
      'statut': 'ARCHIVE',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> supprimerDocument(String documentId) async {
    await _firestore.collection(_collection).doc(documentId).delete();
  }

  Future<void> incrementerVues(String documentId) async {
    try {
      await _firestore.collection(_collection).doc(documentId).update({
        'nbVues': FieldValue.increment(1),
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        print('⚠️ incrementerVues refusé par règles Firestore: $e');
        return;
      }
      rethrow;
    }
  }

  Future<void> incrementerTelechargements(String documentId) async {
    try {
      await _firestore.collection(_collection).doc(documentId).update({
        'nbTelechargements': FieldValue.increment(1),
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        print('⚠️ incrementerTelechargements refusé par règles Firestore: $e');
        return;
      }
      rethrow;
    }
  }

  String _categorieToString(DocumentCategorie cat) {
    switch (cat) {
      case DocumentCategorie.pvAg:
        return 'PV_AG';
      case DocumentCategorie.pvConseil:
        return 'PV_CONSEIL';
      case DocumentCategorie.contrat:
        return 'CONTRAT';
      case DocumentCategorie.reglement:
        return 'REGLEMENT';
      case DocumentCategorie.facture:
        return 'FACTURE';
      case DocumentCategorie.recu:
        return 'RECU';
      case DocumentCategorie.devis:
        return 'DEVIS';
      case DocumentCategorie.rapportFinancier:
        return 'RAPPORT_FINANCIER';
      case DocumentCategorie.assurance:
        return 'ASSURANCE';
      case DocumentCategorie.convocation:
        return 'CONVOCATION';
      case DocumentCategorie.correspondance:
        return 'CORRESPONDANCE';
      case DocumentCategorie.photo:
        return 'PHOTO';
      case DocumentCategorie.autre:
        return 'AUTRE';
    }
  }

  String _visibiliteToString(DocumentVisibilite vis) {
    switch (vis) {
      case DocumentVisibilite.public:
        return 'PUBLIC';
      case DocumentVisibilite.prive:
        return 'PRIVE';
      case DocumentVisibilite.admin:
        return 'ADMIN';
      case DocumentVisibilite.conseil:
        return 'CONSEIL';
    }
  }

  Map<String, dynamic> _parseResponse(String body) {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    return {};
  }

  String _extractPublicId(String url) {
    // Implémentation simplifiée
    return url.split('/').last.split('.').first;
  }

  String _getMimeType(String filePath) {
    final extension = path.extension(filePath).toLowerCase();
    switch (extension) {
      case '.pdf':
        return 'application/pdf';
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.png':
        return 'image/png';
      case '.doc':
        return 'application/msword';
      case '.docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case '.xls':
        return 'application/vnd.ms-excel';
      case '.xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      default:
        return 'application/octet-stream';
    }
  }
}
