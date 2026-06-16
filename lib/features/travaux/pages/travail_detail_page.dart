import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/data/models/travail_model.dart';
import 'package:copro_mobile_app/features/travaux/services/travail_service.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';

class TravailDetailPage extends StatefulWidget {
  final String travailId;
  final bool isAdmin;
  final String? userId;

  const TravailDetailPage({
    super.key,
    required this.travailId,
    required this.isAdmin,
    this.userId,
  });

  @override
  State<TravailDetailPage> createState() => _TravailDetailPageState();
}

class _TravailDetailPageState extends State<TravailDetailPage> {
  final TravailService _service = TravailService();
  TravailModel? _travail;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTravail();
  }

  Future<void> _loadTravail() async {
    final travail = await _service.getTravailById(widget.travailId);
    if (!mounted) return;
    setState(() {
      _travail = travail;
      _isLoading = false;
    });
  }

  bool get _isOwner =>
      widget.userId != null && _travail?.demandeurId == widget.userId;

  bool get _canEdit => _isOwner && _travail?.statut == TravailStatut.enAttente;

  bool get _canDelete =>
      widget.isAdmin ||
          (_isOwner && _travail?.statut == TravailStatut.enAttente);

  // ──────────────────────────────────────────────────────────────────────────
  // Dialogues de modification
  // ──────────────────────────────────────────────────────────────────────────

  Future<void> _showEditDialog() async {
    final travail = _travail;
    if (travail == null) return;

    final titleController = TextEditingController(text: travail.titre);
    final descriptionController =
    TextEditingController(text: travail.description);
    TravailCategorie selectedCategorie = travail.categorie;
    TravailUrgence selectedUrgence = travail.urgence;
    DateTime? selectedDateSouhaitee =
        travail.dateSouhaitee ?? DateTime.now().add(const Duration(days: 7));

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('Modifier la demande'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleController,
                    decoration: const InputDecoration(
                      labelText: 'Titre',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descriptionController,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<TravailCategorie>(
                    value: selectedCategorie,
                    decoration: const InputDecoration(
                      labelText: 'Catégorie',
                      border: OutlineInputBorder(),
                    ),
                    items: TravailCategorie.values
                        .map(
                          (categorie) => DropdownMenuItem(
                        value: categorie,
                        child: Text(travailCategorieLabels[categorie]!),
                      ),
                    )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setStateDialog(() => selectedCategorie = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<TravailUrgence>(
                    value: selectedUrgence,
                    decoration: const InputDecoration(
                      labelText: 'Urgence',
                      border: OutlineInputBorder(),
                    ),
                    items: TravailUrgence.values
                        .map(
                          (urgence) => DropdownMenuItem(
                        value: urgence,
                        child: Text(travailUrgenceLabels[urgence]!),
                      ),
                    )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setStateDialog(() => selectedUrgence = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Date souhaitée'),
                    subtitle: Text(_formatDate(selectedDateSouhaitee)),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDateSouhaitee ?? DateTime.now(),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setStateDialog(() => selectedDateSouhaitee = picked);
                      }
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final titre = titleController.text.trim();
                  final description = descriptionController.text.trim();
                  if (titre.isEmpty || description.isEmpty) return;

                  try {
                    Navigator.pop(context);
                    await _service.updateTravail(
                      travail.id,
                      {
                        'titre': titre,
                        'description': description,
                        'categorie': selectedCategorie.name.toUpperCase(),
                        'urgence': selectedUrgence.name.toUpperCase(),
                        'dateSouhaitee': selectedDateSouhaitee != null
                            ? Timestamp.fromDate(selectedDateSouhaitee!)
                            : null,
                        'updatedBy': widget.userId,
                      }..removeWhere((key, value) => value == null),
                    );
                    await _loadTravail();
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                          content: Text('Erreur lors de la mise à jour: $e')),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Enregistrer'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showApproveDialog() async {
    final travail = _travail;
    if (travail == null) return;

    final coutController = TextEditingController(
      text: travail.coutEstime?.toStringAsFixed(0) ?? '',
    );
    DateTime? datePrevue = travail.dateSouhaitee ?? DateTime.now();

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('Approuver le travail'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: coutController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Coût estimé (DT)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Date prévue'),
                  subtitle: Text(_formatDate(datePrevue)),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: datePrevue ?? DateTime.now(),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (date != null) {
                      setStateDialog(() => datePrevue = date);
                    }
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(context);
                  await _service.approuverTravail(
                    id: travail.id,
                    approbateurId: widget.userId ?? '',
                    approbateurNom: 'Administrateur',
                    coutEstime: double.tryParse(coutController.text),
                    datePrevue: datePrevue,
                  );
                  await _loadTravail();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Approuver'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showRejectDialog() async {
    final travail = _travail;
    if (travail == null) return;

    final motifController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Rejeter le travail'),
        content: TextField(
          controller: motifController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Motif du rejet',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (motifController.text.trim().isEmpty) return;
              Navigator.pop(context);
              await _service.rejeterTravail(
                id: travail.id,
                approbateurId: widget.userId ?? '',
                approbateurNom: 'Administrateur',
                motif: motifController.text.trim(),
              );
              await _loadTravail();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Rejeter'),
          ),
        ],
      ),
    );
  }

  Future<void> _showFinishDialog() async {
    final travail = _travail;
    if (travail == null) return;

    final coutController = TextEditingController(
      text: travail.coutEstime?.toStringAsFixed(0) ?? '',
    );
    final notesController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Terminer le travail'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: coutController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Coût réel (DT)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notes (optionnel)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              final cout = double.tryParse(coutController.text);
              if (cout == null || cout <= 0) return;
              Navigator.pop(context);
              await _service.terminerTravail(
                id: travail.id,
                coutReel: cout,
                notes: notesController.text.trim().isEmpty
                    ? null
                    : notesController.text.trim(),
              );
              await _loadTravail();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: const Text('Terminer'),
          ),
        ],
      ),
    );
  }

  Future<void> _showCancelDialog() async {
    final travail = _travail;
    if (travail == null) return;

    final motifController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Annuler le travail'),
        content: TextField(
          controller: motifController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Motif de l’annulation',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (motifController.text.trim().isEmpty) return;
              Navigator.pop(context);
              await _service.annulerTravail(
                travail.id,
                motifController.text.trim(),
              );
              await _loadTravail();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteTravail() async {
    final travail = _travail;
    if (travail == null) return;

    await _service.deleteTravail(travail.id);
    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  void _showPhoto(String url) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          children: [
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(url, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Widgets de construction
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildRejectionBanner(TravailModel travail) {
    if (travail.statut != TravailStatut.rejete || travail.motifRejet == null) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '❌ Demande rejetée',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  travail.motifRejet!,
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
                if (travail.dateApprobation != null ||
                    travail.approbateurNom != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Rejeté le ${_formatDate(travail.dateApprobation)}${travail.approbateurNom != null ? ' par ${travail.approbateurNom}' : ''}',
                      style: const TextStyle(color: Colors.red, fontSize: 11),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStats(TravailModel travail) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildStatChip(
            icon: Icons.info_outline,
            label: 'Statut',
            value: travail.statutLabel,
            color: travail.statutColor,
          ),
          _buildStatChip(
            icon: Icons.priority_high,
            label: 'Urgence',
            value: travail.urgenceLabel,
            color: travail.urgenceColor,
          ),
          _buildStatChip(
            icon: Icons.category,
            label: 'Catégorie',
            value: travail.categorieLabel,
            color: AppColors.primaryDark,
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Build principal
  // ──────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        appBar: CustomAppBar(title: 'Détail du travail'),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_travail == null) {
      return Scaffold(
        appBar: CustomAppBar(title: 'Détail du travail'),
        body: const Center(child: Text('Travail non trouvé')),
      );
    }

    final travail = _travail!;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        title: 'Détail du travail',
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _loadTravail,
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildHeader(travail),
                  const SizedBox(height: 12),
                  _buildQuickStats(travail),
                  const SizedBox(height: 12),
                  _buildInfoCard(travail),
                  const SizedBox(height: 12),
                  _buildDatesCard(travail),
                  const SizedBox(height: 12),
                  _buildFinancialCard(travail),
                  const SizedBox(height: 12),
                  if (travail.photos.isNotEmpty) _buildPhotosCard(travail),
                  const SizedBox(height: 12),
                  _buildActionsCard(travail),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(TravailModel travail) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryDark, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(travail.categorieIcon, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      travail.titre,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Ref: ${travail.id.substring(0, travail.id.length > 8 ? 8 : travail.id.length)}',
                      style: const TextStyle(color: Colors.white70, fontSize: 10),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  travail.statutLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          _buildRejectionBanner(travail),
        ],
      ),
    );
  }

  Widget _buildInfoCard(TravailModel travail) {
    return _buildCard(
      icon: Icons.info_outline,
      title: 'Informations',
      children: [
        _buildInfoRow('Demandeur', travail.demandeurNom ?? 'Inconnu'),
        if ((travail.demandeurEmail ?? '').isNotEmpty)
          _buildInfoRow('Email', travail.demandeurEmail!),
        if ((travail.demandeurTelephone ?? '').isNotEmpty)
          _buildInfoRow('Téléphone', travail.demandeurTelephone!),
        if ((travail.appartementNumero ?? '').isNotEmpty ||
            (travail.batimentNom ?? '').isNotEmpty)
          _buildInfoRow(
            'Adresse',
            '${travail.appartementNumero ?? ''} ${travail.batimentNom ?? ''}'.trim(),
          ),
        if ((travail.residenceNom ?? '').isNotEmpty)
          _buildInfoRow('Résidence', travail.residenceNom!),
        _buildDescriptionRow(travail.description),
      ],
    );
  }

  Widget _buildDatesCard(TravailModel travail) {
    return _buildCard(
      icon: Icons.calendar_today,
      title: 'Calendrier',
      children: [
        _buildInfoRow('Demande', travail.formattedDateDemande),
        _buildInfoRow('Souhaitée', travail.formattedDateSouhaitee),
        if (travail.dateApprobation != null)
          _buildInfoRow('Approbation', _formatDate(travail.dateApprobation)),
        if (travail.dateDebut != null)
          _buildInfoRow('Début', travail.formattedDateDebut),
        if (travail.dateFin != null)
          _buildInfoRow('Fin', travail.formattedDateFin, color: Colors.green),
      ],
    );
  }

  Widget _buildFinancialCard(TravailModel travail) {
    return _buildCard(
      icon: Icons.attach_money,
      title: 'Finances',
      children: [
        _buildInfoRow(
          'Coût estimé',
          travail.coutEstime != null ? travail.formattedCoutEstime : '—',
          color: Colors.blue,
        ),
        _buildInfoRow(
          'Coût réel',
          travail.coutReel != null ? travail.formattedCoutReel : '—',
          color: Colors.green,
        ),
        if (travail.motifRejet != null)
          _buildInfoRow('Motif rejet', travail.motifRejet!, color: Colors.red),
        if (travail.notesPublic != null && travail.notesPublic!.isNotEmpty)
          _buildInfoRow('Notes', travail.notesPublic!),
      ],
    );
  }

  Widget _buildPhotosCard(TravailModel travail) {
    return _buildCard(
      icon: Icons.photo_library,
      title: 'Photos (${travail.photos.length})',
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: travail.photos.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 1,
          ),
          itemBuilder: (context, index) {
            final photo = travail.photos[index];
            return GestureDetector(
              onTap: () => _showPhoto(photo.url),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(photo.url, fit: BoxFit.cover),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            Colors.black.withOpacity(0.3),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                    const Positioned(
                      right: 6,
                      bottom: 6,
                      child: Icon(Icons.zoom_in, color: Colors.white, size: 16),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildActionsCard(TravailModel travail) {
    final actions = <Widget>[];

    if (widget.isAdmin && travail.statut == TravailStatut.enAttente) {
      actions.addAll([
        _buildActionButton(
          label: 'Approuver',
          icon: Icons.check_circle,
          color: Colors.green,
          onPressed: _showApproveDialog,
        ),
        _buildActionButton(
          label: 'Rejeter',
          icon: Icons.cancel,
          color: Colors.red,
          onPressed: _showRejectDialog,
        ),
      ]);
    }

    if (_canEdit) {
      actions.add(
        _buildActionButton(
          label: 'Modifier',
          icon: Icons.edit,
          color: Colors.blue,
          onPressed: _showEditDialog,
        ),
      );
    }

    if (widget.isAdmin && travail.statut == TravailStatut.approuve) {
      actions.add(
        _buildActionButton(
          label: 'Démarrer',
          icon: Icons.play_arrow,
          color: Colors.blue,
          onPressed: () async {
            await _service.demarrerTravail(travail.id);
            await _loadTravail();
          },
        ),
      );
    }

    if (widget.isAdmin && travail.statut == TravailStatut.enCours) {
      actions.add(
        _buildActionButton(
          label: 'Terminer',
          icon: Icons.check_circle,
          color: Colors.green,
          onPressed: _showFinishDialog,
        ),
      );
    }

    if (widget.isAdmin &&
        (travail.statut == TravailStatut.enAttente ||
            travail.statut == TravailStatut.approuve)) {
      actions.add(
        _buildActionButton(
          label: 'Annuler',
          icon: Icons.cancel,
          color: Colors.orange,
          onPressed: _showCancelDialog,
        ),
      );
    }

    if (_canDelete) {
      actions.add(
        _buildActionButton(
          label: 'Supprimer',
          icon: Icons.delete,
          color: Colors.red,
          onPressed: _deleteTravail,
        ),
      );
    }

    if (actions.isEmpty) {
      return const SizedBox.shrink();
    }

    return _buildCard(
      icon: Icons.build,
      title: 'Actions',
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: actions,
        ),
      ],
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Widgets utilitaires
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildCard({
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primaryDark.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppColors.primaryDark, size: 18),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const Divider(height: 20, thickness: 0.5),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: (color ?? AppColors.primaryDark).withOpacity(0.06),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 12,
                  color: color ?? AppColors.textPrimary,
                  fontWeight: color != null ? FontWeight.w500 : FontWeight.normal,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDescriptionRow(String description) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(
            width: 90,
            child: Text(
              'Description',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primaryDark.withOpacity(0.04),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                description,
                style: const TextStyle(fontSize: 12, height: 1.4),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      height: 38,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 16),
        label: Text(label, style: const TextStyle(fontSize: 12)),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '—';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _formatDateValue(DateTime? date) => _formatDate(date);
}