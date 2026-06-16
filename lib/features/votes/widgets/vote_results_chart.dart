import 'package:flutter/material.dart';
import 'package:copro_mobile_app/data/models/vote_model.dart';

class VoteResultsChart extends StatelessWidget {
  final VoteStatsModel? stats;
  final int quorumRequis;
  final bool isLoading;

  const VoteResultsChart({
    super.key,
    required this.stats,
    required this.quorumRequis,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.grey.shade100)),
            ),
            child: const Text(
              'Resultats du vote',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: isLoading
                ? const Center(
                    child: SizedBox(
                      height: 100,
                      child: Center(
                        child: CircularProgressIndicator(),
                      ),
                    ),
                  )
                : stats == null
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: Text('Aucun resultat disponible'),
                        ),
                      )
                    : _buildResults(),
          ),
        ],
      ),
    );
  }

  Widget _buildResults() {
    return Column(
      children: [
        _buildParticipationBar(),
        const SizedBox(height: 20),
        _buildResultRow(
          label: 'Pour',
          count: stats!.resultats[VoteType.pour]?.count ?? 0,
          pourcentage: stats!.resultats[VoteType.pour]?.pourcentage ?? 0,
          color: voteTypeColors[VoteType.pour]!,
        ),
        const SizedBox(height: 12),
        _buildResultRow(
          label: 'Contre',
          count: stats!.resultats[VoteType.contre]?.count ?? 0,
          pourcentage: stats!.resultats[VoteType.contre]?.pourcentage ?? 0,
          color: voteTypeColors[VoteType.contre]!,
        ),
        const SizedBox(height: 12),
        _buildResultRow(
          label: 'Abstention',
          count: stats!.resultats[VoteType.abstention]?.count ?? 0,
          pourcentage: stats!.resultats[VoteType.abstention]?.pourcentage ?? 0,
          color: voteTypeColors[VoteType.abstention]!,
        ),
        const SizedBox(height: 12),
        _buildResultRow(
          label: 'Blanc',
          count: stats!.resultats[VoteType.blanc]?.count ?? 0,
          pourcentage: stats!.resultats[VoteType.blanc]?.pourcentage ?? 0,
          color: voteTypeColors[VoteType.blanc]!,
        ),
        if (!stats!.quorumAtteint && stats!.totalVotants > 0)
          Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                const Text('⚠️', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Quorum non atteint',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.amber),
                      ),
                      Text(
                        'Le quorum de $quorumRequis% n\'a pas ete atteint. ${(quorumRequis - stats!.tauxParticipation).toInt()}% supplementaires necessaires.',
                        style:
                            const TextStyle(fontSize: 11, color: Colors.amber),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        Container(
          margin: const EdgeInsets.only(top: 16),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: Colors.grey.shade200)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Resultat',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _getResultatColor().withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _getResultatLabel(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: _getResultatColor(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildParticipationBar() {
    final tauxParticipation = stats!.tauxParticipation;
    final participationColor = tauxParticipation >= 50
        ? Colors.green
        : tauxParticipation >= 30
            ? Colors.amber
            : Colors.red;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Participation', style: TextStyle(fontSize: 12)),
            Text(
              '${tauxParticipation.toStringAsFixed(0)}%',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: tauxParticipation / 100,
          color: participationColor,
          backgroundColor: Colors.grey.shade200,
          minHeight: 6,
          borderRadius: BorderRadius.circular(4),
        ),
        const SizedBox(height: 4),
        Text(
          '${stats!.totalVotants} votant(s) · Quorum $quorumRequis%',
          style: const TextStyle(fontSize: 10, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildResultRow({
    required String label,
    required int count,
    required double pourcentage,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 12)),
            Row(
              children: [
                Text(
                  '$count voix',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                Text(
                  '${pourcentage.toStringAsFixed(0)}%',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: pourcentage / 100,
          color: color,
          backgroundColor: Colors.grey.shade200,
          minHeight: 6,
          borderRadius: BorderRadius.circular(4),
        ),
      ],
    );
  }

  String _getResultatLabel() {
    if (!stats!.quorumAtteint) return 'Quorum non atteint';

    final pour = stats!.resultats[VoteType.pour]?.count ?? 0;
    final contre = stats!.resultats[VoteType.contre]?.count ?? 0;

    if (pour > contre) return 'Approuve ✓';
    if (contre > pour) return 'Rejete ✗';
    return 'Egalite';
  }

  Color _getResultatColor() {
    if (!stats!.quorumAtteint) return Colors.amber;

    final pour = stats!.resultats[VoteType.pour]?.count ?? 0;
    final contre = stats!.resultats[VoteType.contre]?.count ?? 0;

    if (pour > contre) return Colors.green;
    if (contre > pour) return Colors.red;
    return Colors.grey;
  }
}
