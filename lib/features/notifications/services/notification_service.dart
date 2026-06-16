import 'package:flutter/foundation.dart';
import 'package:copro_mobile_app/core/services/auth_service.dart';
import '../../../data/repositories/firestore_service.dart';

class NotificationService {
  NotificationService._privateConstructor();
  static final NotificationService _instance =
      NotificationService._privateConstructor();
  factory NotificationService() => _instance;

  final FirestoreService _fs = FirestoreService();

  // ==========================================================================
  // STATE MANAGEMENT (Remplace NotificationsProvider)
  // ==========================================================================
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = false;
  int _unreadCount = 0;
  String? _errorMessage;
  String? _successMessage;

  // Getters
  List<Map<String, dynamic>> get notifications => _notifications;
  bool get isLoading => _isLoading;
  int get unreadCount => _unreadCount;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;

  // Setters privés
  void _setLoading(bool value) => _isLoading = value;
  void _setError(String? message) => _errorMessage = message;
  void _clearError() => _errorMessage = null;

  // ==========================================================================
  // MÉTHODES PRIVÉES
  // ==========================================================================

  Future<void> _sendToUsers(
    List<String> userIds,
    String titre,
    String message, {
    String? type,
    String? priorite, // ✅ Ajouté
    String? entityId,
    String? entityType,
    String? lienUrl,
    String? lienLabel,
  }) async {
    if (userIds.isEmpty) return;
    // Vérifier si l'utilisateur courant est admin/president pour autoriser
    // l'écriture pour d'autres utilisateurs. Si ce n'est pas le cas, on
    // n'essaie pas d'écrire dans la collection notifications d'autres users
    // (cela provoquait des permission-denied selon les règles Firestore).
    final currentUserId = AuthService().currentUserId;
    final currentUserModel = await AuthService().getCurrentUserModel();
    final bool currentIsPrivileged = currentUserModel != null &&
        (currentUserModel.selectedRole == 'ADMIN' ||
            currentUserModel.selectedRole == 'PRESIDENT' ||
            currentUserModel.roles.contains('ADMIN'));

    await Future.wait(
      userIds.map((uid) async {
        try {
          // Autoriser si on écrit pour soi-même
          if (currentUserId != null && currentUserId == uid) {
            await _fs.addNotification(
              uid,
              titre,
              message,
              type: type ?? 'systeme',
              priorite: priorite ?? 'normale',
              entityId: entityId,
              entityType: entityType,
              lienUrl: lienUrl,
              lienLabel: lienLabel,
            );
            return;
          }

          // Autoriser si utilisateur courant a un rôle privilégié
          if (currentIsPrivileged) {
            await _fs.addNotification(
              uid,
              titre,
              message,
              type: type ?? 'systeme',
              priorite: priorite ?? 'normale',
              entityId: entityId,
              entityType: entityType,
              lienUrl: lienUrl,
              lienLabel: lienLabel,
            );
            return;
          }

          // Sinon on skip pour éviter les permission-denied. Pour un envoi
          // global (admins) ou cross-user, utilisez une Cloud Function admin.
          if (kDebugMode) {
            debugPrint(
                '[NotificationService] Skipping write for $uid: insufficient local privileges');
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('[NotificationService] failed write for $uid: $e');
          }
        }
      }),
    );
  }

  Future<List<String>> _getAdminIds() async {
    // Cette opération nécessite la lecture de la collection `users`, ce qui
    // est interdit pour des utilisateurs non-admin selon les règles Firestore.
    // Retourner une liste vide si l'utilisateur courant n'a pas les droits
    final currentUserModel = await AuthService().getCurrentUserModel();
    final isAdmin = currentUserModel != null &&
        (currentUserModel.selectedRole == 'ADMIN' ||
            currentUserModel.roles.contains('ADMIN'));
    if (!isAdmin) {
      if (kDebugMode) {
        debugPrint('[NotificationService] _getAdminIds skipped: not admin');
      }
      return [];
    }

    final users = await _fs.getAllUsers();
    return users
        .where((u) => u.roles.contains('ADMIN') || u.selectedRole == 'ADMIN')
        .map((u) => u.uid)
        .toList();
  }

