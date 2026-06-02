import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../../../models/dette_model.dart';
import '../../../../services/payment_pdf_service.dart';
import '../../../../services/unified_payment_service.dart';
import '../../../../utils/constants.dart';


class FIFOPaymentDialog extends StatefulWidget {
  final String appartementId;
  final String appartementNumero;
  final String coproprietaireId;
  final String coproprietaireNom;
  final VoidCallback onSuccess;

  const FIFOPaymentDialog({
    super.key,
    required this.appartementId,
    required this.appartementNumero,
    required this.coproprietaireId,
    required this.coproprietaireNom,
    required this.onSuccess,
  });

  @override
  State<FIFOPaymentDialog> createState() => _FIFOPaymentDialogState();

  static Future<void> show({
    required BuildContext context,
    required String appartementId,
    required String appartementNumero,
    required String coproprietaireId,
    required String coproprietaireNom,
    required VoidCallback onSuccess,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => LayoutBuilder(
        builder: (context, constraints) {
          final isSmallScreen = constraints.maxWidth < 600;
          return Dialog(
            insetPadding: EdgeInsets.symmetric(
              horizontal: isSmallScreen ? 16 : 24,
              vertical: isSmallScreen ? 16 : 24,
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isSmallScreen ? double.infinity : 600,
                maxHeight: isSmallScreen ? MediaQuery.of(context).size.height * 0.9 : 750,
              ),
              child: FIFOPaymentDialog(
                appartementId: appartementId,
                appartementNumero: appartementNumero,
                coproprietaireId: coproprietaireId,
                coproprietaireNom: coproprietaireNom,
                onSuccess: onSuccess,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FIFOPaymentDialogState extends State<FIFOPaymentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _montantController = TextEditingController();
  final _referenceController = TextEditingController();
  String _modePaiement = 'especes';
  bool _isLoading = false;
  bool _isInitialLoading = true;
  String? _errorMessage;
  List<DetteModel> _dettes = [];
  List<DetteModel> _avances = [];
  double _totalDettes = 0;
  double _totalAvances = 0;
  double _montantSaisi = 0;

  bool _isScanning = false;
  File? _checkImage;
  Map<String, String> _extractedCheckInfo = {};
  TextRecognizer? _textRecognizer;
  final ImagePicker _imagePicker = ImagePicker();

  final _service = UnifiedPaymentService();

  static const _modesPaiement = [
    {'value': 'especes', 'label': 'Espèces', 'icon': Icons.money, 'color': Color(0xFF10B981)},
    {'value': 'cheque', 'label': 'Chèque', 'icon': Icons.receipt, 'color': Color(0xFF3B82F6)},
    {'value': 'virement', 'label': 'Virement', 'icon': Icons.account_balance, 'color': Color(0xFF8B5CF6)},
  ];

  String _getMonthName(int month) {
    const months = [
      'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
      'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
    ];
    return months[month - 1];
  }

  bool _isFutureMonth(int mois, int annee) {
    final now = DateTime.now();
    final dateDette = DateTime(annee, mois);
    final dateActuelle = DateTime(now.year, now.month);
    return dateDette.isAfter(dateActuelle);
  }

  @override
  void initState() {
    super.initState();
    _loadDettes();
    _montantController.addListener(_onMontantChanged);
    _initTextRecognizer();
  }

  void _initTextRecognizer() {
    try {
      _textRecognizer = TextRecognizer();
    } catch (e) {
      print('Erreur initialisation TextRecognizer: $e');
    }
  }

  @override
  void dispose() {
    _montantController.removeListener(_onMontantChanged);
    _montantController.dispose();
    _referenceController.dispose();
    _textRecognizer?.close();
    super.dispose();
  }

  void _onMontantChanged() {
    setState(() {
      _montantSaisi = double.tryParse(_montantController.text) ?? 0;
    });
  }

  Future<void> _loadDettes() async {
    setState(() {
      _isInitialLoading = true;
      _errorMessage = null;
    });

    try {
      final query = await FirebaseFirestore.instance
          .collection('dettes')
          .where('appartementId', isEqualTo: widget.appartementId)
          .get();

      if (query.docs.isEmpty) {
        setState(() {
          _dettes = [];
          _avances = [];
          _totalDettes = 0;
          _totalAvances = 0;
          _isInitialLoading = false;
        });
        return;
      }

      double totalDettes = 0;
      double totalAvances = 0;
      List<DetteModel> dettesList = [];
      List<DetteModel> avancesList = [];

      for (var doc in query.docs) {
        final dette = DetteModel.fromFirestore(doc);
        if (dette.statut != 'PAYEE' && dette.montantRestant > 0.01) {
          final isFuture = _isFutureMonth(dette.mois ?? 1, dette.annee ?? DateTime.now().year);

          if (isFuture) {
            totalAvances += dette.montantRestant;
            avancesList.add(dette);
          } else {
            totalDettes += dette.montantRestant;
            dettesList.add(dette);
          }
        }
      }

      dettesList.sort((a, b) {
        final yearCompare = (a.annee ?? 0).compareTo(b.annee ?? 0);
        if (yearCompare != 0) return yearCompare;
        return (a.mois ?? 0).compareTo(b.mois ?? 0);
      });

      avancesList.sort((a, b) {
        final yearCompare = (a.annee ?? 0).compareTo(b.annee ?? 0);
        if (yearCompare != 0) return yearCompare;
        return (a.mois ?? 0).compareTo(b.mois ?? 0);
      });

      setState(() {
        _dettes = dettesList;
        _avances = avancesList;
        _totalDettes = totalDettes;
        _totalAvances = totalAvances;
        _isInitialLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Impossible de charger les dettes';
        _isInitialLoading = false;
      });
    }
  }

  Future<void> _scanCheck() async {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Scanner un chèque',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            ListTile(
              leading: const Icon(Icons.camera_alt, size: 28),
              title: const Text('Prendre une photo'),
              subtitle: const Text('Utiliser la caméra pour photographier le chèque'),
              onTap: () async {
                Navigator.pop(context);
                await _processCheckImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, size: 28),
              title: const Text('Choisir dans la galerie'),
              subtitle: const Text('Sélectionner une photo existante'),
              onTap: () async {
                Navigator.pop(context);
                await _processCheckImage(ImageSource.gallery);
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Future<void> _processCheckImage(ImageSource source) async {
    setState(() {
      _isScanning = true;
    });

    try {
      final XFile? image = await _imagePicker.pickImage(
        source: source,
        imageQuality: 90,
      );

      if (image != null) {
        final imageFile = File(image.path);
        setState(() {
          _checkImage = imageFile;
        });

        _showLoadingDialog();

        final info = await _extractCheckInfo(imageFile);

        if (mounted) {
          Navigator.pop(context);
        }

        setState(() {
          _extractedCheckInfo = info;
        });

        if (mounted) {
          _showExtractedInfoDialog();
        }
      }
    } catch (e) {
      if (mounted) {
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        }
        _showError('Erreur lors du scan: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isScanning = false;
        });
      }
    }
  }

  void _showLoadingDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Analyse du chèque en cours...',
              style: TextStyle(color: Colors.grey[700]),
            ),
          ],
        ),
      ),
    );
  }

