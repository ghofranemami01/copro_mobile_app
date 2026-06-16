import 'package:flutter/material.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/data/models/vote_model.dart';
import 'package:copro_mobile_app/features/votes/services/vote_service.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/app_drawer.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';

class VoteHistoryPage extends StatefulWidget {
  const VoteHistoryPage({super.key});

  @override
  State<VoteHistoryPage> createState() => _VoteHistoryPageState();
}

class _VoteHistoryPageState extends State<VoteHistoryPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final VoteService _voteService = VoteService();
  final AuthService _authService = AuthService();

  List<VoteModel> _votes = [];
  bool _isLoading = true;
  // ignore: unused_field
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final user = _authService.currentUser;
    if (user != null) {
      _votes = await _voteService.getHistoriqueVotesByUser(user.uid);
    }

    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: AppDrawer(
        userName: '',
        userEmail: '',
        userRole: '',
        onLogout: () {
          Navigator.pushReplacementNamed(context, '/login');
        },
        adminMode: true,
      ),
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        title: 'Historique des votes',
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _loadHistory,
          ),
        ],
      ),
      body: _isLoading
          ? const LoadingScreen(message: 'Chargement de l\'historique...')
          : _votes.isEmpty
              ? _buildEmptyState()
              : _buildHistoryList(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.how_to_vote_outlined, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          const Text(
            'Aucun vote enregistre',
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Retour aux reunions'),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryList() {
    // Grouper les votes par session (un vote par session)
    final Map<String, VoteModel> votesBySession = {};
    for (var vote in _votes) {
      if (!votesBySession.containsKey(vote.sessionId)) {
        votesBySession[vote.sessionId] = vote;
      }
    }

    final uniqueVotes = votesBySession.values.toList();

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: uniqueVotes.length,
      itemBuilder: (context, index) {
        final vote = uniqueVotes[index];
        return _buildVoteCard(vote);
      },
    );
  }

  Widget _buildVoteCard(VoteModel vote) {
    // Couleur selon le type de vote
    Color getVoteColor() {
      switch (vote.type) {
        case VoteType.pour:
          return Colors.green;
        case VoteType.contre:
          return Colors.red;
        case VoteType.abstention:
          return Colors.orange;
        case VoteType.blanc:
          return Colors.grey;
      }
    }

    String getVoteLabel() {
      switch (vote.type) {
        case VoteType.pour:
          return 'Pour';
        case VoteType.contre:
          return 'Contre';
        case VoteType.abstention:
          return 'Abstention';
        case VoteType.blanc:
          return 'Blanc';
      }
    }

    String getVoteIcon() {
      switch (vote.type) {
        case VoteType.pour:
          return '✅';
        case VoteType.contre:
          return '❌';
        case VoteType.abstention:
          return '⏸️';
        case VoteType.blanc:
          return '⚪';
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.pushNamed(
              context,
              '/votes/session/${vote.sessionId}',
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Indicateur de vote (cercle coloré avec icône)
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: getVoteColor().withOpacity(0.1),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Center(
                    child: Text(
                      getVoteIcon(),
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                // Informations du vote
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Point de l'ordre du jour
                      Text(
                        vote.pointOdjTitre,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      // Date du vote
                      Row(
                        children: [
                          const Icon(Icons.calendar_today,
                              size: 12, color: Colors.grey),
                          const SizedBox(width: 4),
                          Text(
                            _formatDate(vote.dateVote),
                            style: const TextStyle(
                                fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      // Type de vote (résultat)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: getVoteColor().withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              getVoteIcon(),
                              style: const TextStyle(fontSize: 10),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              getVoteLabel(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: getVoteColor(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                // Flèche de navigation
                Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.grey.shade400,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')} ${_getMonthName(date.month)} ${date.year}';
  }

  String _getMonthName(int month) {
    const months = [
      'janvier',
      'février',
      'mars',
      'avril',
      'mai',
      'juin',
      'juillet',
      'août',
      'septembre',
      'octobre',
      'novembre',
      'décembre'
    ];
    return months[month - 1];
  }
}