  Future<List<String>> _getAllUserIds() async {
    final users = await _fs.getAllUsers();
    return users.map((u) => u.uid).toList();
  }

  // ========================================================================
  // Opérations CRUD avec gestion d'état (remplace le provider)
  // ========================================================================

  Future<void> loadNotifications(String userId, {int limitCount = 200}) async {
    _setLoading(true);
    _clearError();

    try {
      _notifications = await getUserNotificationsRaw(
        userId,
        limitCount: limitCount,
      );
      _unreadCount = await _fs.getUnreadNotificationsCount(userId);
      if (kDebugMode) {
        debugPrint(
            '📱 Loaded ${_notifications.length} notifications, $_unreadCount unread');
      }
    } catch (e) {
      _setError('Erreur chargement notifications: $e');
      if (kDebugMode) {
        debugPrint('❌ Erreur loadNotifications: $e');
      }
    } finally {
      _setLoading(false);
    }
  }

  Future<void> refresh(String userId, {int limitCount = 200}) async {
    await loadNotifications(userId, limitCount: limitCount);
  }

  Future<List<Map<String, dynamic>>> getUserNotificationsRaw(String userId,
      {bool unreadOnly = false, int limitCount = 200}) async {
    return await _fs.getUserNotifications(
      userId,
      unreadOnly: unreadOnly,
      limitCount: limitCount,
    );
  }

  Future<void> markerCommeLueLocal(String notificationId) async {
    final index = _notifications.indexWhere((n) => n['id'] == notificationId);
    if (index != -1) {
      _notifications[index]['lue'] = true;
      _unreadCount = (_unreadCount - 1).clamp(0, _unreadCount);
    }
  }

  Future<void> marquerCommeLue(String userId, String notificationId) async {
    try {
      await _fs.markNotificationAsRead(userId, notificationId);
      await markerCommeLueLocal(notificationId);
    } catch (e) {
      _setError('Erreur marquerCommeLue: $e');
      if (kDebugMode) {
        debugPrint('❌ Erreur marquerCommeLue: $e');
      }
    }
  }

  Future<void> marquerToutesCommeLues(String userId) async {
    try {
      await _fs.markAllNotificationsAsRead(userId);
      for (var i = 0; i < _notifications.length; i++) {
        _notifications[i]['lue'] = true;
      }
      _unreadCount = 0;
    } catch (e) {
      _setError('Erreur marquerToutesCommeLues: $e');
      if (kDebugMode) {
        debugPrint('❌ Erreur marquerToutesCommeLues: $e');
      }
    }
  }

  Future<void> deleteNotificationLocal(String notificationId) async {
    final wasUnread = _notifications.firstWhere(
          (n) => n['id'] == notificationId,
          orElse: () => {},
        )['lue'] ==
        false;

    _notifications.removeWhere((n) => n['id'] == notificationId);

    if (wasUnread) {
      _unreadCount = (_unreadCount - 1).clamp(0, _unreadCount);
    }
  }

  Future<void> deleteNotification(String userId, String notificationId) async {
    try {
      await _fs.deleteNotification(userId, notificationId);
      await deleteNotificationLocal(notificationId);
    } catch (e) {
      _setError('Erreur deleteNotification: $e');
      if (kDebugMode) {
        debugPrint('❌ Erreur deleteNotification: $e');
      }
    }
  }

  Future<int> getUnreadCount(String userId) async {
    return await _fs.getUnreadNotificationsCount(userId);
  }

  // ==========================================================================
  // TRAVAUX (MAINTENANCE)
  // ==========================================================================

