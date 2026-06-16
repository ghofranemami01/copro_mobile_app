import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/core/services/cloudinary_service.dart';
import 'package:copro_mobile_app/data/models/travail_model.dart';
import 'package:copro_mobile_app/features/notifications/services/notification_service.dart';
import 'package:copro_mobile_app/features/travaux/services/travail_service.dart';

class NouveauTravailPage extends StatefulWidget {
  const NouveauTravailPage({super.key});

  @override
  State<NouveauTravailPage> createState() => _NouveauTravailPageState();
}

class _NouveauTravailPageState extends State<NouveauTravailPage> {
  final _cloudinaryService = CloudinaryService();
  final _service = TravailService();
  final _notificationService = NotificationService();
  final _titreController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _coutController = TextEditingController();

  TravailCategorie _selectedCategorie = TravailCategorie.autre;
  TravailUrgence _selectedUrgence = TravailUrgence.moyenne;
  DateTime? _dateSouhaitee;
  bool _isLoading = false;
  String? _userName;
  String? _userEmail;
  String? _userId;
  String? _residenceId;
  final List<_PickedImage> _selectedImages = [];

  @override
  void initState() {
    super.initState();
    _loadUserContext();
  }

  @override
  void dispose() {
    _titreController.dispose();
    _descriptionController.dispose();
    _coutController.dispose();
    super.dispose();
  }

  Future<void> _loadUserContext() async {
    final user = AuthService().currentUser;
    if (user != null) {
      final userModel = await AuthService().getCurrentUserModel();
      if (!mounted) return;
      setState(() {
        _userId = user.uid;
        _userName = userModel?.fullName ?? user.email?.split('@').first;
        _userEmail = user.email;
        _residenceId = userModel?.residence;
      });
    }
  }

  Future<void> _pickImages() async {
    if (_selectedImages.length >= 5) {
      _showSnackBar("Vous pouvez ajouter jusqu'à 5 photos");
      return;
    }

    final picker = ImagePicker();
    final picked = await picker.pickMultiImage(imageQuality: 85);
    if (picked.isEmpty) return;

    final room = 5 - _selectedImages.length;
    final limited = picked.take(room).toList();

    final newImages = <_PickedImage>[];
    for (final image in limited) {
      final bytes = await image.readAsBytes();
      newImages.add(_PickedImage(name: image.name, bytes: bytes));
    }

    if (!mounted) return;
    setState(() => _selectedImages.addAll(newImages));
  }

  void _removeImage(int index) {
    setState(() => _selectedImages.removeAt(index));
  }

  Future<List<TravailPhotoModel>> _uploadPhotos(String userId) async {
    final photos = <TravailPhotoModel>[];
    for (final image in _selectedImages) {
      final url = await _cloudinaryService.uploadImageBytes(
        image.bytes,
        folder: 'syndipro/travaux',
      );
      if (url != null && url.isNotEmpty) {
        photos.add(TravailPhotoModel(
          url: url,
          cloudinaryId: '',
          dateAjout: DateTime.now(),
          ajoutePar: userId,
        ));
      }
    }
    return photos;
  }

