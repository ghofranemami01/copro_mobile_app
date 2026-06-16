import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/data/models/document_model.dart';
import 'package:copro_mobile_app/features/documents/providers/document_service.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class DocumentUploadPage extends StatefulWidget {
  const DocumentUploadPage({super.key});

  @override
  State<DocumentUploadPage> createState() => _DocumentUploadPageState();
}

class _DocumentUploadPageState extends State<DocumentUploadPage> {
  final _formKey = GlobalKey<FormState>();
  final _titreController = TextEditingController();
  final _descriptionController = TextEditingController();

  late final DocumentService _documentService;
  late final AuthService _authService;

  DocumentCategorie _selectedCategorie = DocumentCategorie.autre;
  DocumentVisibilite _selectedVisibilite = DocumentVisibilite.prive;
  File? _selectedFile;
  Uint8List? _selectedFileBytes;
  String? _selectedFileName;
  bool _isUploading = false;

  int? _selectedAnnee;
  int? _selectedMois;

  // ✅ Extensions autorisées pour FilePicker
  final List<String> _allowedExtensions = [
    'pdf',
    'jpg',
    'jpeg',
    'png',
    'webp',
    'doc',
    'docx',
    'xls',
    'xlsx',
    'ppt',
    'pptx',
    'txt',
    'heic',
    'heif'
  ];

  @override
  void initState() {
    super.initState();
    _documentService = DocumentService();
    _authService = AuthService();
    _selectedAnnee = DateTime.now().year;
    _selectedMois = DateTime.now().month;
  }