  Future<Map<String, String>> _extractCheckInfo(File imageFile) async {
    if (_textRecognizer == null) return {};

    try {
      final inputImage = InputImage.fromFile(imageFile);
      final recognizedText = await _textRecognizer!.processImage(inputImage);

      String fullText = '';
      for (TextBlock block in recognizedText.blocks) {
        for (TextLine line in block.lines) {
          fullText += '${line.text} ';
        }
      }

      print('=== TEXTE EXTRAIT DU CHÈQUE ===');
      print(fullText);
      print('================================');

      final Map<String, String> parsedInfo = _genericParseCheckInfo(fullText);

      parsedInfo['fullText'] = fullText.isNotEmpty ? fullText : '';

      return parsedInfo;
    } catch (e) {
      print('Erreur extraction: $e');
      return {
        'bankName': 'Non détecté',
        'checkNumber': 'Non détecté',
        'amount': 'Non détecté',
        'date': 'Non détecté',
        'fullText': '',
      };
    }
  }

  double _parseAmountFromWords(String words) {
    final Map<String, int> numberMap = {
      'un': 1, 'une': 1, 'deux': 2, 'trois': 3, 'quatre': 4, 'cinq': 5,
      'six': 6, 'sept': 7, 'huit': 8, 'neuf': 9, 'dix': 10,
      'onze': 11, 'douze': 12, 'treize': 13, 'quatorze': 14, 'quinze': 15,
      'seize': 16, 'vingt': 20, 'trente': 30, 'quarante': 40, 'cinquante': 50,
      'soixante': 60, 'soixante-dix': 70, 'quatre-vingts': 80, 'quatre-vingt': 80,
      'quatre-vingt-dix': 90, 'cent': 100, 'mille': 1000, 'million': 1000000,
    };

    String cleanWords = words.toLowerCase()
        .replaceAll('-', ' ')
        .replaceAll(' et ', ' ')
        .replaceAll(RegExp(r'[^a-z ]'), '');

    final List<String> wordList = cleanWords.split(RegExp(r'\s+'));
    int total = 0;
    int current = 0;

    for (String word in wordList) {
      if (numberMap.containsKey(word)) {
        int value = numberMap[word]!;
        if (value == 100 || value == 1000 || value == 1000000) {
          if (current == 0) current = 1;
          current *= value;
          total += current;
          current = 0;
        } else {
          current += value;
        }
      }
    }

    total += current;

    if (words.contains('millimes') || words.contains('centime')) {
      final RegExp millimesPattern = RegExp(r'(\d+)\s*(?:millimes|centime)');
      final millimesMatch = millimesPattern.firstMatch(words);
      if (millimesMatch != null) {
        int millimes = int.tryParse(millimesMatch.group(1)!) ?? 0;
        return total + (millimes / 1000);
      }
      if (words.contains('neuf cent quatre vingts')) return total + 0.980;
      if (words.contains('cinquante')) return total + 0.050;
      if (words.contains('cent')) return total + 0.100;
    }

    return total.toDouble();
  }