  Future<void> notifyNouvelleDemandeTravaux({
    required String demandeurId,
    String? titre,
    String? travailId,
  }) async {
    final title = '🔧 Nouvelle demande de travaux';
    final body = titre != null
        ? 'Nouvelle demande : "$titre"'
        : 'Une nouvelle demande de travaux a été soumise.';
    final admins = await _getAdminIds();
    await _sendToUsers(
      admins,
      title,
      body,
      type: 'maintenance',
      priorite: 'normale',
      entityId: travailId,
      entityType: 'maintenance',
      lienUrl: travailId != null ? '/travaux/$travailId' : null,
      lienLabel: 'Traiter la demande',
    );
  }

  Future<void> notifyDemandeTravauxSoumise({
    required String destinataireId,
    String? titre,
    String? travailId,
  }) async {
    final title = '✅ Demande de travaux envoyée';
    final body = titre != null
        ? 'Votre demande "$titre" a bien été envoyée.'
        : 'Votre demande de travaux a bien été envoyée.';
    await _sendToUsers(
      [destinataireId],
      title,
      body,
      type: 'maintenance',
      priorite: 'info',
      entityId: travailId,
      entityType: 'maintenance',
      lienUrl: travailId != null ? '/travaux/$travailId' : null,
      lienLabel: 'Voir la demande',
    );
  }

  Future<void> notifyStatutTravaux({
    required String destinataireId,
    required String statut,
    String? titre,
    String? travailId,
  }) async {
    final title = '📋 Statut travaux changé';
    final body =
        'Le statut de${titre != null ? ' "$titre"' : ''} est maintenant : $statut.';
    await _sendToUsers(
      [destinataireId],
      title,
      body,
      type: 'maintenance',
      priorite: 'normale',
      entityId: travailId,
      entityType: 'maintenance',
      lienUrl: travailId != null ? '/travaux/$travailId' : null,
      lienLabel: 'Voir la demande',
    );
  }

  Future<void> notifyApprobationTravaux({
    required String destinataireId,
    String? titre,
    String? travailId,
  }) async {
    final title = '✅ Travaux approuvés';
    final body =
        'Votre demande de travaux${titre != null ? ' "$titre"' : ''} a été approuvée.';
    await _sendToUsers(
      [destinataireId],
      title,
      body,
      type: 'maintenance',
      priorite: 'normale',
      entityId: travailId,
      entityType: 'maintenance',
      lienUrl: travailId != null ? '/travaux/$travailId' : null,
      lienLabel: 'Voir la demande',
    );
  }

  Future<void> notifyRejetTravaux({
    required String destinataireId,
    String? titre,
    String? motif,
    String? travailId,
  }) async {
    final title = '❌ Travaux rejetés';
    final body =
        'Votre demande de travaux${titre != null ? ' "$titre"' : ''} a été rejetée.'
        '${motif != null ? ' Motif: $motif' : ''}';
    await _sendToUsers(
      [destinataireId],
      title,
      body,
      type: 'maintenance',
      priorite: 'haute',
      entityId: travailId,
      entityType: 'maintenance',
      lienUrl: travailId != null ? '/travaux/$travailId' : null,
      lienLabel: 'Voir le détail',
    );
  }

  Future<void> notifyTravauxTermines({
    required String destinataireId,
    String? titre,
    String? travailId,
  }) async {
    final title = '✅ Travaux terminés';
    final body =
        'Les travaux${titre != null ? ' "$titre"' : ''} sont terminés.';
    await _sendToUsers(
      [destinataireId],
      title,
      body,
      type: 'maintenance',
      priorite: 'info',
      entityId: travailId,
      entityType: 'maintenance',
      lienUrl: travailId != null ? '/travaux/$travailId' : null,
      lienLabel: 'Voir les détails',
    );
  }

  // ==========================================================================
  // RÉUNIONS
  // ==========================================================================

