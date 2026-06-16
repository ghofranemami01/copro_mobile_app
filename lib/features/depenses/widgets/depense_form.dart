import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:copro_mobile_app/data/models/depense_model.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';

class DepenseForm extends StatefulWidget {
  final DepenseModel? initialDepense;
  final Function(DepenseModel, {String? fichierPath}) onSave;
  final VoidCallback? onCancel;

  const DepenseForm({
    super.key,
    this.initialDepense,
    required this.onSave,
    this.onCancel,
  });

  @override
  State<DepenseForm> createState() => _DepenseFormState();
}

class _DepenseFormState extends State<DepenseForm> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _libelleController;
  late TextEditingController _descriptionController;
  late TextEditingController _montantController;
  late TextEditingController _referenceController;
  late TextEditingController _beneficiaireController;

  late DepenseCategorie _selectedCategorie;
  late DepenseStatut _selectedStatut;
  late DepenseModePaiement? _selectedModePaiement;
  DateTime? _selectedDateReelle;
  DateTime? _selectedDatePrevue;

  XFile? _selectedFile;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialDepense;
    _libelleController = TextEditingController(text: initial?.libelle);
    _descriptionController = TextEditingController(text: initial?.description);
    _montantController = TextEditingController(
      text: initial?.montant.toString() ?? '',
    );
    _referenceController = TextEditingController(text: initial?.reference);
    _beneficiaireController =
        TextEditingController(text: initial?.beneficiaire);

    _selectedCategorie = initial?.categorie ?? DepenseCategorie.chargesCommunes;
    _selectedStatut = initial?.statut ?? DepenseStatut.prevue;
    _selectedModePaiement = initial?.modePaiement;
    _selectedDateReelle = initial?.dateReelle;
    _selectedDatePrevue = initial?.datePrevue;
  }

  @override
  void dispose() {
    _libelleController.dispose();
    _descriptionController.dispose();
    _montantController.dispose();
    _referenceController.dispose();
    _beneficiaireController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file != null) {
      setState(() => _selectedFile = file);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isUploading = true);

    final depense = DepenseModel(
      id: widget.initialDepense?.id,
      libelle: _libelleController.text.trim(),
      description: _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      categorie: _selectedCategorie,
      montant: double.parse(_montantController.text),
      statut: _selectedStatut,
      datePrevue: _selectedDatePrevue,
      dateReelle: _selectedDateReelle,
      dateCreation: DateTime.now(),
      modePaiement: _selectedModePaiement,
      reference: _referenceController.text.trim().isEmpty
          ? null
          : _referenceController.text.trim(),
      beneficiaire: _beneficiaireController.text.trim().isEmpty
          ? null
          : _beneficiaireController.text.trim(),
    );

    await widget.onSave(depense, fichierPath: _selectedFile?.path);

    if (mounted) {
      setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Libellé
          TextFormField(
            controller: _libelleController,
            decoration: const InputDecoration(
              labelText: 'Libellé *',
              hintText: 'Ex: Réparation ascenseur, Électricité...',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Le libellé est requis';
              }
              if (value.trim().length < 3) {
                return 'Minimum 3 caractères';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),

          // Montant + Date réelle
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _montantController,
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Montant (DT) *',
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
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: _selectedDateReelle ?? DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (date != null) {
                      setState(() => _selectedDateReelle = date);
                    }
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Date réelle',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      _selectedDateReelle != null
                          ? '${_selectedDateReelle!.day}/${_selectedDateReelle!.month}/${_selectedDateReelle!.year}'
                          : 'Sélectionner',
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Catégorie + Statut
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<DepenseCategorie>(
                  value: _selectedCategorie,
                  decoration: const InputDecoration(
                    labelText: 'Catégorie *',
                    border: OutlineInputBorder(),
                  ),
                  items: DepenseCategorie.values.map((cat) {
                    return DropdownMenuItem(
                      value: cat,
                      child: Text(DEPENSE_CATEGORIE_LABELS[cat]!),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedCategorie = value);
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<DepenseStatut>(
                  value: _selectedStatut,
                  decoration: const InputDecoration(
                    labelText: 'Statut',
                    border: OutlineInputBorder(),
                  ),
                  items: DepenseStatut.values.map((statut) {
                    return DropdownMenuItem(
                      value: statut,
                      child: Text(DEPENSE_STATUT_LABELS[statut]!),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _selectedStatut = value);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Mode paiement + Référence
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<DepenseModePaiement?>(
                  value: _selectedModePaiement,
                  decoration: const InputDecoration(
                    labelText: 'Mode de paiement',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('—')),
                    ...DepenseModePaiement.values.map((mode) {
                      return DropdownMenuItem(
                        value: mode,
                        child: Text(DEPENSE_MODE_PAIEMENT_LABELS[mode]!),
                      );
                    }),
                  ],
                  onChanged: (value) {
                    setState(() => _selectedModePaiement = value);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _referenceController,
                  decoration: const InputDecoration(
                    labelText: 'Référence',
                    hintText: 'N° chèque, virement...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Bénéficiaire
          TextFormField(
            controller: _beneficiaireController,
            decoration: const InputDecoration(
              labelText: 'Bénéficiaire',
              hintText: 'Nom du fournisseur',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),

          // Description
          TextFormField(
            controller: _descriptionController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Description',
              hintText: 'Détails supplémentaires...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),

          // Upload facture
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                      _selectedFile != null
                          ? Icons.check_circle
                          : Icons.attach_file,
                      color:
                          _selectedFile != null ? Colors.green : Colors.grey),
                  title: Text(_selectedFile != null
                      ? _selectedFile!.name
                      : 'Ajouter une facture (optionnel)'),
                  trailing: _selectedFile != null
                      ? IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => setState(() => _selectedFile = null),
                        )
                      : null,
                  onTap: _pickFile,
                ),
                if (_selectedFile != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Format: PDF, JPG, PNG (max 5 Mo)',
                      style:
                          TextStyle(fontSize: 10, color: Colors.grey.shade500),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Message solde (si dépense PAYEE)
          if (_selectedStatut == DepenseStatut.payee)
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: const Row(
                children: [
                  Icon(Icons.warning, size: 16, color: Colors.orange),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Cette dépense sera soustraite immédiatement du solde de caisse.',
                      style: TextStyle(fontSize: 11, color: Colors.orange),
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 20),

          // Actions
          Row(
            children: [
              if (widget.onCancel != null)
                Expanded(
                  child: OutlinedButton(
                    onPressed: widget.onCancel,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Annuler'),
                  ),
                ),
              if (widget.onCancel != null) const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _isUploading ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: _isUploading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          widget.initialDepense == null ? 'Créer' : 'Modifier'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