  Future<void> _submit() async {
    if (_titreController.text.trim().isEmpty) {
      _showSnackBar('Veuillez saisir un titre');
      return;
    }
    if (_descriptionController.text.trim().isEmpty) {
      _showSnackBar('Veuillez saisir une description');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final uid = _userId ?? '';
      final uploadedPhotos = await _uploadPhotos(uid);

      final travail = TravailModel(
        id: '',
        titre: _titreController.text.trim(),
        description: _descriptionController.text.trim(),
        categorie: _selectedCategorie,
        urgence: _selectedUrgence,
        statut: TravailStatut.enAttente,
        demandeurId: uid,
        demandeurNom: _userName,
        demandeurEmail: _userEmail,
        residenceId: _residenceId,
        dateDemande: DateTime.now(),
        dateSouhaitee: _dateSouhaitee,
        coutEstime: double.tryParse(_coutController.text),
        photos: uploadedPhotos,
        createdAt: DateTime.now(),
      );

      final created = await _service.createTravail(travail);

      await Future.wait([
        _notificationService.notifyNouvelleDemandeTravaux(
          demandeurId: uid,
          titre: travail.titre,
          travailId: created.id,
        ),
        if (uid.isNotEmpty)
          _notificationService.notifyDemandeTravauxSoumise(
            destinataireId: uid,
            titre: travail.titre,
            travailId: created.id,
          ),
      ]);

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      _showSnackBar('Erreur: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red.shade400),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Demande de travaux'),
        centerTitle: true,
        backgroundColor: AppColors.primaryDark,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            const SizedBox(height: 20),
            _buildForm(),
            const SizedBox(height: 20),
            _buildInfoBox(),
            const SizedBox(height: 24),
            _buildSubmitButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryDark, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.construction, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Demande de travaux',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Décrivez précisément l'intervention souhaitée",
                  style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForm() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTextField(
            controller: _titreController,
            label: 'Titre *',
            hint: 'Ex: Fuite d\'eau dans le couloir',
          ),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _descriptionController,
            label: 'Description *',
            hint: 'Décrivez le problème en détail...',
            maxLines: 4,
          ),
          const SizedBox(height: 16),
          _buildCategorySelector(),
          const SizedBox(height: 16),
          _buildUrgencySelector(),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _coutController,
            label: 'Coût estimé',
            hint: 'Montant en DT',
            keyboardType: TextInputType.number,
            suffix: 'DT',
          ),
          const SizedBox(height: 16),
          _buildDateSelector(),
          const SizedBox(height: 16),
          _buildPhotoSection(),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    String? suffix,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            hintText: hint,
            suffixText: suffix,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.primaryDark, width: 1.5),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildCategorySelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Catégorie *',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<TravailCategorie>(
              value: _selectedCategorie,
              isExpanded: true,
              icon: const Icon(Icons.arrow_drop_down),
              items: TravailCategorie.values.map((cat) {
                final label = travailCategorieLabels[cat] ?? cat.name;
                return DropdownMenuItem(
                  value: cat,
                  child: Text(label, style: const TextStyle(fontSize: 14)),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) setState(() => _selectedCategorie = value);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUrgencySelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Niveau d'urgence *",
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: TravailUrgence.values.map((urg) {
            final selected = _selectedUrgence == urg;
            final color = travailUrgenceColors[urg] ?? Colors.grey;
            return GestureDetector(
              onTap: () => setState(() => _selectedUrgence = urg),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: selected ? color.withOpacity(0.1) : Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: selected ? color : Colors.grey.shade300,
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      travailUrgenceLabels[urg] ?? urg.name,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                        color: selected ? color : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildDateSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Date souhaitée',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: () async {
            final date = await showDatePicker(
              context: context,
              initialDate: _dateSouhaitee ?? DateTime.now(),
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 365)),
            );
            if (date != null) setState(() => _dateSouhaitee = date);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.calendar_today, size: 18, color: Colors.grey.shade600),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _dateSouhaitee != null
                        ? _formatDate(_dateSouhaitee!)
                        : 'Sélectionner une date',
                    style: TextStyle(
                      color: _dateSouhaitee != null
                          ? AppColors.textPrimary
                          : Colors.grey.shade500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPhotoSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Photos',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              '${_selectedImages.length}/5',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
            ),
          ],
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _pickImages,
          icon: const Icon(Icons.add_photo_alternate, size: 18),
          label: const Text('Ajouter des photos'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primaryDark,
            side: BorderSide(color: Colors.grey.shade300),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
        if (_selectedImages.isNotEmpty) ...[
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _selectedImages.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1,
            ),
            itemBuilder: (context, index) {
              final image = _selectedImages[index];
              return Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      image.bytes,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: GestureDetector(
                      onTap: () => _removeImage(index),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close, size: 14, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildInfoBox() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: Colors.blue.shade700, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Votre demande sera examinée par le syndic. Vous recevrez une notification dès qu\'elle sera traitée.',
              style: TextStyle(fontSize: 12, color: Colors.blue.shade700, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton.icon(
        onPressed: _isLoading ? null : _submit,
        icon: _isLoading
            ? const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
        )
            : const Icon(Icons.send, size: 18),
        label: Text(_isLoading ? 'Envoi en cours...' : 'Envoyer la demande'),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class _PickedImage {
  final String name;
  final Uint8List bytes;
  _PickedImage({required this.name, required this.bytes});
}