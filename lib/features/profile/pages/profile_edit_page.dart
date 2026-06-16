import 'dart:io';
import 'package:flutter/foundation.dart'; // Pour kIsWeb
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:copro_mobile_app/data/models/user_model.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class ProfileEditPage extends StatefulWidget {
  final UserModel userModel;

  const ProfileEditPage({super.key, required this.userModel});

  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  final _firestoreService = FirestoreService();
  final _authService = AuthService();
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();

  late TextEditingController _fullNameController;
  late TextEditingController _phoneController;

  File? _imageFile;
  Uint8List? _webImage;

  final bool _hasParking =
      false; // Conservé pour l'affichage mais non modifiable
  bool _isUploading = false;
  bool _hasError = false;
  String? _errorMessage;
  String? _currentPhotoUrl;

  final String _cloudName = 'ddp41xqud';
  final String _uploadPreset = 'syndicpro';

  late Map<String, dynamic> _originalData;

  // Détection Web
  bool get _isWeb => kIsWeb;

  @override
  void initState() {
    super.initState();
    _initializeControllers();
  }

  void _initializeControllers() {
    _currentPhotoUrl = widget.userModel.photoUrl;

    _fullNameController =
        TextEditingController(text: widget.userModel.fullName ?? '');
    _phoneController =
        TextEditingController(text: widget.userModel.phone ?? '');

    _originalData = {
      'fullName': widget.userModel.fullName ?? '',
      'phone': widget.userModel.phone ?? '',
      'photoUrl': widget.userModel.photoUrl ?? '',
    };
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  bool get _hasChanges {
    return _fullNameController.text.trim() != _originalData['fullName'] ||
        _phoneController.text.trim() != _originalData['phone'] ||
        _imageFile != null ||
        _webImage != null;
    // Note: _hasParking n'est pas inclus car non modifiable
  }

  Future<String?> _uploadToCloudinary(File imageFile) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/image/upload'),
      );

      request.fields['upload_preset'] = _uploadPreset;
      request.fields['folder'] = 'syndipro/profiles';

      request.files
          .add(await http.MultipartFile.fromPath('file', imageFile.path));

      final res = await request.send();
      final response = await http.Response.fromStream(res);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['secure_url'];
      }
      return null;
    } catch (e) {
      print('❌ Erreur upload: $e');
      return null;
    }
  }

  Future<String?> _uploadToCloudinaryWeb(Uint8List bytes) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/image/upload'),
      );

      request.fields['upload_preset'] = _uploadPreset;
      request.fields['folder'] = 'syndipro/profiles';

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: 'profile.jpg',
        ),
      );

      final res = await request.send();
      final response = await http.Response.fromStream(res);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['secure_url'];
      }
      return null;
    } catch (e) {
      print('❌ Erreur upload web: $e');
      return null;
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    if (!_hasChanges) {
      _showSnackBar('Aucune modification', AppColors.warning);
      Navigator.pop(context);
      return;
    }

    setState(() => _isUploading = true);

    try {
      String? photoUrl = _currentPhotoUrl;

      if (_imageFile != null) {
        photoUrl = await _uploadToCloudinary(_imageFile!);
      } else if (_webImage != null) {
        photoUrl = await _uploadToCloudinaryWeb(_webImage!);
      }

      final updates = {
        'fullName': _fullNameController.text.trim(),
        'phone': _phoneController.text.trim(),
        // hasParking n'est pas inclus car non modifiable
      };

      if (photoUrl != null) {
        updates['photoUrl'] = photoUrl;
      }

      print('🟡 Mise à jour du profil: $updates');

      await _firestoreService.updateUser(widget.userModel.uid, updates);

      await _authService.updateProfile(
        displayName: _fullNameController.text.trim(),
        photoUrl: photoUrl,
      );

      await _firestoreService.normalizeUserFields(widget.userModel.uid);

      if (mounted) {
        _showSnackBar('Profil mis à jour avec succès', AppColors.success);
        Navigator.pop(context, true);
      }
    } catch (e) {
      print('❌ Erreur sauvegarde: $e');
      setState(() {
        _hasError = true;
        _errorMessage = e.toString();
      });
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  void _showSnackBar(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _pickImage() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (picked != null) {
        if (_isWeb) {
          final bytes = await picked.readAsBytes();
          setState(() => _webImage = bytes);
        } else {
          setState(() => _imageFile = File(picked.path));
        }
        _showSnackBar('Image sélectionnée', AppColors.success);
      }
    } catch (e) {
      _showSnackBar('Erreur lors de la sélection', AppColors.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return ErrorScreen(
        message: _errorMessage ?? 'Erreur inconnue',
        onRetry: () => setState(() => _hasError = false),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        title: 'Modifier le profil',
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 8),
            child: TextButton(
              onPressed: (_hasChanges && !_isUploading) ? _saveProfile : null,
              style: TextButton.styleFrom(
                backgroundColor:
                    _hasChanges ? AppColors.primaryDark : Colors.transparent,
                foregroundColor: _hasChanges ? Colors.white : Colors.white54,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
              child: const Text(
                'Enregistrer',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          )
        ],
      ),
      body: Stack(
        children: [
          Container(
            color: AppColors.background,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(8),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    // Photo de profil
                    _buildPhotoSection(),
                    const SizedBox(height: 6),

                    // Section Informations personnelles (modifiable)
                    _buildPersonalInfoSection(),
                    const SizedBox(height: 6),

                    // Section Résidence avec parking (lecture seule)
                    _buildResidenceSection(),

                    const SizedBox(height: 6),
                  ],
                ),
              ),
            ),
          ),

          // Overlay de chargement
          if (_isUploading)
            Container(
              color: Colors.black54,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(
                            AppColors.primaryDark),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Mise à jour...',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPhotoSection() {
    return GestureDetector(
      onTap: _pickImage,
      child: Stack(
        children: [
          Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: CircleAvatar(
              radius: 50,
              backgroundImage: _getImageProvider(),
              backgroundColor: Colors.grey[200],
              child: (_imageFile == null &&
                      _webImage == null &&
                      (_currentPhotoUrl == null || _currentPhotoUrl!.isEmpty))
                  ? Icon(Icons.person, size: 50, color: AppColors.textSecondary)
                  : null,
            ),
          ),
          Positioned(
            bottom: 3,
            right: 3,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.primaryDark,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1),
              ),
              child: const Icon(
                Icons.camera_alt,
                color: Colors.white,
                size: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  ImageProvider _getImageProvider() {
    if (_imageFile != null) return FileImage(_imageFile!);
    if (_webImage != null) return MemoryImage(_webImage!);
    if (_currentPhotoUrl != null && _currentPhotoUrl!.isNotEmpty) {
      return NetworkImage(_currentPhotoUrl!);
    }
    return const AssetImage('assets/default_avatar.png');
  }

  Widget _buildPersonalInfoSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // En-tête de section
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryDark.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.person_outline,
                    color: AppColors.primaryDark, size: 20),
              ),
              const SizedBox(width: 12),
              Text(
                'Informations personnelles',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Champ Nom complet
          TextFormField(
            controller: _fullNameController,
            decoration: InputDecoration(
              labelText: 'Nom complet',
              labelStyle: TextStyle(color: AppColors.textSecondary),
              prefixIcon: Icon(Icons.person, color: AppColors.primaryDark),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide:
                    BorderSide(color: AppColors.textSecondary.withOpacity(0.3)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide:
                    BorderSide(color: AppColors.textSecondary.withOpacity(0.3)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: AppColors.primaryDark, width: 2),
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Le nom complet est requis';
              }
              return null;
            },
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),

          // Champ Téléphone
          TextFormField(
            controller: _phoneController,
            decoration: InputDecoration(
              labelText: 'Téléphone',
              labelStyle: TextStyle(color: AppColors.textSecondary),
              prefixIcon: Icon(Icons.phone, color: AppColors.primaryDark),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide:
                    BorderSide(color: AppColors.textSecondary.withOpacity(0.3)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide:
                    BorderSide(color: AppColors.textSecondary.withOpacity(0.3)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: AppColors.primaryDark, width: 2),
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            keyboardType: TextInputType.phone,
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
    );
  }

  Widget _buildResidenceSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // En-tête de section
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.primaryDark.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Icon(Icons.apartment,
                    color: AppColors.primaryDark, size: 20),
              ),
              const SizedBox(width: 12),
              Text(
                'Résidence',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Badge "Lecture seule"

          // Informations résidence
          _buildInfoRow(
            icon: Icons.location_city,
            label: 'Résidence',
            value: widget.userModel.residence.isNotEmpty
                ? widget.userModel.residence
                : 'Non spécifié',
          ),
          const SizedBox(height: 6),

          _buildInfoRow(
            icon: Icons.business,
            label: 'Bâtiment',
            value: widget.userModel.building?.isNotEmpty == true
                ? widget.userModel.building!
                : 'Non spécifié',
          ),
          const SizedBox(height: 6),

          _buildInfoRow(
            icon: Icons.home,
            label: 'Appartement',
            value: widget.userModel.apartmentNumber?.isNotEmpty == true
                ? widget.userModel.apartmentNumber!
                : 'Non spécifié',
          ),
          const SizedBox(height: 6),

          _buildInfoRow(
            icon: Icons.stairs,
            label: 'Étage',
            value: widget.userModel.floor > 0
                ? '${widget.userModel.floor}'
                : 'Non spécifié',
          ),
          const SizedBox(height: 6),

          // Parking (lecture seule dans la section résidence)
          _buildInfoRow(
            icon: _hasParking ? Icons.local_parking : Icons.no_accounts,
            label: 'Parking',
            value: _hasParking ? 'Oui' : 'Non',
            valueColor: _hasParking ? AppColors.success : AppColors.error,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 15,
          decoration: BoxDecoration(
            color: Colors.grey.withOpacity(0.1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, size: 16, color: AppColors.textSecondary),
        ),
        const SizedBox(width: 6),
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: (valueColor ?? AppColors.textPrimary).withOpacity(0.05),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              value,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: valueColor ?? AppColors.textPrimary,
              ),
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }
}