  Map<String, String> _genericParseCheckInfo(String text) {
    final Map<String, String> result = {
      'bankName': 'Non détecté',
      'checkNumber': 'Non détecté',
      'amount': 'Non détecté',
      'date': 'Non détecté',
    };

    if (text.isEmpty) return result;

    print('Texte original: $text');

    String cleanedText = text
        .replaceAll(RegExp(r'[^\w\s\d\.,\-/:]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    print('Texte nettoyé: $cleanedText');

    // Détection du numéro de chèque
    String? bestCheckNumber;

    final RegExp checkPattern1 = RegExp(
      r'[Cc]h[ée]?que\s*[Nn][°°\s]*\s*([A-Za-z0-9]{4,20})',
      caseSensitive: false,
    );
    final match1 = checkPattern1.firstMatch(cleanedText);
    if (match1 != null) {
      bestCheckNumber = match1.group(1)!;
      print('Numéro chèque pattern1: $bestCheckNumber');
    }

    if (bestCheckNumber == null) {
      final RegExp checkPattern2 = RegExp(
        r'[Nn][°°\s]*\s*([A-Za-z0-9]{4,20})',
        caseSensitive: false,
      );
      final match2 = checkPattern2.firstMatch(cleanedText);
      if (match2 != null) {
        String candidate = match2.group(1)!;
        if (candidate.contains(RegExp(r'[A-Za-z]')) &&
            candidate.contains(RegExp(r'\d')) &&
            candidate.length >= 4) {
          bestCheckNumber = candidate;
          print('Numéro chèque pattern2: $bestCheckNumber');
        }
      }
    }

    if (bestCheckNumber == null) {
      final RegExp checkPattern3 = RegExp(r'\b([A-Za-z0-9]{5,12})\b');
      final matches = checkPattern3.allMatches(cleanedText);
      for (var match in matches) {
        String candidate = match.group(1)!;
        if (candidate.contains(RegExp(r'[A-Za-z]')) &&
            candidate.contains(RegExp(r'\d'))) {
          bestCheckNumber = candidate;
          print('Numéro chèque pattern3: $bestCheckNumber');
          break;
        }
      }
    }

    if (bestCheckNumber != null) {
      result['checkNumber'] = bestCheckNumber;
    }

    // Extraction du montant
    String? extractedAmountText;

    final RegExp bpPattern = RegExp(
      r'B\.?P\.?D?\s+(\d+(?:[.,]\d{3})?(?:[.,]\d{2,3})?)\s*(?:DT|TND)',
      caseSensitive: false,
    );
    final bpMatch = bpPattern.firstMatch(cleanedText);
    if (bpMatch != null) {
      extractedAmountText = bpMatch.group(1)!;
      print('Montant BP trouvé: $extractedAmountText');
    }

    if (extractedAmountText == null) {
      final RegExp amountPattern = RegExp(
        r'(\d+(?:[.,]\d{2,3})?)\s*(?:DT|TND)',
        caseSensitive: false,
      );
      final match = amountPattern.firstMatch(cleanedText);
      if (match != null) {
        extractedAmountText = match.group(1)!;
        print('Montant avec DT trouvé: $extractedAmountText');
      }
    }

    if (extractedAmountText == null) {
      final RegExp commaPattern = RegExp(r'\b(\d+,\d{2,3})\b');
      final commaMatch = commaPattern.firstMatch(cleanedText);
      if (commaMatch != null) {
        extractedAmountText = commaMatch.group(1)!;
        print('Nombre avec virgule décimale trouvé: $extractedAmountText');
      }
    }

    if (extractedAmountText == null) {
      final RegExp dotPattern = RegExp(r'\b(\d+\.\d{2,3})\b');
      final dotMatch = dotPattern.firstMatch(cleanedText);
      if (dotMatch != null) {
        extractedAmountText = dotMatch.group(1)!;
        print('Nombre avec point décimal trouvé: $extractedAmountText');
      }
    }

    if (extractedAmountText == null) {
      final RegExp longNumberPattern = RegExp(r'\b(\d{5,15})\b');
      final longMatch = longNumberPattern.firstMatch(cleanedText);
      if (longMatch != null) {
        extractedAmountText = longMatch.group(1)!;
        print('Nombre long trouvé: $extractedAmountText');
      }
    }

    if (extractedAmountText == null) {
      final RegExp allNumbersPattern = RegExp(r'(\d+(?:[.,]\d+)?)');
      final matches = allNumbersPattern.allMatches(cleanedText);
      String? largestNumber;
      double largestValue = 0;
      for (var match in matches) {
        String candidate = match.group(1)!;
        String testCandidate = candidate.replaceAll(',', '.');
        double value = double.tryParse(testCandidate) ?? 0;
        if (value > largestValue && value > 100) {
          largestValue = value;
          largestNumber = candidate;
        }
      }
      if (largestNumber != null) {
        extractedAmountText = largestNumber;
        print('Plus grand nombre trouvé: $extractedAmountText');
      }
    }

    if (extractedAmountText == null) {
      final RegExp lettersPattern = RegExp(
        r'(?:vingt|trente|quarante|cinquante|soixante|cent|mille|million|milliard|un|deux|trois|quatre|cinq|six|sept|huit|neuf|dix|onze|douze|treize|quatorze|quinze|seize)\s*(?:vingt|trente|quarante|cinquante|soixante|cent|mille|million|milliard|\s)*\s*(?:dinars|dinar)',
        caseSensitive: false,
      );
      final lettersMatch = lettersPattern.firstMatch(cleanedText.toLowerCase());
      if (lettersMatch != null) {
        String amountInLetters = lettersMatch.group(0)!;
        print('Montant en lettres trouvé: $amountInLetters');
        double parsedAmount = _parseAmountFromWords(amountInLetters);
        if (parsedAmount > 0) {
          extractedAmountText = parsedAmount.toString().replaceAll('.', ',');
          print('Montant en lettres parsé: $extractedAmountText');
        }
      }
    }

    if (extractedAmountText != null) {
      result['amount_raw'] = extractedAmountText;
      String calcAmount = extractedAmountText.replaceAll(',', '.');
      double amountValue = double.tryParse(calcAmount) ?? 0;
      result['amount'] = amountValue.toStringAsFixed(3);
      print('Montant original complet: ${result['amount_raw']}');
      print('Montant calculé complet: ${result['amount']}');
    }

    // Extraction de la banque
    final List<String> bankNames = [
      'attijari', 'biat', 'bh', 'atb', 'stb', 'uib', 'bt',
      'zitouna', 'amen', 'tunisiana', 'qnb', 'bna', 'bft', 'bte'
    ];

    final String lowerText = cleanedText.toLowerCase();
    for (String bank in bankNames) {
      if (lowerText.contains(bank)) {
        result['bankName'] = bank[0].toUpperCase() + bank.substring(1);
        print('Banque trouvée: ${result['bankName']}');
        break;
      }
    }

    // Extraction de la date
    final RegExp datePattern = RegExp(r'\b(0?[1-9]|[12][0-9]|3[01])[/.-](0?[1-9]|1[0-2])[/.-](\d{4})\b');
    final dateMatch = datePattern.firstMatch(cleanedText);
    if (dateMatch != null) {
      String day = dateMatch.group(1)!;
      String month = dateMatch.group(2)!;
      String year = dateMatch.group(3)!;
      result['date'] = '$day/$month/$year';
      print('Date trouvée: ${result['date']}');
    }

    print('=== RÉSULTAT FINAL ===');
    print('Banque: ${result['bankName']}');
    print('N° Chèque: ${result['checkNumber']}');
    print('Montant original: ${result['amount_raw']}');
    print('Montant calculé: ${result['amount']}');
    print('Date: ${result['date']}');
    print('=====================');

    return result;
  }

  void _showExtractedInfoDialog() {
    final isCheckNumberDetected = _extractedCheckInfo['checkNumber'] != 'Non détecté' &&
        _extractedCheckInfo['checkNumber'] != null &&
        _extractedCheckInfo['checkNumber']!.isNotEmpty;
    final isAmountDetected = _extractedCheckInfo['amount_raw'] != 'Non détecté' &&
        _extractedCheckInfo['amount_raw'] != null &&
        _extractedCheckInfo['amount_raw']!.isNotEmpty;

    final TextEditingController editCheckNumberController = TextEditingController(
      text: isCheckNumberDetected ? _extractedCheckInfo['checkNumber']! : '',
    );
    final TextEditingController editAmountController = TextEditingController(
      text: isAmountDetected ? _extractedCheckInfo['amount_raw']! : '',
    );

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return Dialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 600,
                maxHeight: MediaQuery.of(context).size.height * 0.85,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: (isCheckNumberDetected || isAmountDetected) ? Colors.green.shade50 : Colors.orange.shade50,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(28),
                        topRight: Radius.circular(28),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          (isCheckNumberDetected || isAmountDetected) ? Icons.check_circle : Icons.warning,
                          color: (isCheckNumberDetected || isAmountDetected) ? Colors.green : Colors.orange,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            (isCheckNumberDetected || isAmountDetected)
                                ? 'Informations extraites du chèque'
                                : 'Extraction partielle - Saisie manuelle',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: (isCheckNumberDetected || isAmountDetected) ? Colors.green.shade700 : Colors.orange.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_checkImage != null)
                            Container(
                              height: 140,
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                image: DecorationImage(
                                  image: FileImage(_checkImage!),
                                  fit: BoxFit.cover,
                                ),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                            ),
                          Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '🏦 Banque',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.grey[700]),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: Text(
                                    _extractedCheckInfo['bankName'] ?? 'Non détecté',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      color: _extractedCheckInfo['bankName'] != 'Non détecté' ? Colors.green.shade700 : Colors.grey,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '🔢 Numéro de chèque',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.grey[700]),
                                ),
                                const SizedBox(height: 6),
                                TextField(
                                  controller: editCheckNumberController,
                                  decoration: InputDecoration(
                                    hintText: 'Ex: 12345678 ou 1234t05',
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
                                      borderSide: BorderSide(color: AppColors.primaryDark, width: 2),
                                    ),
                                    filled: true,
                                    fillColor: Colors.white,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  ),
                                  style: const TextStyle(fontSize: 15),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '💰 Montant (DT)',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.grey[700]),
                                ),
                                const SizedBox(height: 6),
                                TextField(
                                  controller: editAmountController,
                                  decoration: InputDecoration(
                                    hintText: 'Ex: 22435,980',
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
                                      borderSide: BorderSide(color: AppColors.primaryDark, width: 2),
                                    ),
                                    filled: true,
                                    fillColor: Colors.white,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                    suffixText: 'DT',
                                    suffixStyle: const TextStyle(fontWeight: FontWeight.w500),
                                  ),
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  style: const TextStyle(fontSize: 15),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '📅 Date',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.grey[700]),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: Text(
                                    _extractedCheckInfo['date'] ?? 'Non détecté',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      color: _extractedCheckInfo['date'] != 'Non détecté' ? Colors.green.shade700 : Colors.grey,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!isCheckNumberDetected && !isAmountDetected) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.orange.shade200),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline, color: Colors.orange.shade700, size: 20),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Aucune information n\'a pu être extraite automatiquement. Veuillez saisir les données manuellement.',
                                      style: TextStyle(fontSize: 13, color: Colors.orange.shade700),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (_extractedCheckInfo['fullText']?.isNotEmpty == true) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Texte brut détecté par l\'OCR:',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey[600]),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _extractedCheckInfo['fullText']!,
                                    style: TextStyle(fontSize: 11, color: Colors.grey[500], height: 1.4),
                                    maxLines: 4,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: Colors.grey.shade200)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.pop(context);
                              setState(() {
                                _checkImage = null;
                                _extractedCheckInfo = {};
                              });
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: const Text('Annuler'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.pop(context);
                              _scanCheck();
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              side: BorderSide(color: Colors.blue),
                            ),
                            child: const Text('Re-scanner'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              final editedCheckNumber = editCheckNumberController.text.trim();
                              final editedAmountRaw = editAmountController.text.trim();

                              // Stocker le numéro de chèque dans extractedCheckInfo (PAS dans referenceController)
                              if (editedCheckNumber.isNotEmpty) {
                                _extractedCheckInfo['checkNumber'] = editedCheckNumber;
                              }

                              if (editedAmountRaw.isNotEmpty) {
                                String amountForCalc = editedAmountRaw.replaceAll(',', '.');
                                double amount = double.tryParse(amountForCalc) ?? 0;
                                if (amount > 0) {
                                  _montantController.text = amount.toStringAsFixed(3);
                                  _extractedCheckInfo['amount_raw'] = editedAmountRaw;
                                  _extractedCheckInfo['amount'] = amount.toStringAsFixed(3);
                                }
                              }

                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Informations appliquées avec succès'),
                                  backgroundColor: Colors.green,
                                  duration: Duration(seconds: 2),
                                ),
                              );

                              setState(() {});
                            },
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              backgroundColor: AppColors.primaryDark,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: const Text('Utiliser'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCheckPreview() {
    if (_checkImage == null || _modePaiement != 'cheque') return const SizedBox.shrink();

    // Utiliser UNIQUEMENT le numéro de chèque extrait, pas la référence
    final displayCheckNumber = (_extractedCheckInfo['checkNumber'] != 'Non détecté'
        ? _extractedCheckInfo['checkNumber']
        : null);

    final isCheckNumberDetected = displayCheckNumber != null && displayCheckNumber.isNotEmpty;
    final isAmountDetected = _extractedCheckInfo['amount_raw'] != 'Non détecté' &&
        _extractedCheckInfo['amount_raw'] != null &&
        _extractedCheckInfo['amount_raw']!.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              _checkImage!,
              width: 55,
              height: 55,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  width: 55,
                  height: 55,
                  color: Colors.grey.shade200,
                  child: const Icon(Icons.broken_image, size: 30),
                );
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Chèque scanné',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey[700]),
                ),
                const SizedBox(height: 2),
                if (_extractedCheckInfo['bankName']?.isNotEmpty == true && _extractedCheckInfo['bankName'] != 'Non détecté')
                  Text(
                    '🏦 ${_extractedCheckInfo['bankName']}',
                    style: TextStyle(fontSize: 10, color: Colors.grey[500]),
                  ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (isCheckNumberDetected)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '🔢 $displayCheckNumber',
                          style: TextStyle(fontSize: 10, color: Colors.green[700]),
                        ),
                      ),
                    if (isAmountDetected)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '💰 ${_extractedCheckInfo['amount_raw']} DT',
                          style: TextStyle(fontSize: 10, color: Colors.green[700]),
                        ),
                      ),
                    if (!isCheckNumberDetected && !isAmountDetected)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Aucune donnée extraite',
                          style: TextStyle(fontSize: 10, color: Colors.grey[500]),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit, size: 18),
            onPressed: () => _showExtractedInfoDialog(),
            tooltip: 'Modifier',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            onPressed: () {
              setState(() {
                _checkImage = null;
                _extractedCheckInfo = {};
              });
            },
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Future<void> _processPayment() async {
    if (!_formKey.currentState!.validate()) return;

    final montant = _montantSaisi;
    if (montant <= 0) {
      _showError('Veuillez entrer un montant valide');
      return;
    }

    setState(() => _isLoading = true);

    try {
      String? numCheque;
      String? banqueEmettrice;
      String? dateCheque;

      if (_modePaiement == 'cheque') {
        // Le numéro de chèque vient UNIQUEMENT de l'OCR ou de la saisie manuelle
        if (_extractedCheckInfo['checkNumber'] != null &&
            _extractedCheckInfo['checkNumber'] != 'Non détecté') {
          numCheque = _extractedCheckInfo['checkNumber'];
        }

        if (_extractedCheckInfo['bankName'] != null &&
            _extractedCheckInfo['bankName'] != 'Non détecté') {
          banqueEmettrice = _extractedCheckInfo['bankName'];
        }

        if (_extractedCheckInfo['date'] != null &&
            _extractedCheckInfo['date'] != 'Non détecté') {
          dateCheque = _extractedCheckInfo['date'];
        }

        print('📝 Infos chèque à enregistrer:');
        print('   - numCheque: $numCheque');
        print('   - banqueEmettrice: $banqueEmettrice');
        print('   - dateCheque: $dateCheque');
        print('   - reference: générée automatiquement (ne pas confondre)');
      }

      final result = await _service.processPaymentFIFO(
        appartementId: widget.appartementId,
        coproprietaireId: widget.coproprietaireId,
        coproprietaireNom: widget.coproprietaireNom,
        montant: montant,
        modePaiement: _modePaiement,
        reference: null, // Laisser null pour génération automatique
        numCheque: numCheque,
        banqueEmettrice: banqueEmettrice,
        dateCheque: dateCheque,
      );

      if (!mounted) return;

      if (result['success'] == true) {
        await _showSuccessDialog(result);
        widget.onSuccess();
        if (mounted) Navigator.pop(context);
      } else {
        _showError(result['message'] ?? 'Une erreur est survenue');
      }
    } catch (e) {
      print('❌ Erreur dans _processPayment: $e');
      _showError('Erreur: ${e.toString()}');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showSuccessDialog(Map<String, dynamic> result) async {
    final montantPaye = result['montantPaye'] as double;
    final montantRestant = result['montantRestant'] as double;
    final reference = result['reference'] as String;
    final moisPayes = result['moisPayes'] as List<Map<String, dynamic>>;
    final datePaiement = DateTime.now();

    await showDialog(
      context: context,
      builder: (context) => LayoutBuilder(
        builder: (context, constraints) {
          final isSmallScreen = constraints.maxWidth < 600;
          return Dialog(
            insetPadding: EdgeInsets.symmetric(
              horizontal: isSmallScreen ? 16 : 24,
              vertical: isSmallScreen ? 16 : 24,
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
            child: Container(
              width: isSmallScreen ? double.infinity : 540,
              constraints: BoxConstraints(
                maxHeight: isSmallScreen ? MediaQuery.of(context).size.height * 0.85 : 650,
              ),
              child: _SuccessDialogContent(
                montantPaye: montantPaye,
                montantRestant: montantRestant,
                reference: reference,
                datePaiement: datePaiement,
                modePaiement: _modePaiement,
                moisPayes: moisPayes,
                appartementNumero: widget.appartementNumero,
                coproprietaireNom: widget.coproprietaireNom,
                onPrint: () => _printReceipt(result),
                formatCurrency: _service.formatCurrency,
                getMonthName: _getMonthName,
                getModePaiementLabel: _getModePaiementLabel,
                isFutureMonth: _isFutureMonth,
              ),
            ),
          );
        },
      ),
    );
  }

  String _getModePaiementLabel(String mode) {
    final found = _modesPaiement.firstWhere((m) => m['value'] == mode, orElse: () => {'label': mode});
    return found['label'] as String;
  }

  Future<void> _printReceipt(Map<String, dynamic> result) async {
    try {
      final moisPayes = result['moisPayes'] as List<Map<String, dynamic>>;
      final montantPaye = result['montantPaye'] as double;
      final reference = result['reference'] as String;

      final paymentData = {
        'reference': reference,
        'montant': montantPaye,
        'modePaiement': _modePaiement,
        'date': DateTime.now().toIso8601String().split('T').first,
        'status': 'paid',
      };

      final List<Map<String, dynamic>> moisPayesForPdf = moisPayes.map((mp) {
        return {
          'mois': mp['mois'],
          'annee': mp['annee'],
          'montantPaye': mp['montantPaye'],
          'chargeMensuelle': mp['montantPaye'],
          'isFullPayment': mp['estComplet'],
          'isFuture': _isFutureMonth(mp['mois'], mp['annee']),
        };
      }).toList();

      await PaymentPdfService.generateReceipt(
        row: {
          'apartment': widget.appartementNumero,
          'coproprietaire': widget.coproprietaireNom,
          'residenceName': 'Résidence',
        },
        payment: paymentData,
        formatCurrency: _service.formatCurrency,
        getMonthName: _getMonthName,
        getModePaiementLabel: _getModePaiementLabel,
        montantPaye: montantPaye,
        modePaiement: _modePaiement,
        reference: reference,
        resteCredit: result['montantRestant'] as double,
        moisPayes: moisPayesForPdf,
      );
    } catch (e) {
      if (mounted) {
        _showError('Erreur lors de l\'impression: $e');
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildDettesList(),
                    const SizedBox(height: 10),
                    _buildMontantField(),
                    const SizedBox(height: 10),
                    _buildModePaiement(),
                    _buildCheckPreview(),
                  ],
                ),
              ),
            ),
          ),
          _buildActions(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
      decoration: BoxDecoration(
        color: AppColors.primaryDark,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(28),
          topRight: Radius.circular(28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.payment, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nouveau paiement',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withOpacity(0.9),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Appartement ${widget.appartementNumero}',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white.withOpacity(0.7),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      widget.coproprietaireNom,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withOpacity(0.5),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDettesList() {
    if (_isInitialLoading) {
      return Container(
        padding: const EdgeInsets.all(32),
        decoration: _buildCardDecoration(),
        child: const Column(
          children: [
            SizedBox(
              width: 32,
              height: 32,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(height: 12),
            Text('Chargement des dettes...', style: TextStyle(color: Colors.grey, fontSize: 12)),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: _buildCardDecoration(),
        child: Column(
          children: [
            Icon(Icons.error_outline, size: 40, color: Colors.red.shade300),
            const SizedBox(height: 12),
            Text(_errorMessage!, style: const TextStyle(color: Colors.grey, fontSize: 12)),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _loadDettes,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Réessayer', style: TextStyle(fontSize: 12)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryDark,
                side: BorderSide(color: AppColors.primaryDark),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
          ],
        ),
      );
    }

    if (_dettes.isEmpty && _avances.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: _buildCardDecoration(backgroundColor: Colors.orange.shade50),
        child: Row(
          children: [
            Icon(Icons.check_circle_outline, color: Colors.orange.shade600, size: 18),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Aucune dette ou avance pour cet appartement',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        if (_dettes.isNotEmpty)
          Container(
            decoration: _buildCardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.warning_amber, size: 12, color: Colors.red.shade700),
                            const SizedBox(width: 4),
                            Text(
                              'DETTES IMPAYÉES',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.red.shade700),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Text(
                        ' ${_totalDettes.toStringAsFixed(2)} DT',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.red),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 0, thickness: 0.5),
                ListView.separated(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _dettes.length,
                  separatorBuilder: (_, __) => const Divider(height: 0, indent: 12, thickness: 0.5),
                  itemBuilder: (context, index) {
                    final dette = _dettes[index];
                    final isFirst = index == 0;
                    final mois = dette.mois ?? 1;
                    final annee = dette.annee ?? DateTime.now().year;

                    return Container(
                      color: isFirst ? AppColors.primaryDark.withOpacity(0.04) : null,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          if (isFirst)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(colors: [AppColors.primaryDark, Color(0xFF0B2B5E)]),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                '1er',
                                style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                              ),
                            )
                          else
                            const Icon(Icons.access_time, size: 12, color: Colors.grey),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${_getMonthName(mois)} $annee',
                                  style: TextStyle(
                                    fontWeight: isFirst ? FontWeight.w600 : FontWeight.normal,
                                    fontSize: 12,
                                  ),
                                ),
                                if (_montantSaisi > 0 && isFirst && _montantSaisi < dette.montantRestant)
                                  Text(
                                    'Paiement partiel',
                                    style: TextStyle(fontSize: 10, color: Colors.orange.shade600),
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            '${dette.montantRestant.toStringAsFixed(2)} DT',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                              color: isFirst && _montantSaisi > 0 && _montantSaisi < dette.montantRestant
                                  ? Colors.orange
                                  : Colors.red.shade700,
                            ),
                          ),
                          if (isFirst && _montantSaisi > 0 && _montantSaisi < dette.montantRestant)
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: Text(
                                '→ ${(dette.montantRestant - _montantSaisi).toStringAsFixed(2)}',
                                style: const TextStyle(fontSize: 10, color: Colors.grey),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

        if (_dettes.isEmpty && _avances.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            decoration: _buildCardDecoration(backgroundColor: Colors.blue.shade50),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.calendar_today, size: 12, color: Colors.blue.shade700),
                            const SizedBox(width: 4),
                            Text(
                              'AVANCES',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.blue.shade700),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Total: ${_totalAvances.toStringAsFixed(2)} DT',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.blue.shade700),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 0, thickness: 0.5),
                ListView.separated(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _avances.length,
                  separatorBuilder: (_, __) => const Divider(height: 0, indent: 12, thickness: 0.5),
                  itemBuilder: (context, index) {
                    final avance = _avances[index];
                    final mois = avance.mois ?? 1;
                    final annee = avance.annee ?? DateTime.now().year;

                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          Icon(Icons.trending_up, size: 12, color: Colors.blue.shade600),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${_getMonthName(mois)} $annee',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          Text(
                            '${avance.montantRestant.toStringAsFixed(2)} DT',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                              color: Colors.blue.shade700,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMontantField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Montant à payer', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        const SizedBox(height: 4),
        TextFormField(
          controller: _montantController,
          keyboardType: TextInputType.numberWithOptions(decimal: true),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
          decoration: InputDecoration(
            hintText: '0,00',
            hintStyle: const TextStyle(fontSize: 14),
            suffixText: 'DT',
            suffixStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.primaryDark, width: 1.5),
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) return 'Veuillez entrer un montant';
            final montant = double.tryParse(value);
            if (montant == null || montant <= 0) return 'Montant invalide';
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildModePaiement() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Mode de paiement', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final isSmall = constraints.maxWidth < 400;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ..._modesPaiement.map((mode) {
                  final isSelected = _modePaiement == mode['value'];
                  return ChoiceChip(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(mode['icon'] as IconData, size: isSmall ? 14 : 16),
                        if (!isSmall) const SizedBox(width: 6),
                        if (!isSmall) Text(mode['label'] as String, style: const TextStyle(fontSize: 13)),
                      ],
                    ),
                    selected: isSelected,
                    onSelected: (_) => setState(() => _modePaiement = mode['value'] as String),
                    selectedColor: (mode['color'] as Color).withOpacity(0.15),
                    backgroundColor: Colors.grey.shade50,
                    labelStyle: TextStyle(
                      fontSize: isSmall ? 12 : 13,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                    ),
                    shape: StadiumBorder(
                      side: BorderSide(
                        color: isSelected ? mode['color'] as Color : Colors.grey.shade300,
                        width: 1,
                      ),
                    ),
                    padding: EdgeInsets.symmetric(horizontal: isSmall ? 10 : 14, vertical: isSmall ? 6 : 8),
                  );
                }).toList(),
                if (_modePaiement == 'cheque')
                  GestureDetector(
                    onTap: _isScanning ? null : _scanCheck,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.blue, width: 0.8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _isScanning
                              ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                              : const Icon(Icons.camera_alt, size: 14, color: Colors.blue),
                          const SizedBox(width: 6),
                          Text(
                            _isScanning ? 'Scan...' : 'Scanner',
                            style: TextStyle(fontSize: 11, color: Colors.blue),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildActions() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _isLoading ? null : () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                side: BorderSide(color: Colors.grey.shade400),
              ),
              child: const Text('Annuler', style: TextStyle(fontSize: 13)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton(
              onPressed: _isLoading ? null : _processPayment,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                backgroundColor: AppColors.primaryDark,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: _isLoading
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Valider', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            ),
          ),
        ],
      ),
    );
  }

  BoxDecoration _buildCardDecoration({Color? backgroundColor}) {
    return BoxDecoration(
      color: backgroundColor ?? Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.grey.shade200, width: 0.5),
      boxShadow: [
        BoxShadow(
          color: Colors.grey.shade50,
          blurRadius: 4,
          offset: const Offset(0, 1),
        ),
      ],
    );
  }
}

class _SuccessDialogContent extends StatelessWidget {
  final double montantPaye;
  final double montantRestant;
  final String reference;
  final DateTime datePaiement;
  final String modePaiement;
  final List<Map<String, dynamic>> moisPayes;
  final String appartementNumero;
  final String coproprietaireNom;
  final VoidCallback onPrint;
  final String Function(double) formatCurrency;
  final String Function(int) getMonthName;
  final String Function(String) getModePaiementLabel;
  final bool Function(int, int) isFutureMonth;

  const _SuccessDialogContent({
    required this.montantPaye,
    required this.montantRestant,
    required this.reference,
    required this.datePaiement,
    required this.modePaiement,
    required this.moisPayes,
    required this.appartementNumero,
    required this.coproprietaireNom,
    required this.onPrint,
    required this.formatCurrency,
    required this.getMonthName,
    required this.getModePaiementLabel,
    required this.isFutureMonth,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(28),
              topRight: Radius.circular(28),
            ),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade100,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.check_circle, color: Colors.green.shade700, size: 40),
              ),
              const SizedBox(height: 12),
              const Text(
                'Paiement effectué !',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Réf: $reference',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoSection(
                  title: 'INFORMATIONS',
                  children: [
                    _buildInfoItem('Montant payé', formatCurrency(montantPaye), Colors.green.shade700),
                    _buildInfoItem('Date', '${datePaiement.day}/${datePaiement.month}/${datePaiement.year}', null),
                    _buildInfoItem('Mode', getModePaiementLabel(modePaiement), null),
                    _buildInfoItem('Appartement', appartementNumero, null),
                  ],
                ),
                const SizedBox(height: 16),
                _buildInfoSection(
                  title: 'DÉTAIL',
                  children: moisPayes.asMap().entries.map((entry) {
                    final index = entry.key;
                    final mp = entry.value;
                    final mois = mp['mois'] as int;
                    final annee = mp['annee'] as int;
                    final montantPayeMois = mp['montantPaye'] as double;
                    final estComplet = mp['estComplet'] as bool;
                    final isFirst = index == 0;
                    final isFuture = isFutureMonth(mois, annee);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isFuture ? Colors.blue.shade50 : (isFirst ? AppColors.primaryDark.withOpacity(0.05) : Colors.transparent),
                        borderRadius: BorderRadius.circular(10),
                        border: isFirst && !isFuture ? Border.all(color: AppColors.primaryDark.withOpacity(0.2)) : null,
                      ),
                      child: Row(
                        children: [
                          if (isFirst && !isFuture)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(colors: [AppColors.primaryDark, Color(0xFF0B2B5E)]),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                '1er',
                                style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                              ),
                            )
                          else if (isFuture)
                            Icon(Icons.trending_up, size: 12, color: Colors.blue.shade600)
                          else
                            const Icon(Icons.arrow_forward_ios, size: 10, color: Colors.grey),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${getMonthName(mois)} $annee',
                                  style: TextStyle(
                                    fontWeight: (isFirst && !isFuture) ? FontWeight.w600 : FontWeight.normal,
                                    fontSize: 12,
                                  ),
                                ),
                                if (isFuture)
                                  Text(
                                    'Avance',
                                    style: TextStyle(fontSize: 9, color: Colors.blue.shade600),
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            formatCurrency(montantPayeMois),
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                              color: isFuture ? Colors.blue.shade700 : (estComplet ? Colors.green.shade700 : Colors.orange.shade700),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isFuture ? Colors.blue.shade50 : (estComplet ? Colors.green.shade50 : Colors.orange.shade50),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              isFuture ? 'A' : (estComplet ? 'S' : 'P'),
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: isFuture ? Colors.blue.shade700 : (estComplet ? Colors.green.shade700 : Colors.orange.shade700),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      _buildRecapItem('Total payé', formatCurrency(montantPaye), Colors.green.shade700),
                      if (montantRestant > 0.01)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: _buildRecapItem('Reste', formatCurrency(montantRestant), Colors.red.shade600),
                        ),
                    ],
                  ),
                ),
                if (montantRestant > 0.01)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, size: 16, color: Colors.blue.shade700),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Crédit restant: ${formatCurrency(montantRestant)}',
                              style: TextStyle(fontSize: 11, color: Colors.blue.shade700),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: Colors.grey.shade200)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onPrint,
                  icon: const Icon(Icons.print, size: 16),
                  label: const Text('Imprimer', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    backgroundColor: AppColors.primaryDark,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Fermer', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInfoSection({required String title, required List<Widget> children}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade500,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),
        ...children,
      ],
    );
  }

  Widget _buildInfoItem(String label, String value, [Color? valueColor]) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
          Text(
            value,
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: valueColor),
          ),
        ],
      ),
    );
  }

  Widget _buildRecapItem(String label, String value, Color color) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12)),
        Text(
          value,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color),
        ),
      ],
    );
  }
}