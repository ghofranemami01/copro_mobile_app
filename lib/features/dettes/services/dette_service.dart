// lib/features/dettes/services/dette_service.dart

import 'package:flutter/foundation.dart';
import 'package:copro_mobile_app/data/models/dette_model.dart';
import 'package:copro_mobile_app/data/models/paiement_model.dart';
import 'package:copro_mobile_app/data/repositories/firestore_service.dart';
import 'package:copro_mobile_app/data/repositories/dette_repository.dart';
import 'package:copro_mobile_app/data/repositories/paiement_repository.dart';

class DettesService extends ChangeNotifier {
  final DetteRepository _detteRepo = DetteRepository();
  final PaiementRepository _paiementRepo = PaiementRepository();
  final FirestoreService _firestoreService = FirestoreService();

  // État
  List<DetteModel> _dettes = [];
  List<VueCoproprietaire> _vues = [];
  List<Map<String, dynamic>> _coproprietaires = [];
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;
  String? _successMessage;

  // Filtres
  String _searchTerm = '';
  int? _selectedAnnee;
  String? _selectedCoproprietaire;
  String _selectedTab = 'toutes';

  // Pagination
  int _currentPage = 1;
  int _pageSize = 10;

  // Année courante
  final int _currentYear = DateTime.now().year;

  // Map des utilisateurs et appartements (pour lookup)
  final Map<String, Map<String, dynamic>> _usersMap = {};
  final Map<String, Map<String, dynamic>> _appartementsMap = {};

  // ==================== GETTERS ====================

  List<DetteModel> get dettes => _dettes;
  List<VueCoproprietaire> get vues => _vues;
  List<Map<String, dynamic>> get coproprietaires => _coproprietaires;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;
  String get searchTerm => _searchTerm;
  int? get selectedAnnee => _selectedAnnee;
  String? get selectedCoproprietaire => _selectedCoproprietaire;
  String get selectedTab => _selectedTab;
  int get currentPage => _currentPage;
  int get pageSize => _pageSize;
  int get currentYear => _currentYear;

  // ==================== VUES FILTRÉES ====================

  List<VueCoproprietaire> get filteredVues {
    List<VueCoproprietaire> list = List.from(_vues);

    switch (_selectedTab) {
      case 'impayees':
        list = list.where((v) => v.statut == DetteStatut.impayee).toList();
        break;
      case 'partielles':
        list = list.where((v) => v.statut == DetteStatut.partielle).toList();
        break;
      case 'payees':
        list = list.where((v) => v.statut == DetteStatut.payee).toList();
        break;
    }

    if (_searchTerm.isNotEmpty) {
      final term = _searchTerm.toLowerCase();
      list = list.where((v) =>
      getCoproprietaireNom(v.coproprietaireId).toLowerCase().contains(term) ||
          getAppartementLabel(v.appartementId).toLowerCase().contains(term)
      ).toList();
    }

    if (_selectedAnnee != null) {
      list = list.where((v) => v.dettes.any((d) => d.annee == _selectedAnnee)).toList();
    }

    if (_selectedCoproprietaire != null && _selectedCoproprietaire != 'tous') {
      list = list.where((v) => v.coproprietaireId == _selectedCoproprietaire).toList();
    }

    return list;
  }

  List<VueCoproprietaire> get pagedVues {
    final start = (_currentPage - 1) * _pageSize;
    final end = start + _pageSize;
    return filteredVues.length > start
        ? filteredVues.sublist(start, end > filteredVues.length ? filteredVues.length : end)
        : [];
  }

  int get totalPages => filteredVues.isEmpty ? 1 : ((filteredVues.length - 1) ~/ _pageSize) + 1;

  // ==================== KPIs ====================

  double get kpiArrieresAnneePrec => _vues.fold(0.0, (s, v) => s + v.arrieresAnneePrec);
  double get kpiCourantAnneeCourante => _vues.fold(0.0, (s, v) => s + v.courantAnneeCourante);
  double get kpiTotalDu => _vues.fold(0.0, (s, v) => s + v.totalDu);

  double get kpiTauxRecouvrement => _getStats().tauxRecouvrement;

  int get dettesImpayeesCount => filteredVues.where((v) => v.statut == DetteStatut.impayee).length;
  int get dettesPartiellesCount => filteredVues.where((v) => v.statut == DetteStatut.partielle).length;
  int get dettesPayeesCount => filteredVues.where((v) => v.statut == DetteStatut.payee).length;

