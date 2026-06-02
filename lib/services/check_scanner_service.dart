import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:flutter/material.dart';

class CheckScannerService {
  final ImagePicker _picker = ImagePicker();
  late final TextRecognizer _textRecognizer;

  CheckScannerService() {
    _textRecognizer = TextRecognizer();
  }

  // Scanner un chèque depuis la caméra
  Future<File?> pickImageFromCamera() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
        imageQuality: 80,
      );
      if (image != null) {
        return File(image.path);
      }
      return null;
    } catch (e) {
      print('Erreur caméra: $e');
      return null;
    }
  }

  // Scanner un chèque depuis la galerie
  Future<File?> pickImageFromGallery() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      if (image != null) {
        return File(image.path);
      }
      return null;
    } catch (e) {
      print('Erreur galerie: $e');
      return null;
    }
  }

  // Extraire les informations du chèque
  Future<Map<String, String>> extractCheckInfo(File imageFile) async {
    try {
      final InputImage inputImage = InputImage.fromFile(imageFile);
      final RecognizedText recognizedText = await _textRecognizer.processImage(inputImage);

      String fullText = '';
      for (TextBlock block in recognizedText.blocks) {
        for (TextLine line in block.lines) {
          fullText += '${line.text} ';
        }
      }

      print('Texte extrait: $fullText');

      return _parseCheckInfo(fullText);
    } catch (e) {
      print('Erreur lors de l\'extraction: $e');
      return {
        'bankName': '',
        'checkNumber': '',
        'amount': '',
        'date': '',
      };
    }
  }

  // Parser les informations extraites
  Map<String, String> _parseCheckInfo(String text) {
    final Map<String, String> result = {
      'bankName': '',
      'checkNumber': '',
      'amount': '',
      'date': '',
    };

    final String upperText = text.toUpperCase();

    // Liste des banques tunisiennes
    final List<String> bankNames = [
      'BIAT', 'BH', 'ATB', 'STB', 'UIB', 'BT', 'ZITOUNA',
      'AMEN', 'TUNISIANA', 'QNB', 'BNA', 'BFT', 'BTE',
      'BANQUE', 'BH BANK', 'ATB BANK', 'STB BANK'
    ];

    // Extraction du nom de la banque
    for (String bank in bankNames) {
      if (upperText.contains(bank)) {
        result['bankName'] = bank;
        break;
      }
    }

    // Extraction du numéro de chèque (généralement 7-8 chiffres)
    final RegExp checkNumberRegex = RegExp(r'\b\d{6,8}\b');
    final match = checkNumberRegex.firstMatch(upperText);
    if (match != null) {
      result['checkNumber'] = match.group(0)!;
    }

    // Extraction du montant (ex: 150.00, 150, 150,500)
    final RegExp amountRegex = RegExp(r'(\d+[\.,]\d{2})|(\d{3,5})');
    final amountMatch = amountRegex.firstMatch(upperText);
    if (amountMatch != null) {
      String amount = amountMatch.group(0)!;
      amount = amount.replaceAll(',', '.');
      // Convertir en double et reformater
      try {
        final double amountValue = double.parse(amount);
        result['amount'] = amountValue.toStringAsFixed(2);
      } catch (e) {
        result['amount'] = amount;
      }
    }

    // Extraction de la date (ex: 12/05/2024, 12-05-2024)
    final RegExp dateRegex = RegExp(r'\b(\d{1,2}[/-]\d{1,2}[/-]\d{2,4})\b');
    final dateMatch = dateRegex.firstMatch(upperText);
    if (dateMatch != null) {
      result['date'] = dateMatch.group(0)!;
    }

    return result;
  }

  void dispose() {
    _textRecognizer.close();
  }
}