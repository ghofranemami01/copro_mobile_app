import 'package:flutter/material.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/features/paiements/services/ocr_service.dart';
import 'package:image_picker/image_picker.dart';

class PaiementForm extends StatefulWidget {
  final String coproprietaireId;
  final String coproprietaireNom;
  final Function(double, String, String, String?, String?, Map<String, String>?)
      onSubmit;
  final VoidCallback onCancel;
  final bool isLoading;

  const PaiementForm({
    super.key,
    required this.coproprietaireId,
    required this.coproprietaireNom,
    required this.onSubmit,
    required this.onCancel,
    this.isLoading = false,
  });

  @override
  State<PaiementForm> createState() => _PaiementFormState();
}

class _PaiementFormState extends State<PaiementForm> {
  final _formKey = GlobalKey<FormState>();
  final _montantController = TextEditingController();
  final _referenceController = TextEditingController();
  final _notesController = TextEditingController();
  final _ibanSourceController = TextEditingController();
  final _ibanBenefController = TextEditingController();
  final _banqueSourceController = TextEditingController();
  final _beneficiaireController = TextEditingController();
  final _dateEmissionController = TextEditingController();

  String _datePaiement = DateTime.now().toIso8601String().split('T').first;
  String _modePaiement = 'especes';
  bool _ocrLoading = false;
  final OcrService _ocr = OcrService();

  bool get _supportsImageOcr =>
      _modePaiement == 'virement' || _modePaiement == 'cheque';

  String get _bankFieldLabel =>
      _modePaiement == 'cheque' ? 'Banque du chèque' : 'Banque source';