  Future<void> notifyNouvelleReunion({
    required String reunionId,
    required String titre,
    required String dateReunion,
    required String lieu,
    List<String>? participantIds,
    bool notifierTous = false,
  }) async {
    final title = '📅 Nouvelle réunion programmée';
    final body = 'Réunion "$titre" prévue le $dateReunion à $lieu.';

    List<String> destinataires;
    if (notifierTous) {
      destinataires = await _getAllUserIds();
    } else if (participantIds != null && participantIds.isNotEmpty) {
      destinataires = participantIds;
    } else {
      destinataires = await _getAdminIds();
    }

    await _sendToUsers(
      destinataires,
      title,
      body,
      type: 'reunion',
      priorite: 'normale',
      entityId: reunionId,
      entityType: 'reunion',
      lienUrl: '/reunions/$reunionId',
      lienLabel: 'Voir les détails',
    );
  }

  Future<void> notifyStatutReunion({
    required String reunionId,
    required String titre,
    required String nouveauStatut,
    List<String>? participantIds,
  }) async {
    final title = '📅 Statut réunion changé';
    final body = 'La réunion "$titre" a changé de statut : $nouveauStatut.';

    final destinataires = participantIds ?? await _getAdminIds();
    await _sendToUsers(
      destinataires,
      title,
      body,
      type: 'reunion',
      priorite: 'normale',
      entityId: reunionId,
      entityType: 'reunion',
      lienUrl: '/reunions/$reunionId',
      lienLabel: 'Voir les détails',
    );
  }

  Future<void> notifyPVReunionDisponible({
    required String reunionId,
    required String titre,
    required List<String> participantIds,
  }) async {
    final title = '📋 PV réunion disponible';
    final body = 'Le procès-verbal de "$titre" est disponible.';
    await _sendToUsers(
      participantIds,
      title,
      body,
      type: 'reunion',
      priorite: 'info',
      entityId: reunionId,
      entityType: 'reunion',
      lienUrl: '/reunions/$reunionId',
      lienLabel: 'Consulter le PV',
    );
  }

  // ==========================================================================
  // VOTES
  // ==========================================================================

  Future<void> notifyVoteOuvert({
    required String sessionId,
    required String reunionId,
    required String titrePoint,
    required List<String> participantIds,
  }) async {
    final title = '🗳️ Vote ouvert';
    final body = 'Un vote est ouvert pour : "$titrePoint"';
    await _sendToUsers(
      participantIds,
      title,
      body,
      type: 'vote',
      priorite: 'normale',
      entityId: sessionId,
      entityType: 'vote',
      lienUrl: '/reunions/$reunionId/vote/$sessionId',
      lienLabel: 'Voter maintenant',
    );
  }

  Future<void> notifyResultatVote({
    required String sessionId,
    required String reunionId,
    required String titrePoint,
    required List<String> participantIds,
  }) async {
    final title = '📊 Résultat vote disponible';
    final body = 'Les résultats du vote pour "$titrePoint" sont disponibles.';
    await _sendToUsers(
      participantIds,
      title,
      body,
      type: 'vote',
      priorite: 'info',
      entityId: sessionId,
      entityType: 'vote',
      lienUrl: '/reunions/$reunionId/vote/$sessionId',
      lienLabel: 'Voir les résultats',
    );
  }

  Future<void> notifyVoteSessionCreee({
    required String sessionId,
    required String reunionId,
    required String titrePoint,
    required List<String> participantIds,
  }) async {
    final title = '🗳️ Session de vote créée';
    final body = 'Une session de vote a été créée pour : "$titrePoint"';
    await _sendToUsers(
      participantIds,
      title,
      body,
      type: 'vote',
      priorite: 'normale',
      entityId: sessionId,
      entityType: 'vote',
      lienUrl: '/reunions/$reunionId/vote/$sessionId',
      lienLabel: 'Participer',
    );
  }

  // ==========================================================================
  // FINANCES
  // ==========================================================================

  Future<void> notifyPaiementValide({
    required String destinataireId,
    required double montant,
    String? paiementId,
  }) async {
    final title = '💰 Paiement validé';
    final body =
        'Votre paiement de ${montant.toStringAsFixed(2)} DT a été validé.';
    await _sendToUsers(
      [destinataireId],
      title,
      body,
      type: 'finance',
      priorite: 'info',
      entityId: paiementId,
      entityType: 'finance',
      lienUrl: paiementId != null ? '/paiements/$paiementId' : null,
      lienLabel: 'Voir le paiement',
    );
  }

