import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// OCR service using ML Kit Text Recognition for cheque scanning.
/// - Pick image from camera/gallery with `pickImageFromCamera` / `pickImageFromGallery`.
/// - Call `recognizeFromFile` with the returned XFile to get the detected text.
/// - Use `extractCheckInfo` to get structured cheque data.
class OcrService {
  static final OcrService _instance = OcrService._internal();
  factory OcrService() => _instance;
  OcrService._internal();

  final ImagePicker _picker = ImagePicker();
  TextRecognizer? _textRecognizer;

  void _ensureSupported() {
    if (kIsWeb) {
      throw UnsupportedError(
        'La reconnaissance de texte ML Kit n\'est pas disponible sur Web. Utilisez l\'application mobile.',
      );
    }
  }

  TextRecognizer get _recognizer {
    _ensureSupported();
    return _textRecognizer ??=
        TextRecognizer(script: TextRecognitionScript.latin);
  }

  Future<XFile?> pickImageFromCamera({int imageQuality = 80}) async {
    _ensureSupported();
    return _picker.pickImage(
        source: ImageSource.camera, imageQuality: imageQuality);
  }

  Future<XFile?> pickImageFromGallery({int imageQuality = 80}) async {
    _ensureSupported();
    return _picker.pickImage(
        source: ImageSource.gallery, imageQuality: imageQuality);
  }

  Future<String> recognizeFromFile(XFile file) async {
    final inputImage = InputImage.fromFilePath(file.path);
    final recognizedText = await _recognizer.processImage(inputImage);
    return recognizedText.text;
  }

  /// ✅ Nouvelle méthode: Extraire les informations structurées d'un chèque
  Future<Map<String, String>> extractCheckInfo(XFile file) async {
    final recognizedText = await recognizeFromFile(file);
    return _parseCheckInfo(recognizedText);
  }

