import 'dart:io';

import '../../features/documents/providers/document_service.dart';
import '../models/document_model.dart';

class DocumentRepository {
  final DocumentService _service;

  DocumentRepository({DocumentService? service})
      : _service = service ?? DocumentService();

  Future<List<DocumentModel>> getAll({String? residenceId}) {
    return _service.getAllDocuments(residenceId: residenceId);
  }

  Future<List<DocumentModel>> getByCategory(
    DocumentCategorie category, {
    String? residenceId,
  }) {
    return _service.getDocumentsByCategorie(category, residenceId: residenceId);
  }

  Future<List<DocumentModel>> getPendingValidation({String? residenceId}) {
    return _service.getDocumentsAValider(residenceId: residenceId);
  }

  Future<DocumentModel?> getById(String id) {
    return _service.getDocumentById(id);
  }

  Future<DocumentModel> create({
    required String titre,
    required String? description,
    required DocumentCategorie categorie,
    required DocumentVisibilite visibilite,
    required File file,
    required String userId,
    required String userName,
    String? residenceId,
    String? residenceNom,
    String? appartementId,
    int? annee,
    int? mois,
  }) {
    return _service.createDocument(
      titre: titre,
      description: description,
      categorie: categorie,
      visibilite: visibilite,
      file: file,
      userId: userId,
      userName: userName,
      residenceId: residenceId,
      residenceNom: residenceNom,
      appartementId: appartementId,
      annee: annee,
      mois: mois,
    );
  }

  Future<void> validate(
    String documentId, {
    String? commentaire,
    DocumentVisibilite? visibilite,
  }) {
    return _service.validerDocument(
      documentId,
      commentaire: commentaire,
      visibilite: visibilite,
    );
  }

  Future<void> reject(String documentId, String reason) {
    return _service.rejeterDocument(documentId, reason);
  }

  Future<void> archive(String documentId) {
    return _service.archiverDocument(documentId);
  }

  Future<void> delete(String documentId) {
    return _service.supprimerDocument(documentId);
  }

  Future<void> incrementViews(String documentId) {
    return _service.incrementerVues(documentId);
  }

  Future<void> incrementDownloads(String documentId) {
    return _service.incrementerTelechargements(documentId);
  }
}
