import 'package:flutter/material.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/data/models/reunion_model.dart';
import 'package:copro_mobile_app/features/reunions/services/reunion_service.dart';
import 'package:copro_mobile_app/features/votes/services/vote_service.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:intl/intl.dart';

class ReunionDetailPage extends StatefulWidget {
  final String? reunionId;

  const ReunionDetailPage({super.key, this.reunionId});

  @override
  State<ReunionDetailPage> createState() => _ReunionDetailPageState();
}

class _ReunionDetailPageState extends State<ReunionDetailPage> {
  late final ReunionService _reunionService;
  late final AuthService _authService;
  late final VoteService _voteService;

  ReunionModel? _reunion;
  bool _isAdmin = false;
  bool _isLoading = true;
  bool _isSavingPv = false;
  String? _error;
  final TextEditingController _pvController = TextEditingController();

  // Variables pour les paramètres de route
  String? _reunionId;

  @override
  void initState() {
    super.initState();
    _reunionService = ReunionService();
    _authService = AuthService();
    _voteService = VoteService();
    // Ne pas appeler _bootstrap() ici - le faire dans didChangeDependencies
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Récupérer les paramètres de route ici au lieu de initState
    _extractRouteParams();
    _bootstrap();
  }

  void _extractRouteParams() {
    // Récupérer depuis le widget
    if (widget.reunionId != null) {
      _reunionId = widget.reunionId;
      return;
    }

    // Récupérer depuis les arguments de la route
    final routeArgs = ModalRoute.of(context)?.settings.arguments;
    if (routeArgs is Map) {
      _reunionId = routeArgs['reunionId']?.toString();
    }
  }