  @override
  void dispose() {
    _titreController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  // ✅ Version corrigée avec FilePicker.platform.pickFiles()
  Future<void> _pickFile() async {
    try {
      // ✅ CORRECTION: Utiliser FilePicker.platform.pickFiles()
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        type: FileType.custom,
        allowedExtensions: _allowedExtensions,
        withData: kIsWeb,
      );

      if (result == null) return;

      if (!mounted) return;

      final picked = result.files.single;

      if (kIsWeb) {
        if (picked.bytes == null || picked.bytes!.isEmpty) {
          _showSnackBar('Fichier invalide', Colors.red);
          return;
        }
        setState(() {
          _selectedFile = null;
          _selectedFileBytes = picked.bytes;
          _selectedFileName = picked.name;
        });
        return;
      }

      // Pour mobile, utiliser le chemin
      if (picked.path == null || picked.path!.isEmpty) {
        _showSnackBar('Chemin de fichier invalide', Colors.red);
        return;
      }

      final file = File(picked.path!);
      setState(() {
        _selectedFile = file;
        _selectedFileBytes = null;
        _selectedFileName = picked.name;
      });
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Impossible de sélectionner le fichier: $e', Colors.red);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final hasLocalFile = _selectedFile != null;
    final hasWebBytes = _selectedFileBytes != null && _selectedFileName != null;
    if (!hasLocalFile && !hasWebBytes) {
      _showSnackBar('Veuillez sélectionner un fichier', Colors.orange);
      return;
    }

    final authUser = _authService.currentUser;
    if (authUser == null) {
      _showSnackBar('Session expirée. Veuillez vous reconnecter.', Colors.red);
      return;
    }

    setState(() => _isUploading = true);

    try {
      final user = await _authService.getCurrentUserModel();
      final userName = user?.fullName?.trim().isNotEmpty == true
          ? user!.fullName!.trim()
          : (authUser.displayName?.trim().isNotEmpty == true
          ? authUser.displayName!.trim()
          : (authUser.email ?? 'Utilisateur'));

      await _documentService.createDocument(
        titre: _titreController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        categorie: _selectedCategorie,
        visibilite: _selectedVisibilite,
        file: _selectedFile,
        fileBytes: _selectedFileBytes,
        fileName: _selectedFileName,
        userId: authUser.uid,
        userName: userName,
        residenceId: user?.residence,
        residenceNom: user?.residenceName,
        appartementId: user?.apartmentNumber,
        annee: _selectedAnnee,
        mois: _selectedMois,
      );

      if (!mounted) return;
      _showSnackBar('Document envoyé pour validation', Colors.green);
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Échec de l\'envoi du document: $e', Colors.red);
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const CustomAppBar(
        title: 'Ajouter un document',
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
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
                    TextFormField(
                      controller: _titreController,
                      decoration: const InputDecoration(
                        labelText: 'Titre *',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Le titre est obligatoire';
                        }
                        if (value.trim().length < 3) {
                          return 'Minimum 3 caractères';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descriptionController,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<DocumentCategorie>(
                      value: _selectedCategorie,
                      decoration: const InputDecoration(
                        labelText: 'Catégorie',
                        border: OutlineInputBorder(),
                      ),
                      items: DocumentCategorie.values
                          .map(
                            (cat) => DropdownMenuItem<DocumentCategorie>(
                          value: cat,
                          child: Text(_categorieLabel(cat)),
                        ),
                      )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _selectedCategorie = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<DocumentVisibilite>(
                      value: _selectedVisibilite,
                      decoration: const InputDecoration(
                        labelText: 'Visibilité',
                        border: OutlineInputBorder(),
                      ),
                      items: DocumentVisibilite.values
                          .map(
                            (vis) => DropdownMenuItem<DocumentVisibilite>(
                          value: vis,
                          child: Text(_visibiliteLabel(vis)),
                        ),
                      )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _selectedVisibilite = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            value: _selectedAnnee,
                            decoration: const InputDecoration(
                              labelText: 'Année',
                              border: OutlineInputBorder(),
                            ),
                            items: List.generate(
                              5,
                                  (index) => DateTime.now().year - 2 + index,
                            )
                                .map(
                                  (year) => DropdownMenuItem<int>(
                                value: year,
                                child: Text('$year'),
                              ),
                            )
                                .toList(),
                            onChanged: (value) {
                              setState(() => _selectedAnnee = value);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            value: _selectedMois,
                            decoration: const InputDecoration(
                              labelText: 'Mois',
                              border: OutlineInputBorder(),
                            ),
                            items: List.generate(12, (index) => index + 1)
                                .map(
                                  (month) => DropdownMenuItem<int>(
                                value: month,
                                child: Text(_monthLabel(month)),
                              ),
                            )
                                .toList(),
                            onChanged: (value) {
                              setState(() => _selectedMois = value);
                            },
                          ),
                        ),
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
                      'Fichier',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_selectedFile == null && _selectedFileBytes == null)
                      OutlinedButton.icon(
                        onPressed: _pickFile,
                        icon: const Icon(Icons.upload_file),
                        label: const Text('Sélectionner un fichier'),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: Colors.grey.shade100,
                        ),
                        child: Row(
                          children: [
                            _getFileIcon(_selectedFileName ?? ''),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _selectedFileName ?? 'Fichier sélectionné',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    _formatFileSize(
                                      _selectedFileBytes?.length ??
                                          (_selectedFile != null
                                              ? _selectedFile!.lengthSync()
                                              : 0),
                                    ),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.refresh),
                              onPressed: _pickFile,
                              tooltip: 'Changer de fichier',
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isUploading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isUploading
                      ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : const Text('Envoyer pour validation'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ✅ Icône selon type de fichier
  Widget _getFileIcon(String filePath) {
    final extension = filePath.split('.').last.toLowerCase();
    IconData icon;
    Color color;

    if (extension == 'pdf') {
      icon = Icons.picture_as_pdf;
      color = Colors.red;
    } else if (['jpg', 'jpeg', 'png', 'webp', 'heic', 'heif']
        .contains(extension)) {
      icon = Icons.image;
      color = Colors.purple;
    } else if (['doc', 'docx'].contains(extension)) {
      icon = Icons.description;
      color = Colors.blue;
    } else if (['xls', 'xlsx'].contains(extension)) {
      icon = Icons.table_chart;
      color = Colors.green;
    } else if (['ppt', 'pptx'].contains(extension)) {
      icon = Icons.slideshow;
      color = Colors.orange;
    } else {
      icon = Icons.insert_drive_file;
      color = Colors.grey;
    }

    return Icon(icon, color: color, size: 28);
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  String _monthLabel(int month) {
    const names = <String>[
      'Janvier',
      'Février',
      'Mars',
      'Avril',
      'Mai',
      'Juin',
      'Juillet',
      'Août',
      'Septembre',
      'Octobre',
      'Novembre',
      'Décembre'
    ];
    return names[month - 1];
  }

  String _categorieLabel(DocumentCategorie categorie) {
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

  String _visibiliteLabel(DocumentVisibilite visibilite) {
    switch (visibilite) {
      case DocumentVisibilite.public:
        return 'Public';
      case DocumentVisibilite.prive:
        return 'Privé';
      case DocumentVisibilite.admin:
        return 'Administration';
      case DocumentVisibilite.conseil:
        return 'Conseil syndical';
    }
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