import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import 'package:copro_mobile_app/data/models/vote_model.dart';
import 'package:copro_mobile_app/features/votes/providers/votes_provider.dart';
import 'package:copro_mobile_app/features/votes/widgets/vote_panel_card.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';

class VotesPage extends StatefulWidget {
  const VotesPage({super.key});

  @override
  State<VotesPage> createState() => _VotesPageState();
}

class _VotesPageState extends State<VotesPage> {
  late final VoteProvider _provider;
  final AuthService _authService = AuthService();
  String? _userId;
  String? _userName;
  String? _userEmail;
  String? _appartementId;
  bool _isAdmin = false;
  String _searchQuery = '';
  VoteStatut? _selectedStatut;

  @override
  void initState() {
    super.initState();
    _provider = VoteProvider();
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
    await _provider.loadVoteSessions(userId: _userId);
  }

  Future<void> _refresh() async {
    await _provider.loadVoteSessions(userId: _userId);
  }

  Future<void> _voter(VoteSessionModel session, VoteType type) async {
    if (_userId == null) return;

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

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vote enregistre avec succes')),
      );
      await _refresh();
    }
  }

  Future<void> _modifierVote(VoteSessionModel session, VoteType type) async {
    final userVote = session.userVote;
    if (userVote == null || _userId == null) return;

    await _provider.modifierVote(
      voteId: userVote.id,
      sessionId: session.id,
      nouveauType: type,
      userId: _userId!,
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vote modifie avec succes')),
      );
      await _refresh();
    }
  }

  List<VoteSessionModel> get _filteredSessions {
    return _provider.sessions.where((session) {
      final matchesSearch = _searchQuery.isEmpty ||
          session.pointOdjTitre
              .toLowerCase()
              .contains(_searchQuery.toLowerCase()) ||
          session.reunionTitre
              .toLowerCase()
              .contains(_searchQuery.toLowerCase());

      final matchesStatut =
          _selectedStatut == null || session.statut == _selectedStatut;

      return matchesSearch && matchesStatut;
    }).toList();
  }

  void _clearFilters() {
    setState(() {
      _searchQuery = '';
      _selectedStatut = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: CustomAppBar(
          title: 'Gestion des votes',
          centerTitle: true,
        ),
        body: Consumer<VoteProvider>(
          builder: (context, provider, child) {
            if (provider.isLoading && provider.sessions.isEmpty) {
              return const LoadingScreen(message: 'Chargement des votes...');
            }

            if (provider.errorMessage != null && provider.sessions.isEmpty) {
              return ErrorScreen(
                message: provider.errorMessage!,
                onRetry: _refresh,
              );
            }

            final sessions = _filteredSessions;

            return RefreshIndicator(
              onRefresh: _refresh,
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.primaryDark,
                            AppColors.primaryLight
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Participez aux votes',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Vous avez ${provider.sessions.length} vote(s) disponible(s)',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.white.withOpacity(0.9),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Barre de recherche
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          TextField(
                            onChanged: (value) {
                              setState(() => _searchQuery = value);
                            },
                            decoration: InputDecoration(
                              hintText: 'Rechercher un vote...',
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close),
                                      onPressed: () {
                                        setState(() => _searchQuery = '');
                                      },
                                    )
                                  : null,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Filtres
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                FilterChip(
                                  selected: _selectedStatut == null,
                                  label: const Text('Tous'),
                                  onSelected: (_) {
                                    setState(() => _selectedStatut = null);
                                  },
                                ),
                                const SizedBox(width: 8),
                                FilterChip(
                                  selected:
                                      _selectedStatut == VoteStatut.ouvert,
                                  label: const Text('Ouvert'),
                                  onSelected: (_) {
                                    setState(() =>
                                        _selectedStatut = VoteStatut.ouvert);
                                  },
                                ),
                                const SizedBox(width: 8),
                                FilterChip(
                                  selected: _selectedStatut == VoteStatut.ferme,
                                  label: const Text('Fermé'),
                                  onSelected: (_) {
                                    setState(() =>
                                        _selectedStatut = VoteStatut.ferme);
                                  },
                                ),
                              ],
                            ),
                          ),
                          if (_searchQuery.isNotEmpty ||
                              _selectedStatut != null)
                            const SizedBox(height: 8),
                          if (_searchQuery.isNotEmpty ||
                              _selectedStatut != null)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _clearFilters,
                                child: const Text('Reinitialiser'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  // Liste des sessions
                  if (sessions.isEmpty)
                    SliverToBoxAdapter(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            children: [
                              Icon(
                                Icons.how_to_vote_outlined,
                                size: 48,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Aucun vote trouve',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _searchQuery.isNotEmpty ||
                                        _selectedStatut != null
                                    ? 'Essayez de modifier vos filtres'
                                    : 'Aucun vote disponible pour le moment',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final session = sessions[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: VotePanelCard(
                                session: session,
                                userVote: session.userVote,
                                isVoting: provider.isVoting,
                                onVote: (type) => _voter(session, type),
                                onModifyVote: (type) =>
                                    _modifierVote(session, type),
                                onViewResults: () {
                                  Navigator.pushNamed(
                                    context,
                                    '/votes/session/${session.id}',
                                  );
                                },
                                isAdmin: _isAdmin,
                              ),
                            );
                          },
                          childCount: sessions.length,
                        ),
                      ),
                    ),

                  const SliverToBoxAdapter(
                    child: SizedBox(height: 20),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
