import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/data/models/document_model.dart';
import 'package:copro_mobile_app/features/documents/providers/document_service.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher_string.dart';

class DocumentDetailPage extends StatefulWidget {
  final DocumentModel document;

  const DocumentDetailPage({
    super.key,
    required this.document,
  });

  @override
  State<DocumentDetailPage> createState() => _DocumentDetailPageState();
}

class _DocumentDetailPageState extends State<DocumentDetailPage> {
  late final DocumentService _documentService;
  late final AuthService _authService;

  bool _isActionLoading = false;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _documentService = DocumentService();
    _authService = AuthService();
    _loadRole();
  }

  Future<void> _loadRole() async {
    final user = await _authService.getCurrentUserModel();
    if (!mounted) return;
    setState(() {
      _isAdmin = user?.selectedRole == 'ADMIN' ||
          user?.selectedRole == 'Administrateur';
    });
  }

  Future<void> _incrementDownload() async {
    setState(() => _isActionLoading = true);
    try {
      await _documentService.incrementerTelechargements(widget.document.id);
      if (!mounted) return;
      _showSnackBar('Téléchargement enregistré', Colors.blue);
    } catch (_) {
      if (!mounted) return;
      _showSnackBar('Action impossible pour le moment', Colors.red);
    } finally {
      if (mounted) {
        setState(() => _isActionLoading = false);
      }
    }
  }

  Future<void> _valider() async {
    setState(() => _isActionLoading = true);
    try {
      await _documentService.validerDocument(widget.document.id);
      if (!mounted) return;
      _showSnackBar('Document validé', Colors.green);
      Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      _showSnackBar('Erreur de validation', Colors.red);
    } finally {
      if (mounted) {
        setState(() => _isActionLoading = false);
      }
    }
  }

  Future<void> _rejeter() async {
    final motifController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Motif du rejet'),
          content: TextField(
            controller: motifController,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'Expliquez le rejet...',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () async {
                final motif = motifController.text.trim();
                if (motif.isEmpty) return;

                Navigator.pop(dialogContext);
                setState(() => _isActionLoading = true);
                try {
                  await _documentService.rejeterDocument(
                      widget.document.id, motif);
                  if (!mounted) return;
                  _showSnackBar('Document rejeté', Colors.orange);
                  Navigator.pop(context, true);
                } catch (_) {
                  if (!mounted) return;
                  _showSnackBar('Erreur lors du rejet', Colors.red);
                } finally {
                  if (mounted) {
                    setState(() => _isActionLoading = false);
                  }
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              child: const Text('Rejeter'),
            ),
          ],
        );
      },
    );

    motifController.dispose();
  }

  Future<void> _archiver() async {
    setState(() => _isActionLoading = true);
    try {
      await _documentService.archiverDocument(widget.document.id);
      if (!mounted) return;
      _showSnackBar('Document archivé', Colors.blue);
      Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      _showSnackBar('Erreur lors de l\'archivage', Colors.red);
    } finally {
      if (mounted) {
        setState(() => _isActionLoading = false);
      }
    }
  }

  Future<void> _supprimer() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Supprimer le document'),
          content: const Text('Cette action est irréversible.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Supprimer'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    setState(() => _isActionLoading = true);
    try {
      await _documentService.supprimerDocument(widget.document.id);
      if (!mounted) return;
      _showSnackBar('Document supprimé', Colors.red);
      Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      _showSnackBar('Suppression impossible', Colors.red);
    } finally {
      if (mounted) {
        setState(() => _isActionLoading = false);
      }
    }
  }

  Future<void> _previewDocument() async {
    final url = widget.document.fileUrl;
    if (url.isEmpty) {
      _showSnackBar('Aucune URL disponible pour prévisualiser', Colors.red);
      return;
    }

    try {
      final launched = await launchUrlString(url);
      if (!launched) {
        _showSnackBar('Impossible d\'ouvrir le document', Colors.red);
      }
    } catch (e) {
      _showSnackBar('Erreur lors de l\'ouverture: $e', Colors.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    final document = widget.document;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const CustomAppBar(
        title: 'Détail du document',
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color:
                              _iconColor(document.fileType).withOpacity(0.12),
                        ),
                        child: Icon(
                          _fileIcon(document.fileType),
                          color: _iconColor(document.fileType),
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              document.titre,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              document.categorieLabel,
                              style: TextStyle(
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (document.description?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 12),
                    Text(
                      document.description!,
                      style: const TextStyle(fontSize: 14),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _chip(document.statutLabel, document.statutColor),
                      _chip(
                          _visibiliteLabel(document.visibilite), Colors.indigo),
                      _chip(
                          _formatFileSize(document.fileSize), Colors.blueGrey),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Informations',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  _infoRow('Nom du fichier', document.fileName),
                  _infoRow('Type', document.fileType),
                  _infoRow('Ajouté par', document.uploaderNom),
                  _infoRow(
                    'Date d\'upload',
                    _formatDate(document.dateUpload),
                  ),
                  _infoRow('Vues', '${document.nbVues}'),
                  _infoRow('Téléchargements', '${document.nbTelechargements}'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_isActionLoading)
              const Center(
                child: CircularProgressIndicator(),
              )
            else
              Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _previewDocument,
                          icon: const Icon(Icons.remove_red_eye),
                          label: const Text('Prévisualiser'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _incrementDownload,
                          icon: const Icon(Icons.download),
                          label: const Text('Enregistrer un téléchargement'),
                        ),
                      ),
                    ],
                  ),
                  if (_isAdmin &&
                      document.statut == DocumentStatut.aValider) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _valider,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                        ),
                        icon: const Icon(Icons.check_circle),
                        label: const Text('Valider'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _rejeter,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                        ),
                        icon: const Icon(Icons.cancel),
                        label: const Text('Rejeter'),
                      ),
                    ),
                  ],
                  if (_isAdmin &&
                      document.statut != DocumentStatut.archive) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _archiver,
                        icon: const Icon(Icons.archive),
                        label: const Text('Archiver'),
                      ),
                    ),
                  ],
                  if (_isAdmin) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _supprimer,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                        ),
                        icon: const Icon(Icons.delete),
                        label: const Text('Supprimer'),
                      ),
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style:
            TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  IconData _fileIcon(String fileType) {
    if (fileType.contains('pdf')) return Icons.picture_as_pdf;
    if (fileType.contains('image')) return Icons.image;
    if (fileType.contains('word')) return Icons.description;
    if (fileType.contains('sheet') || fileType.contains('excel')) {
      return Icons.table_chart;
    }
    return Icons.insert_drive_file;
  }

  Color _iconColor(String fileType) {
    if (fileType.contains('pdf')) return Colors.red;
    if (fileType.contains('image')) return Colors.purple;
    if (fileType.contains('word')) return Colors.blue;
    if (fileType.contains('sheet') || fileType.contains('excel')) {
      return Colors.green;
    }
    return Colors.grey;
  }

  String _visibiliteLabel(DocumentVisibilite visibilite) {
    switch (visibilite) {
      case DocumentVisibilite.public:
        return 'Public';
      case DocumentVisibilite.prive:
        return 'Privé';
      case DocumentVisibilite.admin:
        return 'Administration';
      case DocumentVisibilite.conseil:
        return 'Conseil';
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _formatFileSize(double bytes) {
    if (bytes < 1024) {
      return '${bytes.toStringAsFixed(0)} B';
    }
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