  double get pageTotalArrieresPrec => pagedVues.fold(0.0, (s, v) => s + v.arrieresAnneePrec);
  double get pageTotalCourant => pagedVues.fold(0.0, (s, v) => s + v.courantAnneeCourante);
  double get pageTotalDu => pagedVues.fold(0.0, (s, v) => s + v.totalDu);

  List<int> get anneesDisponibles {
    final years = <int>{};
    for (final d in _dettes) {
      years.add(d.annee);
    }
    var list = years.toList()..sort((a, b) => b.compareTo(a));
    if (list.isEmpty) list = [_currentYear];
    return list;
  }

  // ==================== MÉTHODES PRINCIPALES ====================

  Future<void> loadDettes({String? residenceId}) async {
    _setLoading(true);
    _clearError();

    try {
      final dettes = await _detteRepo.getAll(residenceId: residenceId);
      _dettes = dettes;
      debugPrint('✅ ${_dettes.length} dettes chargées');
      await loadLookupData();
      _buildVues();
      await loadCoproprietaires();
      notifyListeners();
    } catch (e) {
      debugPrint('❌ Erreur chargement des dettes: $e');
      _setError('Erreur chargement des dettes: $e');
      _dettes = [];
      _vues = [];
      notifyListeners();
    } finally {
      _setLoading(false);
    }
  }

  Future<void> loadLookupData() async {
    try {
      final results = await Future.wait([
        _firestoreService.getAllUsers(),
        _firestoreService.getAllAppartements(),
      ]);

      final users = results[0] as List<dynamic>;
      final appartements = results[1] as List<dynamic>;

      final Map<String, Map<String, dynamic>> usersMap = {};
      for (final user in users) {
        if (user.uid != null) {
          usersMap[user.uid.toString()] = {
            'fullName': user.fullName,
            'fullname': user.fullName,
            'email': user.email,
          };
        }
      }
      setUsersMap(usersMap);

      final Map<String, Map<String, dynamic>> aptsMap = {};
      for (final apt in appartements) {
        if (apt['id'] != null) {
          aptsMap[apt['id'].toString()] = apt;
        }
      }
      setAppartementsMap(aptsMap);
    } catch (e) {
      debugPrint('⚠️ Erreur chargement des données de lookup: $e');
    }
  }

  Future<void> loadCoproprietaires() async {
    try {
      final users = await _firestoreService.getAllUsers();
      _coproprietaires = users
          .where((user) {
        final role = user.selectedRole.toLowerCase();
        final roles = user.roles.map((r) => r.toLowerCase()).toList();
        return role.contains('copro') ||
            roles.any((r) => r.contains('copro') || r.contains('resident'));
      })
          .map((user) => {
        'id': user.uid,
        'fullName': user.fullName?.isNotEmpty == true
            ? user.fullName!
            : (user.email.isNotEmpty ? user.email : user.uid),
        'email': user.email,
      })
          .toList()
        ..sort((a, b) => (a['fullName'] ?? '').toString().compareTo((b['fullName'] ?? '').toString()));
      notifyListeners();
    } catch (e) {
      debugPrint('⚠️ Erreur chargement copropriétaires: $e');
      _coproprietaires = [];
    }
  }

  Future<void> refresh({String? residenceId}) async {
    await loadDettes(residenceId: residenceId);
  }

  void _buildVues() {
    final Map<String, List<DetteModel>> grouped = {};

    for (final dette in _dettes) {
      final key = '${dette.coproprietaireId}|${dette.appartementId}';
      grouped.putIfAbsent(key, () => []).add(dette);
    }

    _vues = grouped.entries.map((entry) {
      final parts = entry.key.split('|');
      final coproprietaireId = parts.isNotEmpty ? parts[0] : '';
      final appartementId = parts.length > 1 ? parts[1] : '';
      return VueCoproprietaire.fromDettes(
        entry.value,
        coproprietaireId,
        appartementId,
        _currentYear,
      );
    }).toList()
      ..sort((a, b) => b.totalDu.compareTo(a.totalDu));
  }

  DetteStats _getStats() {
    return DetteStats(
      totalOriginal: _dettes.fold(0.0, (s, d) => s + d.montantOriginal),
      totalPaye: _dettes.fold(0.0, (s, d) => s + d.montantPaye),
      totalRestant: _dettes.fold(0.0, (s, d) => s + d.montantRestant),
      nbDettes: _dettes.length,
      nbImpayees: _dettes.where((d) => d.statut == DetteStatut.impayee).length,
      nbPartielles: _dettes.where((d) => d.statut == DetteStatut.partielle).length,
      nbPayees: _dettes.where((d) => d.statut == DetteStatut.payee).length,
      tauxRecouvrement: _dettes.isNotEmpty
          ? (_dettes.fold(0.0, (s, d) => s + d.montantPaye) /
          _dettes.fold(0.0, (s, d) => s + d.montantOriginal)) * 100
          : 0,
      arrieresParAnnee: {},
    );
  }

