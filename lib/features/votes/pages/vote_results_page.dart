import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/data/models/vote_model.dart';
import 'package:copro_mobile_app/features/votes/providers/votes_provider.dart';
import 'package:copro_mobile_app/features/votes/widgets/vote_results_chart.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';
import 'package:copro_mobile_app/shared/widgets/loading_screen.dart';
import 'package:copro_mobile_app/shared/widgets/error_screen.dart';

class VoteResultsPage extends StatefulWidget {
  final String sessionId;

  const VoteResultsPage({super.key, required this.sessionId});

  @override
  State<VoteResultsPage> createState() => _VoteResultsPageState();
}

class _VoteResultsPageState extends State<VoteResultsPage> {
  late final VoteProvider _provider;
  bool _isLoading = true;
  VoteStatsModel? _stats;

  @override
  void initState() {
    super.initState();
    _provider = VoteProvider();
    _loadData();
  }

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    await _provider.loadSessionDetails(widget.sessionId);
    _stats = await _provider.getStats(widget.sessionId);
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: CustomAppBar(
          title: 'Resultats du vote',
          centerTitle: true,
        ),
        body: Consumer<VoteProvider>(
          builder: (context, provider, child) {
            if (_isLoading || provider.isLoading) {
              return const LoadingScreen(
                  message: 'Chargement des resultats...');
            }

            if (provider.errorMessage != null) {
              return ErrorScreen(
                message: provider.errorMessage!,
                onRetry: _loadData,
              );
            }

            final session = provider.selectedSession;
            if (session == null) {
              return const Center(child: Text('Session introuvable'));
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Text(
                          session.pointOdjTitre,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          session.reunionTitre,
                          style:
                              const TextStyle(fontSize: 14, color: Colors.grey),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  VoteResultsChart(
                    stats: _stats,
                    quorumRequis: session.quorumRequis,
                    isLoading: provider.isLoading,
                  ),
                  const SizedBox(height: 16),
                  if (session.participantsVotes != null &&
                      session.participantsVotes!.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Détail des participants',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          ...session.participantsVotes!.map((p) {
                            final vote = p['vote'] ?? 'ABSENT';
                            final label = vote == 'ABSENT'
                                ? 'Non-participant'
                                : vote.toString();
                            return Padding(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 6.0),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(child: Text(p['nom'] ?? '—')),
                                  const SizedBox(width: 8),
                                  Text(p['role'] ?? '-',
                                      style:
                                          const TextStyle(color: Colors.grey)),
                                  const SizedBox(width: 12),
                                  Text(label,
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: vote == 'ABSENT'
                                              ? Colors.red
                                              : Colors.black)),
                                ],
                              ),
                            );
                          }),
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
}
