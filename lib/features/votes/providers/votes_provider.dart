import 'package:flutter/foundation.dart';
import 'package:copro_mobile_app/data/models/vote_model.dart';
import 'package:copro_mobile_app/features/votes/services/vote_service.dart';

class VoteProvider extends ChangeNotifier {
  final VoteService _voteService = VoteService();
  bool _disposed = false;

  List<VoteSessionModel> _sessions = [];
  VoteSessionModel? _selectedSession;
  final Map<String, VoteModel> _userVotes = {};

  bool _isLoading = false;
  bool _isVoting = false;
  String? _errorMessage;
  String? _successMessage;

  // Getters
  List<VoteSessionModel> get sessions => _sessions;
  VoteSessionModel? get selectedSession => _selectedSession;
  bool get isLoading => _isLoading;
  bool get isVoting => _isVoting;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;

  List<VoteSessionModel> get sessionsOuvertes {
    return _sessions.where((s) => s.estOuvert).toList();
  }

  List<VoteSessionModel> get sessionsFermees {
    return _sessions.where((s) => s.estFerme).toList();
  }

  // ==========================================================================
  // CHARGEMENT
  // ==========================================================================

  Future<void> loadVoteSessions({String? userId}) async {
    _setLoading(true);
    _clearError();

    try {
      _sessions = await _voteService.getAllSessions();

      // Charger les votes de l'utilisateur pour chaque session
      if (userId != null) {
        for (int i = 0; i < _sessions.length; i++) {
          final vote = await _voteService.getVoteByUserAndSession(
              userId, _sessions[i].id);
          if (vote != null) {
            _userVotes[_sessions[i].id] = vote;
          }
        }
      }

      _safeNotify();
    } catch (e) {
      _setError('Erreur lors du chargement des votes: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<void> loadSessionDetails(String sessionId, {String? userId}) async {
    _setLoading(true);
    _clearError();

    try {
      final session = await _voteService.getSessionById(sessionId);
      if (session != null) {
        VoteModel? userVote;
        if (userId != null) {
          userVote =
              await _voteService.getVoteByUserAndSession(userId, sessionId);
        }
        _selectedSession = session.copyWith(userVote: userVote);
        _safeNotify();
      }
    } catch (e) {
      _setError('Erreur lors du chargement des details: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<VoteStatsModel?> getStats(String sessionId) async {
    try {
      return await _voteService.calculerStatsSession(sessionId);
    } catch (e) {
      _setError(e.toString());
      return null;
    }
  }

  // ==========================================================================
  // ACTIONS
  // ==========================================================================

  Future<VoteModel?> voter({
    required String sessionId,
    required String reunionId,
    required String pointOdjId,
    required String pointOdjTitre,
    required VoteType type,
    required String userId,
    required String userName,
    String? userEmail,
    String? appartementId,
  }) async {
    _setVoting(true);
    _clearError();
    _clearSuccess();

    try {
      final vote = await _voteService.voter(
        sessionId: sessionId,
        reunionId: reunionId,
        pointOdjId: pointOdjId,
        pointOdjTitre: pointOdjTitre,
        type: type,
        userId: userId,
        userName: userName,
        userEmail: userEmail,
        appartementId: appartementId,
      );

      _userVotes[sessionId] = vote;
      _setSuccess('Vote enregistre avec succes');

      // Recharger la session
      await loadSessionDetails(sessionId, userId: userId);

      return vote;
    } catch (e) {
      _setError(e.toString());
      return null;
    } finally {
      _setVoting(false);
    }
  }

  Future<bool> modifierVote({
    required String voteId,
    required String sessionId,
    required VoteType nouveauType,
    required String userId,
  }) async {
    _setVoting(true);
    _clearError();
    _clearSuccess();

    try {
      final vote = await _voteService.modifierVote(voteId, nouveauType, userId);
      _userVotes[sessionId] = vote;
      _setSuccess('Vote modifie avec succes');

      await loadSessionDetails(sessionId, userId: userId);

      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setVoting(false);
    }
  }

  Future<bool> cloturerSession(String sessionId, String updatedBy) async {
    _setLoading(true);
    _clearError();

    try {
      await _voteService.cloturerSession(sessionId, updatedBy);
      _setSuccess('Vote cloture avec succes');
      await loadSessionDetails(sessionId);
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> modifierSession({
    required String sessionId,
    String? description,
    int? quorumRequis,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      await _voteService.modifierSession(
        sessionId,
        description: description,
        quorumRequis: quorumRequis,
      );
      _setSuccess('Session modifiee avec succes');
      await loadSessionDetails(sessionId);
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // ==========================================================================
  // PRIVATE METHODS
  // ==========================================================================

  void _setLoading(bool value) {
    _isLoading = value;
    _safeNotify();
  }

  void _setVoting(bool value) {
    _isVoting = value;
    _safeNotify();
  }

  void _clearError() {
    _errorMessage = null;
  }

  void _setError(String message) {
    _errorMessage = message;
    _safeNotify();
  }

  void _clearSuccess() {
    _successMessage = null;
  }

  void _setSuccess(String message) {
    _successMessage = message;
    Future.delayed(const Duration(seconds: 3), () {
      if (_successMessage == message) {
        _successMessage = null;
        _safeNotify();
      }
    });
    _safeNotify();
  }

  void _safeNotify() {
    if (_disposed) return;
    try {
      super.notifyListeners();
    } catch (_) {
      // ignore: swallow any notify errors if ChangeNotifier was disposed concurrently
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