  /// ✅ Nouvelle méthode: Parser le texte OCR pour extraire les données du chèque
  Map<String, String> _parseCheckInfo(String text) {
    final Map<String, String> result = {
      'bankName': '',
      'checkNumber': '',
      'amount': '',
      'date': '',
      'agence': '',
      'titulaireCompte': '',
      'numeroCompte': '',
      'aLOrdreDe': '',
      'lieuEmission': '',
      'montantLettres': '',
      'fullText': text,
    };

    if (text.isEmpty) return result;

    String cleanedText = text
        .replaceAll(RegExp(r'[^\w\s\d\.,\-/:@]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    debugPrint('📝 OCR - Texte nettoyé: $cleanedText');

    // 1. Extraction du numéro de chèque
    String? bestCheckNumber;
    final RegExp checkPattern = RegExp(
      r'(?:CH[ÈE]QUE|CHEQUE)[:\s]*N[°°\s]*([A-Z0-9]{4,20})',
      caseSensitive: false,
    );
    final match = checkPattern.firstMatch(cleanedText);
    if (match != null) {
      bestCheckNumber = match.group(1);
    } else {
      final RegExp numPattern = RegExp(r'\b([A-Z0-9]{6,15})\b');
      final numMatch = numPattern.firstMatch(cleanedText);
      if (numMatch != null) bestCheckNumber = numMatch.group(1);
    }
    if (bestCheckNumber != null) {
      result['checkNumber'] = bestCheckNumber;
      debugPrint('✅ Numéro chèque: $bestCheckNumber');
    }

    // 2. Extraction de la banque
    final List<String> bankNames = [
      'attijari', 'biat', 'bh', 'atb', 'stb', 'uib', 'bt',
      'zitouna', 'amen', 'tunisiana', 'qnb', 'bna', 'bft', 'bte'
    ];
    final String lowerText = cleanedText.toLowerCase();
    for (String bank in bankNames) {
      if (lowerText.contains(bank)) {
        result['bankName'] = bank[0].toUpperCase() + bank.substring(1);
        debugPrint('✅ Banque trouvée: ${result['bankName']}');
        break;
      }
    }

    // 3. Extraction de l'agence
    final RegExp agencePattern = RegExp(
      r'Agence\s*[:\s]*([A-Za-z0-9\s]{2,30})',
      caseSensitive: false,
    );
    final agenceMatch = agencePattern.firstMatch(cleanedText);
    if (agenceMatch != null) {
      result['agence'] = agenceMatch.group(1)!.trim();
      debugPrint('✅ Agence trouvée: ${result['agence']}');
    }

    // 4. Extraction du titulaire du compte
    final RegExp titulairePattern = RegExp(
      r'Titulaire\s*[:\s]*([A-Za-zÀ-ÿ\s]{2,50})',
      caseSensitive: false,
    );
    final titulaireMatch = titulairePattern.firstMatch(cleanedText);
    if (titulaireMatch != null) {
      result['titulaireCompte'] = titulaireMatch.group(1)!.trim();
      debugPrint('✅ Titulaire trouvé: ${result['titulaireCompte']}');
    }

    // 5. Extraction du numéro de compte (RIB)
    final RegExp ribPattern = RegExp(r'\b(TN\d{20}|\d{20})\b');
    final ribMatch = ribPattern.firstMatch(cleanedText);
    if (ribMatch != null) {
      result['numeroCompte'] = ribMatch.group(0)!;
      debugPrint('✅ RIB trouvé: ${result['numeroCompte']}');
    }



    // 7. Extraction du lieu d'émission
    final RegExp lieuPattern = RegExp(
    r'(?:Fait\s+[àa]|Lieu\s*[:\s]*)([A-Za-zÀ-ÿ\s]{2,30})',
    caseSensitive: false,
    );
    final lieuMatch = lieuPattern.firstMatch(cleanedText);
    if (lieuMatch != null) {
    result['lieuEmission'] = lieuMatch.group(1)!.trim();
    debugPrint('✅ Lieu émission: ${result['lieuEmission']}');
    }



    // 9. Extraction du montant en chiffres
    String? extractedAmountText;
    final RegExp amountPattern = RegExp(
    r'(\d+(?:[.,]\d{3})?(?:[.,]\d{2,3})?)\s*(?:DT|TND|Dinars)',
    caseSensitive: false,
    );
    final amountMatch = amountPattern.firstMatch(cleanedText);
    if (amountMatch != null) {
    extractedAmountText = amountMatch.group(1)!;
    } else {
    final RegExp numberPattern = RegExp(r'\b(\d{4,10}(?:[.,]\d{2,3})?)\b');
    final numberMatch = numberPattern.firstMatch(cleanedText);
    if (numberMatch != null) extractedAmountText = numberMatch.group(1);
    }
    if (extractedAmountText != null) {
    String calcAmount = extractedAmountText.replaceAll(',', '.');
    double amountValue = double.tryParse(calcAmount) ?? 0;
    result['amount'] = amountValue.toStringAsFixed(3);
    debugPrint('✅ Montant extrait: ${result['amount']} DT');
    }

    // 10. Extraction de la date
    final RegExp datePattern = RegExp(
    r'\b(0?[1-9]|[12][0-9]|3[01])[/.-](0?[1-9]|1[0-2])[/.-](\d{4})\b',
    );
    final dateMatch = datePattern.firstMatch(cleanedText);
    if (dateMatch != null) {
    String day = dateMatch.group(1)!;
    String month = dateMatch.group(2)!;
    String year = dateMatch.group(3)!;
    result['date'] = '$day/$month/$year';
    debugPrint('✅ Date trouvée: ${result['date']}');
    }

    debugPrint('📝 OCR - Résultat final: $result');
    return result;
  }

  /// ✅ Nouvelle méthode: Scanner un chèque et retourner les informations structurées
  Future<Map<String, String>> scanCheque({required ImageSource source}) async {
    final XFile? image = await pickImageFromCamera(imageQuality: 90);
    if (image == null) return {};
    return await extractCheckInfo(image);
  }

  void dispose() {
    _textRecognizer?.close();
    _textRecognizer = null;
  }
}