  Future<void> notifyRetardPaiement({
    required String destinataireId,
    required double montant,
    String? detteId,
  }) async {
    final title = '⚠️ Retard paiement';
    final body =
        'Vous avez un retard de paiement de ${montant.toStringAsFixed(2)} DT.';
    await _sendToUsers(
      [destinataireId],
      title,
      body,
      type: 'finance',
      priorite: 'haute',
      entityId: detteId,
      entityType: 'finance',
      lienUrl: detteId != null ? '/dettes/$detteId' : null,
      lienLabel: 'Payer maintenant',
    );
  }

  Future<void> notifyPaiementRejete({
    required String destinataireId,
    required double montant,
    String? motif,
    String? paiementId,
  }) async {
    final title = '❌ Paiement rejeté';
    final body =
        'Votre paiement de ${montant.toStringAsFixed(2)} DT a été rejeté.${motif != null && motif.isNotEmpty ? ' Motif : $motif' : ''}';
    await _sendToUsers(
      [destinataireId],
      title,
      body,
      type: 'impaye',
      priorite: 'haute',
      entityId: paiementId,
      entityType: 'finance',
      lienUrl: paiementId != null ? '/paiements/$paiementId' : '/paiements',
      lienLabel: 'Voir le paiement',
    );
  }

  Future<void> notifyRelancePaiement({
    required String destinataireId,
    required double montant,
    String? paiementId,
    String? typeRelance,
    int? moisRetard,
    String? message,
  }) async {
    final title = typeRelance == 'urgent'
        ? '🚨 Mise en demeure de paiement'
        : typeRelance == 'ferme'
            ? '📋 Relance de paiement'
            : '💌 Rappel de paiement';
    final body = message ??
        (typeRelance == 'urgent'
            ? 'Malgré les relances précédentes, votre dette de ${montant.toStringAsFixed(2)} DT reste impayée.'
            : typeRelance == 'ferme'
                ? 'Un paiement de ${montant.toStringAsFixed(2)} DT est toujours en attente${moisRetard != null ? ' depuis $moisRetard mois' : ''}.'
                : 'Vous avez un paiement de ${montant.toStringAsFixed(2)} DT en attente. Merci de régulariser votre situation prochainement.');
    await _sendToUsers(
      [destinataireId],
      title,
      body,
      type: 'relance',
      priorite: typeRelance == 'urgent'
          ? 'critique'
          : typeRelance == 'ferme'
              ? 'haute'
              : 'normale',
      entityId: paiementId,
      entityType: 'finance',
      lienUrl: paiementId != null ? '/paiements/$paiementId' : '/paiements',
      lienLabel: 'Payer maintenant',
    );
  }

  Future<void> notifyImpayesMensuels({
    required int nbImpayees,
    required double totalDu,
    String? adminId,
  }) async {
    final title = '📊 Récapitulatif mensuel — $nbImpayees impayé(s)';
    final body =
        'Ce mois, $nbImpayees paiement(s) n\'ont pas été réglés. Total en attente : ${totalDu.toStringAsFixed(2)} DT.';
    final destinataires = adminId != null ? [adminId] : await _getAdminIds();
    await _sendToUsers(
      destinataires,
      title,
      body,
      type: 'impaye',
      priorite: nbImpayees > 5 ? 'critique' : 'haute',
      lienUrl: '/paiements',
      lienLabel: 'Gérer les impayés',
    );
  }

  Future<void> notifyNouvelleCharge({
    required List<String> destinataires,
    required String chargeLibelle,
    required double montant,
    String? chargeType,
    String? chargeId,
    bool notifIndividuelle = true,
  }) async {
    final title = '🧾 Nouvelle charge : $chargeLibelle';
    final body =
        'Une charge ${chargeType ?? 'enregistrée'} de ${montant.toStringAsFixed(2)} DT a été ajoutée.';
    await _sendToUsers(
      notifIndividuelle
          ? destinataires
          : (destinataires.isNotEmpty ? destinataires : <String>[]),
      title,
      body,
      type: 'charge',
      priorite: 'normale',
      entityId: chargeId,
      entityType: 'finance',
      lienUrl: '/charges',
      lienLabel: 'Voir les charges',
    );
  }