  // ==================== MÉTHODES POUR QUICK PAYMENT ====================

  Future<bool> hasDettesNonSoldees(String coproprietaireId) async {
    if (coproprietaireId.isEmpty) {
      debugPrint('⚠️ hasDettesNonSoldees: ID copropriétaire vide');
      return false;
    }

    try {
      final dettes = await _detteRepo.getDettesNonSoldees(coproprietaireId);
      return dettes.isNotEmpty;
    } catch (e) {
      debugPrint('❌ Erreur hasDettesNonSoldees: $e');
      return false;
    }
  }

  Future<double> getMontantTotalDettes(String coproprietaireId) async {
    if (coproprietaireId.isEmpty) return 0.0;

    try {
      final dettes = await _detteRepo.getDettesNonSoldees(coproprietaireId);
      return dettes.fold<double>(0.0, (sum, dette) => sum + dette.montantRestant);
    } catch (e) {
      debugPrint('❌ Erreur getMontantTotalDettes: $e');
      return 0.0;
    }
  }

  Future<List<DetteModel>> getDettesNonSoldeesList(String coproprietaireId) async {
    if (coproprietaireId.isEmpty) return [];

    try {
      return await _detteRepo.getDettesNonSoldees(coproprietaireId);
    } catch (e) {
      debugPrint('❌ Erreur getDettesNonSoldeesList: $e');
      return [];
    }
  }

  bool hasDettesNonSoldeesSync(String coproprietaireId) {
    return _dettes.any((dette) =>
    dette.coproprietaireId == coproprietaireId &&
        dette.statut != DetteStatut.payee &&
        dette.montantRestant > 0);
  }

  double getMontantTotalDettesSync(String coproprietaireId) {
    return _dettes
        .where((dette) =>
    dette.coproprietaireId == coproprietaireId &&
        dette.statut != DetteStatut.payee)
        .fold(0.0, (sum, dette) => sum + dette.montantRestant);
  }

  DetteModel? getDettePrioritaire(String coproprietaireId) {
    final dettesNonSoldees = _dettes
        .where((dette) =>
    dette.coproprietaireId == coproprietaireId &&
        dette.statut != DetteStatut.payee &&
        dette.montantRestant > 0)
        .toList();

    if (dettesNonSoldees.isEmpty) return null;

    dettesNonSoldees.sort((a, b) {
      if (a.priorite == DettePriorite.URGENTE && b.priorite != DettePriorite.URGENTE) return -1;
      if (a.priorite != DettePriorite.URGENTE && b.priorite == DettePriorite.URGENTE) return 1;
      return a.dateEcheance.compareTo(b.dateEcheance);
    });

    return dettesNonSoldees.first;
  }

  // ==================== FILTRES ====================

  void setSearchTerm(String term) {
    _searchTerm = term;
    _resetPagination();
    notifyListeners();
  }

  void setSelectedAnnee(int? annee) {
    _selectedAnnee = annee;
    _resetPagination();
    notifyListeners();
  }

  void setSelectedCoproprietaire(String? coproprietaireId) {
    _selectedCoproprietaire = coproprietaireId;
    _resetPagination();
    notifyListeners();
  }

  void setSelectedTab(String tab) {
    _selectedTab = tab;
    _resetPagination();
    notifyListeners();
  }

  void resetFilters() {
    _searchTerm = '';
    _selectedAnnee = null;
    _selectedCoproprietaire = null;
    _selectedTab = 'toutes';
    _resetPagination();
    notifyListeners();
  }

  // ==================== PAGINATION ====================

  void setPage(int page) {
    if (page >= 1 && page <= totalPages) {
      _currentPage = page;
      notifyListeners();
    }
  }

  void setPageSize(int size) {
    _pageSize = size;
    _resetPagination();
    notifyListeners();
  }

  void nextPage() {
    if (_currentPage < totalPages) {
      _currentPage++;
      notifyListeners();
    }
  }

  void prevPage() {
    if (_currentPage > 1) {
      _currentPage--;
      notifyListeners();
    }
  }

  void _resetPagination() {
    _currentPage = 1;
  }

  // ==================== LOOKUP HELPERS ====================

