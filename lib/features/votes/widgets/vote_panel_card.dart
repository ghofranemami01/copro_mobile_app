import 'package:flutter/material.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/data/models/vote_model.dart';

class VotePanelCard extends StatefulWidget {
  final VoteSessionModel session;
  final VoteModel? userVote;
  final bool isVoting;
  final Function(VoteType) onVote;
  final Function(VoteType) onModifyVote;
  final VoidCallback onViewResults;
  final bool isAdmin;
  final Function(String)? onModifierDescription;
  final Function(int)? onModifierQuorum;
  final VoidCallback? onCloturer;

  const VotePanelCard({
    super.key,
    required this.session,
    this.userVote,
    required this.isVoting,
    required this.onVote,
    required this.onModifyVote,
    required this.onViewResults,
    this.isAdmin = false,
    this.onModifierDescription,
    this.onModifierQuorum,
    this.onCloturer,
  });

  @override
  State<VotePanelCard> createState() => _VotePanelCardState();
}

class _VotePanelCardState extends State<VotePanelCard> {
  VoteType? _selectedVote;
  bool _isEditing = false;
  String? _error;

  bool _isEditingDescription = false;
  bool _isEditingQuorum = false;
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _quorumController = TextEditingController();
  String? _adminMessage;
  bool _isAdminUpdating = false;