  Future<void> notifyRappelReunion({
    required String reunionId,
    required String titre,
    required String dateReunion,
    required String lieu,
    required List<String> participantIds,
  }) async {
    final title = '⏰ Rappel : "$titre" demain';
    final body =
        'La réunion "$titre" a lieu demain $dateReunion à $lieu. Pensez à préparer vos questions.';
    await _sendToUsers(
      participantIds,
      title,
      body,
      type: 'reunion',
      priorite: 'haute',
      entityId: reunionId,
      entityType: 'reunion',
      lienUrl: '/reunions/$reunionId',
      lienLabel: 'Détails de la réunion',
    );
  }

  Future<void> notifySeuilBudget({
    required String residenceNom,
    required double budgetTotal,
    required double depensesActuelles,
    required double pourcentage,
    int? annee,
    List<String>? destinataires,
  }) async {
    final title =
        'Budget ${pourcentage.toStringAsFixed(0)}% consommé — $residenceNom';
    final body =
        'Le budget ${annee ?? ''} de $residenceNom est utilisé à ${pourcentage.toStringAsFixed(0)}%. Dépenses actuelles : ${depensesActuelles.toStringAsFixed(2)} DT / ${budgetTotal.toStringAsFixed(2)} DT.';
    await _sendToUsers(
      destinataires ?? await _getAdminIds(),
      title,
      body,
      type: 'budget',
      priorite: pourcentage >= 90 ? 'critique' : 'haute',
      lienUrl: '/budget',
      lienLabel: 'Voir le budget',
    );
  }

  Future<void> notifyBudgetDepasse({
    required String residenceNom,
    required double budgetTotal,
    required double depensesActuelles,
    required double pourcentage,
    int? annee,
    List<String>? destinataires,
  }) async {
    final depassement = depensesActuelles - budgetTotal;
    final title = '🚨 Budget dépassé — $residenceNom';
    final body =
        'Le budget ${annee ?? ''} de $residenceNom est dépassé de ${depassement.toStringAsFixed(2)} DT (${pourcentage.toStringAsFixed(0)}% consommé).';
    await _sendToUsers(
      destinataires ?? await _getAdminIds(),
      title,
      body,
      type: 'budget',
      priorite: 'critique',
      lienUrl: '/budget',
      lienLabel: 'Réviser le budget',
    );
  }

  Future<void> notifyBienvenue({
    required String destinataireId,
    required String fullname,
    required String role,
  }) async {
    final title = '👋 Bienvenue sur SyndicPro, $fullname !';
    final body =
        'Votre compte a été créé avec le rôle "$role". Complétez votre profil pour profiter de toutes les fonctionnalités.';
    await _sendToUsers(
      [destinataireId],
      title,
      body,
      type: 'bienvenue',
      priorite: 'info',
      lienUrl: '/profil',
      lienLabel: 'Compléter mon profil',
    );
  }

  Future<void> notifyContratExpiration({
    required String contratNom,
    required String dateExpiration,
    required int joursRestants,
    String? adminId,
  }) async {
    final isUrgent = joursRestants < 15;
    final title = '${isUrgent ? '🚨' : '⚠️'} Contrat expirant — $contratNom';
    final body =
        'Le contrat "$contratNom" arrive à expiration le $dateExpiration (dans $joursRestants jour${joursRestants > 1 ? 's' : ''}). Pensez à le renouveler.';
    final destinataires = adminId != null ? [adminId] : await _getAdminIds();
    await _sendToUsers(
      destinataires,
      title,
      body,
      type: 'systeme',
      priorite: isUrgent ? 'haute' : 'normale',
      lienUrl: '/charges',
      lienLabel: 'Voir le contrat',
    );
  }

