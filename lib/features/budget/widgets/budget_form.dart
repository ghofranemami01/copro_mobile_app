import 'package:flutter/material.dart';
import 'package:copro_mobile_app/data/models/budget_model.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';

class BudgetForm extends StatefulWidget {
  final LigneBudgetModel? initialLigne;
  final VoidCallback onSave;
  final VoidCallback? onCancel;

  const BudgetForm({
    super.key,
    this.initialLigne,
    required this.onSave,
    this.onCancel,
  });

  @override
  State<BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends State<BudgetForm> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _libelleController;
  late TextEditingController _montantPrevuController;
  late TextEditingController _montantReelController;
  late TextEditingController _fournisseurController;
  late TextEditingController _referenceController;

  late LigneType _selectedType;
  late BudgetCategorie _selectedCategorie;
  late LigneStatut _selectedStatut;
  int? _selectedMois;
  int? _selectedAnnee;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialLigne;
    _libelleController = TextEditingController(text: initial?.libelle);
    _montantPrevuController = TextEditingController(
      text: initial?.montantPrevu.toString() ?? '',
    );
    _montantReelController = TextEditingController(
      text: initial?.montantReel?.toString() ?? '',
    );
    _fournisseurController = TextEditingController(text: initial?.fournisseur);
    _referenceController = TextEditingController(text: initial?.reference);

    _selectedType = initial?.type ?? LigneType.depense;
    _selectedCategorie = initial?.categorie ?? BudgetCategorie.chargesCommunes;
    _selectedStatut = initial?.statut ?? LigneStatut.prevu;
    _selectedMois = initial?.mois;
    _selectedAnnee = initial?.annee ?? DateTime.now().year;
  }

  @override
  void dispose() {
    _libelleController.dispose();
    _montantPrevuController.dispose();
    _montantReelController.dispose();
    _fournisseurController.dispose();
    _referenceController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    widget.onSave();
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Type et Catégorie
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<LigneType>(
                  value: _selectedType,
                  decoration: const InputDecoration(
                    labelText: 'Type *',
                    border: OutlineInputBorder(),
                  ),
                  items: LigneType.values.map((type) {
                    return DropdownMenuItem(
                      value: type,
                      child: Text(
                          type == LigneType.depense ? 'Dépense' : 'Recette'),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _selectedType = value);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<BudgetCategorie>(
                  value: _selectedCategorie,
                  decoration: const InputDecoration(
                    labelText: 'Catégorie *',
                    border: OutlineInputBorder(),
                  ),
                  items: BudgetCategorie.values.map((cat) {
                    return DropdownMenuItem(
                      value: cat,
                      child: Text(BUDGET_CATEGORIE_LABELS[cat]!),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedCategorie = value);
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Libellé
          TextFormField(
            controller: _libelleController,
            decoration: const InputDecoration(
              labelText: 'Libellé *',
              hintText: 'Ex: Charges gardien, Assurance...',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Le libellé est requis';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),

          // Montants
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _montantPrevuController,
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Montant prévu (DT) *',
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
                child: TextFormField(
                  controller: _montantReelController,
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Montant réel (DT)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Statut, Mois, Année
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<LigneStatut>(
                  value: _selectedStatut,
                  decoration: const InputDecoration(
                    labelText: 'Statut',
                    border: OutlineInputBorder(),
                  ),
                  items: LigneStatut.values.map((statut) {
                    return DropdownMenuItem(
                      value: statut,
                      child: Text(LIGNE_STATUT_LABELS[statut]!),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _selectedStatut = value);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<int?>(
                  value: _selectedMois,
                  hint: const Text('Mois'),
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Annuel')),
                    ...List.generate(12, (i) => i + 1).map((mois) {
                      const moisNames = [
                        'Jan',
                        'Fév',
                        'Mar',
                        'Avr',
                        'Mai',
                        'Juin',
                        'Juil',
                        'Août',
                        'Sep',
                        'Oct',
                        'Nov',
                        'Déc'
                      ];
                      return DropdownMenuItem(
                        value: mois,
                        child: Text(moisNames[mois - 1]),
                      );
                    }),
                  ],
                  onChanged: (value) {
                    setState(() => _selectedMois = value);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: _selectedAnnee,
                  decoration: const InputDecoration(
                    labelText: 'Année',
                    border: OutlineInputBorder(),
                  ),
                  items: List.generate(5, (i) => DateTime.now().year - 2 + i)
                      .map((annee) {
                    return DropdownMenuItem(
                      value: annee,
                      child: Text(annee.toString()),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _selectedAnnee = value);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Fournisseur et Référence
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _fournisseurController,
                  decoration: const InputDecoration(
                    labelText: 'Fournisseur',
                    hintText: 'Nom du fournisseur',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _referenceController,
                  decoration: const InputDecoration(
                    labelText: 'Référence',
                    hintText: 'N° contrat, devis...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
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
                  onPressed: _isLoading ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          widget.initialLigne == null ? 'Créer' : 'Modifier'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