  String getCoproprietaireNom(String id) {
    final user = _usersMap[id];
    if (user != null) {
      return user['fullName'] ?? user['fullname'] ?? user['email'] ?? id;
    }
    return 'Propriétaire inconnu';
  }

  String getCoproprietaireEmail(String id) {
    return _usersMap[id]?['email'] ?? '';
  }

  String getAppartementLabel(String id) {
    final apt = _appartementsMap[id];
    if (apt != null) {
      final numero = apt['numero'] ?? apt['apartmentNumber'] ?? apt['appartement'];
      if (numero != null && numero.toString().isNotEmpty) {
        return 'Appt $numero';
      }
      return 'Appartement ${apt['id'] ?? id}';
    }
    return 'Appartement inconnu';
  }

  String getInitiales(String? nom) {
    if (nom == null || nom.isEmpty) return '?';
    final parts = nom.split(' ');
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  void setUsersMap(Map<String, Map<String, dynamic>> map) {
    _usersMap.clear();
    _usersMap.addAll(map);
    notifyListeners();
  }

  void setAppartementsMap(Map<String, Map<String, dynamic>> map) {
    _appartementsMap.clear();
    _appartementsMap.addAll(map);
    notifyListeners();
  }

  // ==================== ACTIONS SUR LES DETTES ====================

  Future<bool> enregistrerPaiement({
    required String detteId,
    required double montant,
    required DateTime datePaiement,
    required String modePaiement,
    String? reference,
    String? notes,
  }) async {
    _setSaving(true);
    _clearError();
    _clearSuccess();

    try {
      debugPrint('💰 Enregistrement paiement: dette=$detteId, montant=$montant');

      final dette = await _detteRepo.getById(detteId);
      if (dette == null) {
        throw Exception('Dette non trouvée');
      }

      final payment = PaymentModel(
        id: '',
        reference: reference ?? _generateReference(),
        montant: montant,
        modePaiement: modePaiement,
        appartementId: dette.appartementId,
        coproprietaireId: dette.coproprietaireId,
        coproprietaireNom: dette.coproprietaireNom,
        datePaiement: datePaiement,
        status: PaymentStatus.pending,
        description: notes,
        createdAt: datePaiement,
        updatedAt: datePaiement,
      );

      final paymentId = await _paiementRepo.createPaiement(payment);
      debugPrint('✅ Paiement créé: $paymentId');

      final detteMaj = await _detteRepo.affecterPaiement(detteId, montant, paymentId);
      debugPrint('✅ Dette mise à jour: ${detteMaj?.statut}');

      String statusValue;
      if (detteMaj?.statut == DetteStatut.payee) {
        statusValue = 'paid';
      } else if (detteMaj?.statut == DetteStatut.partielle) {
        statusValue = 'partial';
      } else {
        statusValue = 'pending';
      }
      await _paiementRepo.updatePaiementStatus(paymentId, statusValue);

      await loadDettes();

      _setSuccess('Paiement de ${montant.toStringAsFixed(2)} DT enregistré');
      return true;
    } catch (e) {
      debugPrint('❌ Erreur lors du paiement: $e');
      _setError('Erreur lors du paiement: $e');
      return false;
    } finally {
      _setSaving(false);
    }
  }

  Future<bool> incrementerRelance(String detteId) async {
    _setSaving(true);
    _clearError();
    _clearSuccess();

    try {
      await _detteRepo.incrementerRelance(detteId);
      await loadDettes();
      _setSuccess('Relance envoyée');
      return true;
    } catch (e) {
      debugPrint('❌ Erreur lors de l\'envoi de la relance: $e');
      _setError('Erreur lors de l\'envoi de la relance: $e');
      return false;
    } finally {
      _setSaving(false);
    }
  }

  String _generateReference() {
    return 'PAY-${DateTime.now().millisecondsSinceEpoch}-${DateTime.now().microsecond % 10000}';
  }

  // ==================== ÉTATS ====================

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setSaving(bool value) {
    _isSaving = value;
    notifyListeners();
  }

  void _setError(String? message) {
    _errorMessage = message;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
  }

  void _setSuccess(String? message) {
    _successMessage = message;
    Future.delayed(const Duration(seconds: 3), () {
      if (_successMessage == message) {
        _successMessage = null;
        notifyListeners();
      }
    });
    notifyListeners();
  }

  void _clearSuccess() {
    _successMessage = null;
  }

  @override
  void dispose() {
    _dettes.clear();
    _vues.clear();
    _coproprietaires.clear();
    _usersMap.clear();
    _appartementsMap.clear();
    super.dispose();
  }
}