  Future<void> notifySysteme({
    required List<String> destinataires,
    required String titre,
    required String message,
    String? lienUrl,
    String? lienLabel,
    String? priorite,
  }) async {
    await _sendToUsers(
      destinataires,
      titre,
      message,
      type: 'systeme',
      priorite: priorite ?? 'info',
      lienUrl: lienUrl,
      lienLabel: lienLabel,
    );
  }

  Future<void> notifyPaiementPartiel({
    required String destinataireId,
    required double montantPaye,
    required double montantTotal,
    String? paiementId,
  }) async {
    final title = '💰 Paiement partiel';
    final body =
        'Paiement partiel de ${montantPaye.toStringAsFixed(2)} DT enregistré. Total dû: ${montantTotal.toStringAsFixed(2)} DT.';
    await _sendToUsers(
      [destinataireId],
      title,
      body,
      type: 'finance',
      priorite: 'normale',
      entityId: paiementId,
      entityType: 'finance',
      lienUrl: paiementId != null ? '/paiements/$paiementId' : null,
      lienLabel: 'Voir le détail',
    );
  }

  Future<void> notifyDepenseCreee({
    required List<String> destinataires,
    required String libelle,
    required double montant,
    String? depenseId,
  }) async {
    final title = '💸 Dépense créée';
    final body =
        'Nouvelle dépense "$libelle" de ${montant.toStringAsFixed(2)} DT enregistrée.';
    await _sendToUsers(
      destinataires,
      title,
      body,
      type: 'finance',
      priorite: 'normale',
      entityId: depenseId,
      entityType: 'finance',
      lienUrl: depenseId != null ? '/depenses/$depenseId' : null,
      lienLabel: 'Voir la dépense',
    );
  }

  Future<void> notifySoldeInsuffisant({
    required List<String> destinataires,
    required String raison,
    double? montant,
  }) async {
    final title = '⚠️ Solde insuffisant';
    final body = montant != null
        ? 'Solde insuffisant pour $raison (${montant.toStringAsFixed(2)} DT requis).'
        : 'Solde insuffisant pour $raison.';
    await _sendToUsers(
      destinataires,
      title,
      body,
      type: 'finance',
      priorite: 'critique',
    );
  }

  Future<void> notifyDetteGeneree({
    required String destinataireId,
    required String description,
    required double montant,
    String? detteId,
  }) async {
    final title = '📋 Nouvelle dette générée';
    final body = '$description (${montant.toStringAsFixed(2)} DT)';
    await _sendToUsers(
      [destinataireId],
      title,
      body,
      type: 'finance',
      priorite: 'info',
      entityId: detteId,
      entityType: 'finance',
      lienUrl: detteId != null ? '/dettes/$detteId' : null,
      lienLabel: 'Voir le détail',
    );
  }

  Future<void> notifyRelanceImpayee({
    required String destinataireId,
    required double montant,
    String? detteId,
  }) async {
    final title = '📧 Relance impayé';
    final body =
        'Rappel : paiement de ${montant.toStringAsFixed(2)} DT en retard.';
    await _sendToUsers(
      [destinataireId],
      title,
      body,
      type: 'finance',
      priorite: 'haute',
      entityId: detteId,
      entityType: 'finance',
      lienUrl: detteId != null ? '/dettes/$detteId' : null,
      lienLabel: 'Payer maintenant',
    );
  }

  // ==========================================================================
  // DOCUMENTS
  // ==========================================================================

  Future<void> notifyDocumentAjoute({
    required List<String> destinataires,
    required String nomDocument,
    String? documentId,
  }) async {
    final title = '📄 Document ajouté';
    final body = 'Nouveau document disponible : "$nomDocument"';
    await _sendToUsers(
      destinataires,
      title,
      body,
      type: 'document',
      priorite: 'info',
      entityId: documentId,
      entityType: 'document',
      lienUrl: documentId != null ? '/documents/$documentId' : null,
      lienLabel: 'Voir le document',
    );
  }
}