  @override
  void dispose() {
    _montantController.dispose();
    _referenceController.dispose();
    _notesController.dispose();
    _ibanSourceController.dispose();
    _ibanBenefController.dispose();
    _banqueSourceController.dispose();
    _beneficiaireController.dispose();
    _dateEmissionController.dispose();
    _ocr.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // En-tête
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: widget.onCancel,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Nouveau paiement',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      widget.coproprietaireNom,
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(),
          const SizedBox(height: 12),

          // Montant
          TextFormField(
            controller: _montantController,
            keyboardType: TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Montant (DT) *',
              prefixIcon: Icon(Icons.attach_money),
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Montant requis';
              }
              final montant = double.tryParse(value);
              if (montant == null || montant <= 0) {
                return 'Montant invalide';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),

          // Date de paiement
          InkWell(
            onTap: () async {
              final date = await showDatePicker(
                context: context,
                initialDate: DateTime.now(),
                firstDate: DateTime(2020),
                lastDate: DateTime.now(),
              );
              if (date != null) {
                setState(() {
                  _datePaiement = date.toIso8601String().split('T').first;
                });
              }
            },
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Date de paiement *',
                prefixIcon: Icon(Icons.calendar_today),
                border: OutlineInputBorder(),
              ),
              child: Text(_datePaiement),
            ),
          ),
          const SizedBox(height: 12),

          // Mode de paiement
          DropdownButtonFormField<String>(
            key: ValueKey(_modePaiement),
            initialValue: _modePaiement,
            decoration: const InputDecoration(
              labelText: 'Mode de paiement *',
              prefixIcon: Icon(Icons.payment),
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'especes', child: Text('Espèces')),
              DropdownMenuItem(value: 'cheque', child: Text('Chèque')),
              DropdownMenuItem(value: 'virement', child: Text('Virement')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _modePaiement = value);
            },
          ),
          const SizedBox(height: 12),

          // Référence
          TextFormField(
            controller: _referenceController,
            decoration: const InputDecoration(
              labelText: 'Référence (optionnel)',
              prefixIcon: Icon(Icons.numbers),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),

          // Champs spécifiques au mode de paiement
          if (_modePaiement == 'virement') ...[
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _ibanSourceController,
                    decoration: const InputDecoration(
                      labelText: 'IBAN source',
                      prefixIcon: Icon(Icons.account_balance),
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _ibanBenefController,
                    decoration: const InputDecoration(
                      labelText: 'IBAN bénéficiaire',
                      prefixIcon: Icon(Icons.account_balance_wallet),
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],

          if (_supportsImageOcr) ...[
            TextFormField(
              controller: _banqueSourceController,
              decoration: InputDecoration(
                labelText: _bankFieldLabel,
                prefixIcon: const Icon(Icons.account_balance_outlined),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            if (_modePaiement == 'cheque') ...[
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _beneficiaireController,
                      decoration: const InputDecoration(
                        labelText: 'Bénéficiaire du chèque',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _dateEmissionController,
                      decoration: const InputDecoration(
                        labelText: 'Date d’émission',
                        prefixIcon: Icon(Icons.event_note),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: const Text(
                  'L’OCR peut extraire la référence, le montant et la banque à partir d’un chèque.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                ElevatedButton.icon(
                  onPressed:
                      _ocrLoading ? null : () => _scanReceipt(useCamera: true),
                  icon: _ocrLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.camera_alt),
                  label: const Text('Prendre photo'),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed:
                      _ocrLoading ? null : () => _scanReceipt(useCamera: false),
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Importer galerie'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],

          // Notes
          TextFormField(
            controller: _notesController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Notes (optionnel)',
              prefixIcon: Icon(Icons.note),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),

          // Message FIFO
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.shade200),
            ),
            child: Row(
              children: [
                Icon(Icons.account_tree, color: Colors.blue.shade700),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Le paiement sera affecté aux dettes les plus anciennes (FIFO)',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Boutons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: widget.onCancel,
                  child: const Text('Annuler'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: widget.isLoading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                  ),
                  child: widget.isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Enregistrer'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final montant = double.parse(_montantController.text);
    final reference = _referenceController.text.trim().isEmpty
        ? null
        : _referenceController.text.trim();
    final notes = _notesController.text.trim().isEmpty
        ? null
        : _notesController.text.trim();

    await widget.onSubmit(
      montant,
      _datePaiement,
      _modePaiement,
      reference,
      notes,
      _buildPaymentMetadata(),
    );
  }

  // OCR helpers
  Future<void> _scanReceipt({required bool useCamera}) async {
    try {
      setState(() => _ocrLoading = true);
      final XFile? file = useCamera
          ? await _ocr.pickImageFromCamera()
          : await _ocr.pickImageFromGallery();
      if (file == null) return;
      final text = await _ocr.recognizeFromFile(file);
      // Simple heuristics: IBAN, reference/cheque number, montant, bank name
      final iban = _extractIban(text);
      final montant = _extractMontant(text);
      final reference = _extractReference(text) ?? _extractChequeNumber(text);
      final bank = _extractBankName(text);
      final beneficiaire = _extractBeneficiaireCheque(text);
      final dateEmission = _extractDateEmissionCheque(text);

      if (_modePaiement == 'virement' && iban != null) {
        if (_ibanBenefController.text.trim().isEmpty) {
          _ibanBenefController.text = iban;
        } else if (_ibanSourceController.text.trim().isEmpty) {
          _ibanSourceController.text = iban;
        }
      }
      if (reference != null && _referenceController.text.trim().isEmpty) {
        _referenceController.text = reference;
      }
      if (bank != null && _banqueSourceController.text.trim().isEmpty) {
        _banqueSourceController.text = bank;
      }
      if (beneficiaire != null && _beneficiaireController.text.trim().isEmpty) {
        _beneficiaireController.text = beneficiaire;
      }
      if (dateEmission != null && _dateEmissionController.text.trim().isEmpty) {
        _dateEmissionController.text = dateEmission;
      }
      if (montant != null && _montantController.text.trim().isEmpty) {
        _montantController.text = montant.toStringAsFixed(2);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Extraction OCR terminée')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur OCR: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _ocrLoading = false);
      }
    }
  }

  Map<String, String>? _buildPaymentMetadata() {
    final metadata = <String, String>{};

    if (_modePaiement == 'virement') {
      if (_ibanSourceController.text.trim().isNotEmpty) {
        metadata['IBAN source'] = _ibanSourceController.text.trim();
      }
      if (_ibanBenefController.text.trim().isNotEmpty) {
        metadata['IBAN bénéficiaire'] = _ibanBenefController.text.trim();
      }
      if (_banqueSourceController.text.trim().isNotEmpty) {
        metadata['Banque source'] = _banqueSourceController.text.trim();
      }
    }

    if (_modePaiement == 'cheque' &&
        _banqueSourceController.text.trim().isNotEmpty) {
      metadata['Banque du chèque'] = _banqueSourceController.text.trim();
    }

    if (_modePaiement == 'cheque' &&
        _beneficiaireController.text.trim().isNotEmpty) {
      metadata['Bénéficiaire du chèque'] = _beneficiaireController.text.trim();
    }

    if (_modePaiement == 'cheque' &&
        _dateEmissionController.text.trim().isNotEmpty) {
      metadata['Date d’émission'] = _dateEmissionController.text.trim();
    }

    return metadata.isEmpty ? null : metadata;
  }

  String? _extractIban(String text) {
    final compact = text.replaceAll(RegExp(r'\s+'), '');
    final tunisianIban =
        RegExp(r'\bTN\d{2}[0-9A-Z]{18,22}\b', caseSensitive: false)
            .firstMatch(compact);
    if (tunisianIban != null) return tunisianIban.group(0);

    final genericIban =
        RegExp(r'\b[A-Z]{2}\d{2}[0-9A-Z]{11,30}\b', caseSensitive: false)
            .firstMatch(compact);
    return genericIban?.group(0);
  }

  String? _extractBeneficiaireCheque(String text) {
    final normalized = text.replaceAll(RegExp(r'\s+'), ' ');
    final patterns = <RegExp>[
      RegExp(r"(?:à|a)\s+l[‘']ordre\s+de\s*[:\-]?\s*([A-ZÀ-ÿ0-9'\-\s]{2,40})",
          caseSensitive: false),
      RegExp(r"bénéficiaire\s*[:\-]?\s*([A-ZÀ-ÿ0-9'\-\s]{2,40})",
          caseSensitive: false),
      RegExp(r"payable\s+à\s*[:\-]?\s*([A-ZÀ-ÿ0-9'\-\s]{2,40})",
          caseSensitive: false),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(normalized);
      if (match != null) return match.group(1)?.trim();
    }
    return null;
  }

  String? _extractDateEmissionCheque(String text) {
    final normalized = text.replaceAll(RegExp(r'\s+'), ' ');
    final patterns = <RegExp>[
      RegExp(
          r"(?:date\s+d['’]?émission|date\s+emission|émis\s+le)[:\s]*([0-3]?\d[/-][0-1]?\d[/-]\d{4})",
          caseSensitive: false),
      RegExp(r'\b([0-3]?\d[/-][0-1]?\d[/-]\d{4})\b', caseSensitive: false),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(normalized);
      if (match != null) return match.group(1)?.trim();
    }
    return null;
  }

  double? _extractMontant(String text) {
    final normalized =
        text.replaceAll('\u00A0', ' ').replaceAll(RegExp(r'[\r\t]+'), ' ');

    final labeledPatterns = <RegExp>[
      RegExp(
        r"(?:montant|amount|total|somme|paid\s+amount|net\s+amount)[:\s]*([0-9]{1,3}(?:[ .,][0-9]{3})*(?:[.,][0-9]{1,2})?)\s*(?:dt|tnd|dinar(?:s)?)?",
        caseSensitive: false,
      ),
      RegExp(
        r"([0-9]{1,3}(?:[ .,][0-9]{3})*(?:[.,][0-9]{1,2})?)\s*(?:dt|tnd|dinar(?:s)?)",
        caseSensitive: false,
      ),
    ];

    for (final pattern in labeledPatterns) {
      for (final match in pattern.allMatches(normalized)) {
        final raw = match.group(1);
        final parsed = _parseAmountCandidate(raw);
        if (parsed != null) return parsed;
      }
    }

    final fallbackPattern = RegExp(
      r"(?:^|[^0-9])([0-9]{1,3}(?:[ .,][0-9]{3})*(?:[.,][0-9]{1,2})?)(?:[^0-9]|$)",
      caseSensitive: false,
    );

    final candidates = <double>[];
    for (final match in fallbackPattern.allMatches(normalized)) {
      final value = _parseAmountCandidate(match.group(1));
      if (value == null) continue;

      // Ignore values that are likely dates, cheque numbers or references.
      if (value >= 100000) continue;
      if (value == value.roundToDouble() && value <= 31) continue;
      candidates.add(value);
    }

    if (candidates.isEmpty) return null;

    // On un chèque, le montant le plus crédible est souvent le plus grand
    // nombre monétaire visible, pas le premier numéro trouvé.
    candidates.sort((a, b) => a.compareTo(b));
    return candidates.last;
  }

  double? _parseAmountCandidate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;

    final normalized =
        raw.replaceAll('\u00A0', '').replaceAll(' ', '').replaceAll(',', '.');

    return double.tryParse(normalized);
  }

  String? _extractReference(String text) {
    final reg = RegExp(r"(réf(?:érence)?|ref|reference)[:\s]*([A-Z0-9-_/]+)",
        caseSensitive: false);
    final m = reg.firstMatch(text);
    return m?.group(2);
  }

  String? _extractChequeNumber(String text) {
    final normalized = text.replaceAll(RegExp(r'\s+'), ' ');
    final patterns = <RegExp>[
      RegExp(
        r'(?:n[°o]|num(?:é|e)ro|no)\s*(?:de)?\s*(?:ch[èe]que|cheque)[:\s#-]*([A-Z0-9-_/]{4,})',
        caseSensitive: false,
      ),
      RegExp(
        r'(?:ch[èe]que|cheque)[:\s#-]*([A-Z0-9-_/]{4,})',
        caseSensitive: false,
      ),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(normalized);
      return match?.group(1);
    }

    return null;
  }

  String? _extractBankName(String text) {
    final banks = [
      'UIB',
      'BIAT',
      'BNA',
      'STB',
      'ATTIJARI',
      'ATB',
      'AMEN',
      'BH BANK',
      'ZITOUNA'
    ];
    for (final b in banks) {
      if (text.toUpperCase().contains(b)) return b;
    }
    return null;
  }
}