  @override
  void dispose() {
    _pvController.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    
    try {
      debugPrint('🔍 _bootstrap START: widget.reunionId=${widget.reunionId}, _reunionId=$_reunionId');
      
      final user = await _authService.getCurrentUserModel();
      _isAdmin = user?.selectedRole == 'ADMIN' ||
          user?.selectedRole == 'Administrateur';
      debugPrint('✅ Auth check: isAdmin=$_isAdmin');

      String? reunionId = _reunionId;
      if (reunionId == null || reunionId.isEmpty) {
        throw Exception('Identifiant de reunion manquant');
      }

      debugPrint('🔍 Fetching reunion: $reunionId');
      final reunion = await _reunionService.getReunionById(reunionId);
      debugPrint('🔍 Result: ${reunion != null ? reunion.titre : 'null'}');
      
      if (reunion == null) {
        throw Exception('Reunion introuvable (id: $reunionId)');
      }

      _reunion = reunion;
      debugPrint('✅ _reunion assigned: ${reunion.titre}');
      
      _pvController.text = reunion.pvTexte?.trim().isNotEmpty == true
          ? reunion.pvTexte!
          : _genererPvTemplate(reunion);
      debugPrint('✅ PV template done');
    } catch (e) {
      debugPrint('❌ _bootstrap ERROR: $e');
      _error = e.toString();
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _changerStatut(ReunionStatut statut) async {
    if (_reunion?.id == null) return;
    setState(() => _isLoading = true);
    try {
      await _reunionService.changerStatut(_reunion!.id!, statut);
      await _bootstrap();
      _showSnackBar('Statut mis a jour', Colors.green);
    } catch (_) {
      _showSnackBar('Erreur lors du changement de statut', Colors.red);
      setState(() => _isLoading = false);
    }
  }

  Future<void> _savePv() async {
    if (_reunion?.id == null) return;
    if (_pvController.text.trim().isEmpty) {
      _showSnackBar('Le contenu du PV est vide', Colors.orange);
      return;
    }

    setState(() => _isSavingPv = true);
    try {
      await _reunionService.ajouterPV(_reunion!.id!, _pvController.text.trim());
      await _bootstrap();
      _showSnackBar('PV enregistre avec succes', Colors.green);
    } catch (_) {
      _showSnackBar('Erreur lors de l enregistrement du PV', Colors.red);
    } finally {
      if (mounted) {
        setState(() => _isSavingPv = false);
      }
    }
  }

  Future<void> _showCreateVoteSessionModal(PointOdjModel point) async {
    if (_reunion?.id == null) return;

    final descriptionController = TextEditingController();
    final quorumController = TextEditingController(text: '50');
    bool isCreating = false;

    final createdSessionId = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Créer une session de vote',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    point.titre,
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: descriptionController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Description (optionnel)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: quorumController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Quorum requis (%)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isCreating ? null : () => Navigator.pop(context),
                          child: const Text('Annuler'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: isCreating
                              ? null
                              : () async {
                                  final quorum = int.tryParse(quorumController.text.trim()) ?? 50;
                                  if (quorum < 0 || quorum > 100) {
                                    _showSnackBar(
                                      'Le quorum doit etre compris entre 0 et 100',
                                      Colors.orange,
                                    );
                                    return;
                                  }

                                  final user = await _authService.getCurrentUserModel();
                                  if (user == null) {
                                    _showSnackBar('Utilisateur non connecte', Colors.red);
                                    return;
                                  }

                                  setModalState(() => isCreating = true);
                                  try {
                                    final created = await _voteService.createSession(
                                      reunionId: _reunion!.id!,
                                      reunionTitre: _reunion!.titre,
                                      pointOdjId: point.id,
                                      pointOdjTitre: point.titre,
                                      description: descriptionController.text,
                                      quorumRequis: quorum,
                                      createdBy: user.uid,
                                      createdByName: user.fullName ?? user.email.split('@').first,
                                    );
                                    if (context.mounted) {
                                      Navigator.pop(context, created.id);
                                    }
                                  } catch (_) {
                                    setModalState(() => isCreating = false);
                                    _showSnackBar(
                                      'Erreur lors de la creation de session',
                                      Colors.red,
                                    );
                                  }
                                },
                          icon: isCreating
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.how_to_vote),
                          label: const Text('Créer'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    descriptionController.dispose();
    quorumController.dispose();

    if (createdSessionId != null && mounted) {
      _showSnackBar('Session de vote créée avec succes', Colors.green);
      await Navigator.pushNamed(
        context,
        '/reunions/${_reunion!.id}/vote/$createdSessionId',
      );
      await _bootstrap();
    }
  }

  Future<void> _supprimerReunion() async {
    if (_reunion?.id == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la reunion'),
        content: Text('Confirmer la suppression de "${_reunion!.titre}" ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isLoading = true);
    try {
      await _reunionService.supprimerReunion(_reunion!.id!);
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (_) {
      _showSnackBar('Erreur lors de la suppression', Colors.red);
      setState(() => _isLoading = false);
    }
  }

  String _genererPvTemplate(ReunionModel r) {
    final odj = r.ordreDuJour
        .asMap()
        .entries
        .map((e) => '${e.key + 1}. ${e.value.titre}')
        .join('\n');

    final participants = r.participants
        .where((p) => p.present)
        .map((p) => '  - ${p.nom}${p.role != null ? ' (${p.role})' : ''}')
        .join('\n');

    return 'PROCES-VERBAL DE REUNION\n'
        '=================================\n\n'
        'Type         : ${r.typeLabel}\n'
        'Date         : ${DateFormat('dd/MM/yyyy').format(r.date)}\n'
        'Heure        : ${r.heureFormatted}\n'
        'Lieu         : ${r.lieu}\n\n'
        'PARTICIPANTS PRESENTS :\n'
        '${participants.isEmpty ? '  (a completer)' : participants}\n\n'
        'ORDRE DU JOUR :\n'
        '${odj.isEmpty ? '  (a completer)' : odj}\n\n'
        'DELIBERATIONS :\n'
        '=================================\n'
        '(Completer les deliberations ici)\n\n'
        'Fait le ${DateFormat('dd/MM/yyyy').format(DateTime.now())}';
  }

  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: LoadingScreen(message: 'Chargement de la reunion...'),
      );
    }

    if (_error != null || _reunion == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Detail reunion'),
          backgroundColor: AppColors.primaryDark,
        ),
        body: ErrorScreen(
          message: _error ?? 'Erreur de chargement',
          onRetry: _bootstrap,
        ),
      );
    }

    final reunion = _reunion!;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Detail reunion'),
        backgroundColor: AppColors.primaryDark,
        actions: [
          if (_isAdmin)
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: _supprimerReunion,
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          reunion.titre,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: reunion.statutColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          reunion.statutLabel,
                          style: TextStyle(
                            color: reunion.statutColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    reunion.typeLabel,
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _lineItem(Icons.calendar_today,
                      DateFormat('dd/MM/yyyy').format(reunion.date)),
                  _lineItem(Icons.access_time, reunion.heureFormatted),
                  _lineItem(Icons.location_on, reunion.lieu),
                  if ((reunion.description ?? '').isNotEmpty)
                    _lineItem(Icons.description, reunion.description!),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _sectionContainer(
              title: 'Ordre du jour',
              icon: Icons.list_alt,
              child: Column(
                children: reunion.ordreDuJour
                    .map(
                      (point) => Column(
                        children: [
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    point.titre,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${point.dureeMinutes ?? 0} min',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                                if (point.necessiteVote)
                                  Container(
                                    margin: const EdgeInsets.only(left: 8),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.orange.withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: const Text(
                                      'Vote',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.orange,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (_isAdmin && point.necessiteVote)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () =>
                                    _showCreateVoteSessionModal(point),
                                icon: const Icon(Icons.how_to_vote, size: 18),
                                label: const Text('Créer session de vote'),
                              ),
                            ),
                        ],
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 12),
            _sectionContainer(
              title: 'Participants',
              icon: Icons.people,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: reunion.participants
                    .map(
                      (p) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: p.present
                              ? Colors.green.withOpacity(0.12)
                              : Colors.grey.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (p.present)
                              const Icon(Icons.check_circle,
                                  size: 14, color: Colors.green),
                            if (p.present) const SizedBox(width: 4),
                            Text(
                              p.nom,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 12),
            _sectionContainer(
              title: 'Proces-verbal',
              icon: Icons.description,
              child: Column(
                children: [
                  TextField(
                    controller: _pvController,
                    minLines: 8,
                    maxLines: 16,
                    decoration: InputDecoration(
                      hintText: 'Saisir le PV de la reunion...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isSavingPv ? null : _savePv,
                      icon: _isSavingPv
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save),
                      label: const Text('Enregistrer le PV'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryDark,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_isAdmin && reunion.statut == ReunionStatut.planifiee)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _changerStatut(ReunionStatut.enCours),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Demarrer la reunion'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            if (_isAdmin && reunion.statut == ReunionStatut.planifiee)
              const SizedBox(height: 10),
            if (_isAdmin && reunion.statut == ReunionStatut.enCours)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _changerStatut(ReunionStatut.terminee),
                  icon: const Icon(Icons.check),
                  label: const Text('Cloturer la reunion'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: reunion.id == null
                    ? null
                    : () => Navigator.pushNamed(
                          context,
                          '/reunions/${reunion.id}/votes',
                        ),
                icon: const Icon(Icons.how_to_vote),
                label: const Text('Voir les votes'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  side: BorderSide(color: AppColors.primaryDark.withOpacity(0.4)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionContainer({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppColors.primaryDark),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _lineItem(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey.shade600),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}