import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/data/models/vote_model.dart';
import 'package:copro_mobile_app/features/votes/providers/votes_provider.dart';
import 'package:copro_mobile_app/features/votes/widgets/vote_panel_card.dart';
import 'package:copro_mobile_app/features/votes/widgets/vote_results_chart.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';

class VoteSessionPage extends StatefulWidget {
  final String sessionId;

  const VoteSessionPage({
    super.key,
    required this.sessionId,
  });

  @override
  State<VoteSessionPage> createState() => _VoteSessionPageState();
}

class _VoteSessionPageState extends State<VoteSessionPage> {
  late final VoteProvider _provider;
  late final AuthService _authService;

  String? _userId;
  String? _userName;
  String? _userEmail;
  String? _appartementId;
  bool _isAdmin = false;
  bool _showResults = false;
  VoteStatsModel? _stats;

  @override
  void initState() {
    super.initState();
    _provider = VoteProvider();
    _authService = AuthService();
    _loadContextAndData();
  }

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  Future<void> _loadContextAndData() async {
    final user = _authService.currentUser;
    if (user != null) {
      final userModel = await _authService.getCurrentUserModel();
      setState(() {
        _userId = user.uid;
        _userName = userModel?.fullName ??
            user.email?.split('@').first ??
            'Utilisateur';
        _userEmail = user.email;
        _appartementId = userModel?.apartmentNumber;
        _isAdmin = userModel?.roles.contains('ADMIN') ?? false;
      });
    }

    await _provider.loadSessionDetails(widget.sessionId, userId: _userId);
    _stats = await _provider.getStats(widget.sessionId);
    setState(() {});
  }

  Future<void> _voter(VoteType type) async {
    final session = _provider.selectedSession;
    if (session == null || _userId == null) return;

    await _provider.voter(
      sessionId: session.id,
      reunionId: session.reunionId,
      pointOdjId: session.pointOdjId,
      pointOdjTitre: session.pointOdjTitre,
      type: type,
      userId: _userId!,
      userName: _userName!,
      userEmail: _userEmail,
      appartementId: _appartementId,
    );

    _stats = await _provider.getStats(widget.sessionId);
    setState(() {});
  }

  Future<void> _modifierVote(VoteType type) async {
    final session = _provider.selectedSession;
    final userVote = session?.userVote;
    if (session == null || userVote == null || _userId == null) return;

    await _provider.modifierVote(
      voteId: userVote.id,
      sessionId: session.id,
      nouveauType: type,
      userId: _userId!,
    );

    _stats = await _provider.getStats(widget.sessionId);
    setState(() {});
  }

  Future<void> _cloturerVote() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cloturer le vote'),
        content:
            const Text('Cloturer ce vote ? Les resultats seront definitifs.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Cloturer'),
          ),
        ],
      ),
    );

    if (confirm == true && _userId != null) {
      await _provider.cloturerSession(widget.sessionId, _userId!);
      _stats = await _provider.getStats(widget.sessionId);
      setState(() {});
    }
  }

  Future<void> _modifierDescription(String description) async {
    await _provider.modifierSession(
      sessionId: widget.sessionId,
      description: description,
    );
    _stats = await _provider.getStats(widget.sessionId);
    setState(() {});
  }

  Future<void> _modifierQuorum(int quorum) async {
    await _provider.modifierSession(
      sessionId: widget.sessionId,
      quorumRequis: quorum,
    );
    _stats = await _provider.getStats(widget.sessionId);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: CustomAppBar(
          title: 'Session de vote',
          centerTitle: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh, color: Colors.white),
              onPressed: _loadContextAndData,
            ),
          ],
        ),
        body: Consumer<VoteProvider>(
          builder: (context, provider, child) {
            if (provider.isLoading) {
              return const LoadingScreen(
                  message: 'Chargement de la session de vote...');
            }

            if (provider.errorMessage != null &&
                provider.selectedSession == null) {
              return ErrorScreen(
                message: provider.errorMessage!,
                onRetry: _loadContextAndData,
              );
            }

            final session = provider.selectedSession;
            if (session == null) {
              return const Center(child: Text('Session de vote introuvable'));
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  VotePanelCard(
                    session: session,
                    userVote: session.userVote,
                    isVoting: provider.isVoting,
                    onVote: _voter,
                    onModifyVote: _modifierVote,
                    onViewResults: () {
                      setState(() => _showResults = true);
                    },
                    isAdmin: _isAdmin,
                    onModifierDescription: _modifierDescription,
                    onModifierQuorum: _modifierQuorum,
                    onCloturer: _cloturerVote,
                  ),
                  const SizedBox(height: 16),
                  if (_showResults || !session.estOuvert)
                    VoteResultsChart(
                      stats: _stats,
                      quorumRequis: session.quorumRequis,
                      isLoading: provider.isLoading,
                    ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        _buildInfoRow('Reunion', session.reunionTitre),
                        _buildInfoRow(
                            'Ouvert le', session.formattedDateOuverture),
                        if (session.dateFermeture != null)
                          _buildInfoRow(
                              'Ferme le', session.formattedDateFermeture),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label :',
          style: const TextStyle(
              fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey),
        ),
        const SizedBox(width: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 11, color: Colors.black87),
        ),
      ],
    );
  }
}