  @override
  void initState() {
    super.initState();
    _selectedVote = widget.userVote?.type;
    _descriptionController.text = widget.session.description ?? '';
    _quorumController.text = widget.session.quorumRequis.toString();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _quorumController.dispose();
    super.dispose();
  }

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
          _buildHeader(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: _buildContent(),
          ),
          if (widget.isAdmin && widget.session.estOuvert) _buildAdminSection(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey.shade100)),
        gradient: LinearGradient(
          colors: [
            AppColors.primaryDark.withOpacity(0.05),
            Colors.transparent,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.session.pointOdjTitre,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                if (widget.session.description != null &&
                    widget.session.description!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      widget.session.description!,
                      style:
                          TextStyle(fontSize: 13, color: Colors.grey.shade600),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: widget.session.statutColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              widget.session.statutLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: widget.session.statutColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminSection() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primaryDark.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primaryDark.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Administration du vote',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryDark),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Description',
                        style: TextStyle(fontSize: 11, color: Colors.grey)),
                    const SizedBox(height: 4),
                    if (_isEditingDescription)
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _descriptionController,
                              style: const TextStyle(fontSize: 13),
                              decoration: InputDecoration(
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 8),
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _isAdminUpdating
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : IconButton(
                                  icon: const Icon(Icons.check, size: 20),
                                  onPressed: _modifierDescription,
                                  color: Colors.green,
                                ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            onPressed: () {
                              setState(() {
                                _isEditingDescription = false;
                                _descriptionController.text =
                                    widget.session.description ?? '';
                              });
                            },
                            color: Colors.red,
                          ),
                        ],
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              widget.session.description ?? '—',
                              style: const TextStyle(fontSize: 13),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit, size: 18),
                            onPressed: () =>
                                setState(() => _isEditingDescription = true),
                            color: AppColors.primaryDark,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Quorum (%)',
                        style: TextStyle(fontSize: 11, color: Colors.grey)),
                    const SizedBox(height: 4),
                    if (_isEditingQuorum)
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _quorumController,
                              style: const TextStyle(fontSize: 13),
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 8),
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _isAdminUpdating
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : IconButton(
                                  icon: const Icon(Icons.check, size: 20),
                                  onPressed: _modifierQuorum,
                                  color: Colors.green,
                                ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            onPressed: () {
                              setState(() {
                                _isEditingQuorum = false;
                                _quorumController.text =
                                    widget.session.quorumRequis.toString();
                              });
                            },
                            color: Colors.red,
                          ),
                        ],
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${widget.session.quorumRequis}%',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit, size: 18),
                            onPressed: () =>
                                setState(() => _isEditingQuorum = true),
                            color: AppColors.primaryDark,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (_adminMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _adminMessage!,
                style: TextStyle(
                  fontSize: 11,
                  color: _adminMessage!.contains('succes')
                      ? Colors.green
                      : Colors.red,
                ),
              ),
            ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: widget.onCloturer,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                textStyle:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Cloturer le vote'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _modifierDescription() async {
    setState(() {
      _isAdminUpdating = true;
      _adminMessage = null;
    });

    try {
      await widget.onModifierDescription?.call(_descriptionController.text);
      setState(() {
        _isEditingDescription = false;
        _adminMessage = 'Description modifiee avec succes';
      });
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) setState(() => _adminMessage = null);
      });
    } catch (e) {
      setState(() => _adminMessage = 'Erreur: $e');
    } finally {
      setState(() => _isAdminUpdating = false);
    }
  }

  Future<void> _modifierQuorum() async {
    final quorum = int.tryParse(_quorumController.text);
    if (quorum == null || quorum < 0 || quorum > 100) {
      setState(() => _adminMessage = 'Le quorum doit etre entre 0 et 100');
      return;
    }

    setState(() {
      _isAdminUpdating = true;
      _adminMessage = null;
    });

    try {
      await widget.onModifierQuorum?.call(quorum);
      setState(() {
        _isEditingQuorum = false;
        _adminMessage = 'Quorum modifie avec succes';
      });
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) setState(() => _adminMessage = null);
      });
    } catch (e) {
      setState(() => _adminMessage = 'Erreur: $e');
    } finally {
      setState(() => _isAdminUpdating = false);
    }
  }

  Widget _buildContent() {
    if (widget.userVote != null) {
      return _buildAlreadyVoted();
    }
    if (widget.session.estOuvert) {
      return _buildOpenVoting();
    }
    if (widget.session.estFerme) {
      return _buildClosedVoting();
    }
    if (widget.session.estAnnule) {
      return _buildCancelledVoting();
    }
    return _buildPendingVoting();
  }

  Widget _buildAlreadyVoted() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.green.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              const Text('✅', style: TextStyle(fontSize: 32)),
              const SizedBox(height: 8),
              const Text(
                'Votre vote a ete enregistre',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87),
              ),
              const SizedBox(height: 4),
              Text(
                'Vous avez vote ${widget.userVote!.typeLabel}',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_isEditing)
          _buildEditingForm()
        else
          Row(
            children: [
              if (widget.session.estOuvert)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => setState(() => _isEditing = true),
                    icon: const Icon(Icons.edit, size: 18),
                    label: const Text('Modifier'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryDark,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              if (widget.session.estOuvert) const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: widget.onViewResults,
                  child: const Text('Voir les resultats →'),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildEditingForm() {
    final voteOptions = VoteOptionUi.options;

    return Column(
      children: [
        const Text(
          'Choisissez votre nouveau vote :',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: voteOptions.map((option) {
            final isSelected = _selectedVote == option.type;
            return GestureDetector(
              onTap: () {
                setState(() {
                  _selectedVote = option.type;
                  _error = null;
                });
              },
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: isSelected ? option.color : Colors.grey.shade300,
                    width: isSelected ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  color: isSelected ? option.color.withOpacity(0.1) : null,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(option.icon, style: const TextStyle(fontSize: 24)),
                    const SizedBox(height: 4),
                    Text(
                      option.label,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: isSelected ? option.color : Colors.grey,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.withOpacity(0.3)),
              ),
              child: Text('⚠️ $_error',
                  style: const TextStyle(fontSize: 12, color: Colors.red)),
            ),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  setState(() {
                    _isEditing = false;
                    _selectedVote = widget.userVote?.type;
                    _error = null;
                  });
                },
                child: const Text('Annuler'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton(
                onPressed: widget.isVoting
                    ? null
                    : () {
                        if (_selectedVote == null) {
                          setState(() => _error = 'Selectionnez une option');
                          return;
                        }
                        widget.onModifyVote(_selectedVote!);
                        setState(() => _isEditing = false);
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  foregroundColor: Colors.white,
                ),
                child: widget.isVoting
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Enregistrer'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOpenVoting() {
    final voteOptions = VoteOptionUi.options;

    return Column(
      children: [
        const Text(
          'Choisissez votre vote :',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: voteOptions.map((option) {
            final isSelected = _selectedVote == option.type;
            return GestureDetector(
              onTap: () {
                setState(() {
                  _selectedVote = option.type;
                  _error = null;
                });
              },
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: isSelected ? option.color : Colors.grey.shade300,
                    width: isSelected ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  color: isSelected ? option.color.withOpacity(0.1) : null,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(option.icon, style: const TextStyle(fontSize: 24)),
                    const SizedBox(height: 4),
                    Text(
                      option.label,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: isSelected ? option.color : Colors.grey,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.withOpacity(0.3)),
              ),
              child: Text('⚠️ $_error',
                  style: const TextStyle(fontSize: 12, color: Colors.red)),
            ),
          ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: widget.isVoting
                ? null
                : () {
                    if (_selectedVote == null) {
                      setState(
                          () => _error = 'Veuillez selectionner une option');
                      return;
                    }
                    widget.onVote(_selectedVote!);
                  },
            icon: widget.isVoting
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.check_circle, size: 18),
            label: Text(
                widget.isVoting ? 'Envoi en cours...' : 'Envoyer mon vote'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryDark,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildClosedVoting() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.grey.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              const Text('🔒', style: TextStyle(fontSize: 32)),
              const SizedBox(height: 8),
              const Text(
                'Ce vote est termine',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Les resultats sont disponibles',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: widget.onViewResults,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryDark,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            child: const Text('Voir les resultats →'),
          ),
        ),
      ],
    );
  }

  Widget _buildCancelledVoting() {
    return Container(
      padding: const EdgeInsets.all(16),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          const Text('❌', style: TextStyle(fontSize: 32)),
          const SizedBox(height: 8),
          const Text(
            'Ce vote a ete annule',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingVoting() {
    return Container(
      padding: const EdgeInsets.all(16),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.orange.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          const Text('⏳', style: TextStyle(fontSize: 32)),
          const SizedBox(height: 8),
          const Text(
            'Ce vote est en attente',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
