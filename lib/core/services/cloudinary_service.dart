import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:dio/dio.dart';

class CloudinaryService {
  final String cloudName;
  final String apiKey;
  final String apiSecret;
  final String uploadPreset;

  CloudinaryService({
    this.cloudName = 'ddp41xqud',
    this.apiKey = '',
    this.apiSecret = '',
    this.uploadPreset = 'syndicpro',
  });

  // URL de base pour les uploads
  String get _uploadUrl =>
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload';

  // Upload d'image depuis un fichier (mobile)
  Future<String?> uploadImageFile(
    File imageFile, {
    String? publicId,
    String folder = 'syndipro/profiles',
    void Function(double)? onProgress,
  }) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse(_uploadUrl));

      // Ajouter les paramètres
      request.fields['upload_preset'] = uploadPreset;
      if (publicId != null) {
        request.fields['public_id'] = publicId;
      }
      request.fields['folder'] = folder;

      // Ajouter le fichier
      final file = await http.MultipartFile.fromPath('file', imageFile.path);
      request.files.add(file);

      onProgress?.call(0.5);

      // Envoyer la requête
      final response = await request.send();
      final responseData = await http.Response.fromStream(response);

      if (response.statusCode == 200) {
        final data = jsonDecode(responseData.body);
        onProgress?.call(1.0);
        return data['secure_url']; // URL sécurisée de l'image
      } else {
        print('Erreur upload: ${responseData.body}');
        return null;
      }
    } catch (e) {
      print('Exception upload: $e');
      return null;
    }
  }

  // Upload d'image depuis des bytes (web)
  Future<String?> uploadImageBytes(
    Uint8List bytes, {
    String? publicId,
    String folder = 'syndipro/profiles',
    void Function(double)? onProgress,
  }) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse(_uploadUrl));

      // Ajouter les paramètres
      request.fields['upload_preset'] = uploadPreset;
      if (publicId != null) {
        request.fields['public_id'] = publicId;
      }
      request.fields['folder'] = folder;

      // Ajouter les bytes
      final multipartFile = http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: 'profile_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      request.files.add(multipartFile);

      onProgress?.call(0.5);

      // Envoyer la requête
      final response = await request.send();
      final responseData = await http.Response.fromStream(response);

      if (response.statusCode == 200) {
        final data = jsonDecode(responseData.body);
        onProgress?.call(1.0);
        return data['secure_url'];
      } else {
        print('Erreur upload: ${responseData.body}');
        return null;
      }
    } catch (e) {
      print('Exception upload: $e');
      return null;
    }
  }

  // Upload avec Dio (alternative plus robuste)
  Future<String?> uploadWithDio(dynamic file, {String? publicId}) async {
    try {
      final dio = Dio();

      final formData = FormData.fromMap({
        'upload_preset': uploadPreset,
        'folder': 'syndipro/profiles',
        if (publicId != null) 'public_id': publicId,
        'file': await MultipartFile.fromFile(file.path),
      });

      final response = await dio.post(
        _uploadUrl,
        data: formData,
        options: Options(
          headers: {'Content-Type': 'multipart/form-data'},
        ),
      );

      if (response.statusCode == 200) {
        return response.data['secure_url'];
      }
      return null;
    } catch (e) {
      print('Erreur Dio upload: $e');
      return null;
    }
  }

  // Supprimer une image
  Future<bool> deleteImage(String publicId) async {
    try {
      final timestamp =
          (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();
      final signature = _generateSignature(publicId, timestamp);

      final response = await http.post(
        Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/destroy'),
        body: {
          'public_id': publicId,
          'api_key': apiKey,
          'timestamp': timestamp,
          'signature': signature,
        },
      );

      return response.statusCode == 200;
    } catch (e) {
      print('Erreur suppression: $e');
      return false;
    }
  }

  // Générer une signature (nécessaire pour la suppression)
  String _generateSignature(String publicId, String timestamp) {
    final String stringToSign =
        'public_id=$publicId&timestamp=$timestamp$apiSecret';
    // Note: En production, il est préférable de faire cette signature côté serveur
    // car l'API Secret ne doit pas être exposée dans le code client
    return _sha1(stringToSign);
  }

  // Fonction de hash SHA1 simplifiée
  String _sha1(String input) {
    // À implémenter avec un package comme crypto
    // Pour l'instant, on retourne une valeur factice
    return 'signature_placeholder';
  }
}

// Pour utiliser crypto, ajoutez dans pubspec.yaml:
// crypto: ^3.0.3
