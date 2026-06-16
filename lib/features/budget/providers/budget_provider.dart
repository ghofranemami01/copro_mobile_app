import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:copro_mobile_app/data/models/paiement_model.dart';
import 'package:flutter/foundation.dart';
import 'package:copro_mobile_app/data/models/budget_model.dart';
import 'package:copro_mobile_app/data/repositories/budget_repository.dart';
import 'package:copro_mobile_app/data/repositories/depense_repository.dart';
import 'package:copro_mobile_app/data/repositories/paiement_repository.dart';
import 'package:copro_mobile_app/data/models/depense_model.dart';

class BudgetProvider extends ChangeNotifier {
  final BudgetRepository _budgetRepo = BudgetRepository();
  final DepenseRepository _depenseRepo = DepenseRepository();
  final PaiementRepository _paiementRepo = PaiementRepository();

  // État
  List<LigneBudgetModel> _lignes = [];
  FinancialSummary _resume = FinancialSummary.empty();
  List<BudgetMensuel> _ventilation = [];
  List<ReportExercice> _reports = [];

  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;
  String? _successMessage;

  // Filtres
  int _selectedYear = DateTime.now().year;
  LigneType? _typeFilter;
  BudgetCategorie? _categorieFilter;
  List<int> _availableYears = [];

  // Pagination
  int _currentPage = 1;
  int _pageSize = 10;

  // Onglet actif
  String _activeTab = 'dashboard';

  // Dépenses
  double _depensesPayees = 0;
  double _depensesEngagees = 0;
  double _depensesPrevues = 0;

  // Getters
  List<LigneBudgetModel> get lignes => _lignes;
  FinancialSummary get resume => _resume;
  List<BudgetMensuel> get ventilation => _ventilation;
  List<ReportExercice> get reports => _reports;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;
  int get selectedYear => _selectedYear;
  LigneType? get typeFilter => _typeFilter;
  BudgetCategorie? get categorieFilter => _categorieFilter;
  String get activeTab => _activeTab;
  double get depensesPayees => _depensesPayees;
  double get depensesEngagees => _depensesEngagees;
  double get depensesPrevues => _depensesPrevues;
  List<int> get availableYears => _availableYears;

  // Lignes filtrées
  List<LigneBudgetModel> get filteredLignes {
    var list = _lignes;
    if (_typeFilter != null) {
      list = list.where((l) => l.type == _typeFilter).toList();
    }
    if (_categorieFilter != null) {
      list = list.where((l) => l.categorie == _categorieFilter).toList();
    }
    return list;
  }

  // Lignes paginées
  List<LigneBudgetModel> get pagedLignes {
    final start = (_currentPage - 1) * _pageSize;
    final end = start + _pageSize;
    return filteredLignes.length > start
        ? filteredLignes.sublist(
        start, end > filteredLignes.length ? filteredLignes.length : end)
        : [];
  }

  int get totalPages => filteredLignes.isEmpty
      ? 1
      : ((filteredLignes.length - 1) ~/ _pageSize) + 1;

  int get currentPage => _currentPage;
  int get pageSize => _pageSize;

  // ✅ CORRIGÉ: utiliser 0.0 au lieu de 0
  double get totalFiltrePrevu =>
      filteredLignes.fold(0.0, (s, l) => s + l.montantPrevu);
  double get totalFiltreReel =>
      filteredLignes.fold(0.0, (s, l) => s + (l.montantReel ?? 0));

  double get totalMontantPrevu =>
      _ventilation.fold(0.0, (s, m) => s + m.montantPrevu);
  double get totalCotisationsAttendues =>
      _ventilation.fold(0.0, (s, m) => s + m.cotisationsAttendues);
  double get totalEncaisse =>
      _ventilation.fold(0.0, (s, m) => s + m.encaisse);
  double get totalResteAEncaisser =>
      _ventilation.fold(0.0, (s, m) => s + m.resteAEncaisser);
  double get totalDepenses =>
      _ventilation.fold(0.0, (s, m) => s + m.depenses);
  double get totalSolde =>
      _ventilation.fold(0.0, (s, m) => s + m.solde);

  bool get peutCloturer {
    final moisCourant = DateTime.now().month;
    return moisCourant >= 12 || moisCourant == 1;
  }

  // ==========================================================================
  // MÉTHODES PRINCIPALES
  // ==========================================================================

  Future<void> loadBudget({String? residenceId}) async {
    _setLoading(true);
    _clearError();

    try {
      // ✅ Rafraîchir le cache des dépenses AVANT de charger le budget
      await _rafraichirDepensesCache(_selectedYear);

      final results = await Future.wait([
        _budgetRepo.getByAnneeEnrichi(_selectedYear, residenceId: residenceId),
        _budgetRepo.calculerResumeFinancier(_selectedYear,
            residenceId: residenceId),
        _budgetRepo.calculerVentilationMensuelle(_selectedYear,
            residenceId: residenceId),
        _budgetRepo.getReportsParAnnee(_selectedYear),
      ]);

      _lignes = results[0] as List<LigneBudgetModel>;
      _resume = results[1] as FinancialSummary;
      _ventilation = results[2] as List<BudgetMensuel>;
      _reports = results[3] as List<ReportExercice>;

      _calculateAvailableYears();
      await _loadDepensesStats(residenceId);

      notifyListeners();
    } catch (e) {
      debugPrint('❌ Erreur chargement budget: $e');
      _setError('Erreur chargement budget: $e');
      _lignes = [];
    } finally {
      _setLoading(false);
    }
  }

  // ✅ NOUVELLE MÉTHODE : Rafraîchir le cache des dépenses
  Future<void> _rafraichirDepensesCache(int annee) async {
    try {
      final depenses = await _depenseRepo.getAll(annee: annee);

      double paye = 0;
      double engage = 0;
      double prevu = 0;

      for (final d in depenses) {
        if (d.statut == DepenseStatut.payee) {
          paye += d.montant;
        } else if (d.statut == DepenseStatut.engagee) {
          engage += d.montant;
        } else if (d.statut == DepenseStatut.prevue) {
          prevu += d.montant;
        }
      }

      _depensesPayees = paye;
      _depensesEngagees = engage;
      _depensesPrevues = prevu;

      debugPrint(
          '💰 Cache dépenses rafraîchi pour $annee: payées=$paye, engagées=$engage, prévues=$prevu');
    } catch (e) {
      debugPrint('❌ Erreur rafraîchissement cache dépenses: $e');
    }
  }

  void _calculateAvailableYears() {
    final Set<int> yearsFromLignes = {};
    for (final l in _lignes) {
      if (l.annee > 0) yearsFromLignes.add(l.annee);
    }

    final currentYear = DateTime.now().year;
    yearsFromLignes.add(currentYear);
    yearsFromLignes.add(currentYear - 1);
    yearsFromLignes.add(currentYear + 1);

    if (yearsFromLignes.isNotEmpty) {
      _availableYears = yearsFromLignes.toList()
        ..sort((a, b) => b.compareTo(a));
    } else {
      _availableYears = [currentYear];
    }
  }

  Future<Map<BudgetCategorie, Map<String, double>>> getStatsByCategorie() async {
    final map = <BudgetCategorie, Map<String, double>>{};
    for (final l in _lignes) {
      if (l.type != LigneType.depense) continue;
      final key = l.categorie;
      final entry = map.putIfAbsent(key, () => {'prevu': 0.0, 'reel': 0.0});
      entry['prevu'] = (entry['prevu'] ?? 0) + l.montantPrevu;
      entry['reel'] = (entry['reel'] ?? 0) + (l.montantReel ?? 0);
    }
    return map;
  }

  // ✅ MODIFIÉE : Rafraîchir le cache avant de recharger
  Future<void> refresh({String? residenceId}) async {
    await _rafraichirDepensesCache(_selectedYear);
    await loadBudget(residenceId: residenceId);
  }

  Future<void> changeYear(int year, {String? residenceId}) async {
    if (_selectedYear == year) return;
    _selectedYear = year;
    _currentPage = 1;
    await loadBudget(residenceId: residenceId);
  }

  Future<void> setActiveTab(String tab) async {
    _activeTab = tab;
    notifyListeners();
  }

  Future<void> setTypeFilter(LigneType? type) async {
    _typeFilter = type;
    _currentPage = 1;
    notifyListeners();
  }

  Future<void> setCategorieFilter(BudgetCategorie? categorie) async {
    _categorieFilter = categorie;
    _currentPage = 1;
    notifyListeners();
  }

  void resetFilters() {
    _typeFilter = null;
    _categorieFilter = null;
    _currentPage = 1;
    notifyListeners();
  }

  void setPage(int page) {
    if (page >= 1 && page <= totalPages) {
      _currentPage = page;
      notifyListeners();
    }
  }

  void setPageSize(int size) {
    _pageSize = size;
    _currentPage = 1;
    notifyListeners();
  }

  Future<void> rafraichirMontantsReels({String? residenceId}) async {
    _setLoading(true);
    _clearError();

    try {
      final enrichies = await _budgetRepo.getByAnneeEnrichi(_selectedYear,
          residenceId: residenceId);
      for (final ligne in enrichies) {
        if (ligne.id != null &&
            ligne.chargeId != null &&
            ligne.montantReel != null) {
          await _budgetRepo.update(ligne.id!, {
            'montantReel': ligne.montantReel,
            'statut': _statutToString(ligne.statut)
          });
        }
      }
      await loadBudget(residenceId: residenceId);
      _setSuccess('Données financières synchronisées');
    } catch (e) {
      _setError('Erreur lors de la synchronisation: $e');
    } finally {
      _setLoading(false);
    }
  }

  // ✅ CORRIGÉ: Utiliser debugPrint au lieu de print
  Future<void> debugDepenses() async {
    debugPrint('=== DIAGNOSTIC COMPLET DES DÉPENSES ===');

    final snapshot =
    await FirebaseFirestore.instance.collection('depenses').get();
    debugPrint('Total documents dans "depenses": ${snapshot.docs.length}');

    for (final doc in snapshot.docs) {
      final data = doc.data();
      debugPrint('Document: ${doc.id}');
      debugPrint('  libelle: ${data['libelle']}');
      debugPrint('  montant: ${data['montant']}');
      debugPrint('  statut: ${data['statut']}');
      debugPrint('  dateReelle: ${data['dateReelle']}');
      debugPrint('  datePrevue: ${data['datePrevue']}');
      debugPrint('  ---');
    }

    final toutesDepenses = await _depenseRepo.getAll();
    debugPrint('\nVia repository: ${toutesDepenses.length} dépenses');

    for (final d in toutesDepenses) {
      final date = d.dateReelle ?? d.datePrevue;
      debugPrint(
          '- ${d.libelle}: ${d.montant} DT | statut=${d.statut} | année=${date?.year}');
    }

    final depenses2026 = await _depenseRepo.getAll(annee: 2026);
    debugPrint('\nDépenses PAYEES en 2026: ${depenses2026.length}');
    for (final d in depenses2026) {
      if (d.statut == DepenseStatut.payee) {
        debugPrint('  ✅ ${d.libelle}: ${d.montant} DT');
      }
    }

    debugPrint('=== FIN DIAGNOSTIC ===');
  }

  Future<void> cloturerExercice({String? userId}) async {
    if (!peutCloturer) {
      _setError('Impossible de clôturer avant la fin de l\'année');
      return;
    }

    _setSaving(true);
    _clearError();

    try {
      final report =
      await _budgetRepo.cloturerExercice(_selectedYear, userId: userId);
      if (report != null) {
        _setSuccess(
            'Exercice $_selectedYear clôturé. ${report.type == ReportType.EXCEDENT ? 'Excédent' : 'Déficit'} de ${_formatMontant(report.montant)} reporté.');
      } else {
        _setSuccess('Aucun solde à reporter pour $_selectedYear.');
      }
      await loadBudget();
    } catch (e) {
      _setError('Erreur lors de la clôture: $e');
    } finally {
      _setSaving(false);
    }
  }

  // ==========================================================================
  // MÉTHODES PRIVÉES
  // ==========================================================================

  Future<void> _loadDepensesStats(String? residenceId) async {
    try {
      final depenses = await _depenseRepo.getAll(
        annee: _selectedYear,
        residenceId: residenceId,
      );

      double payees = 0;
      double engagees = 0;
      double prevues = 0;

      for (final d in depenses) {
        if (d.statut == DepenseStatut.annulee) continue;

        if (d.statut == DepenseStatut.payee) {
          payees += d.montant;
        } else if (d.statut == DepenseStatut.engagee) {
          engagees += d.montant;
        } else if (d.statut == DepenseStatut.prevue) {
          prevues += d.montant;
        }
      }

      _depensesPayees = payees;
      _depensesEngagees = engagees;
      _depensesPrevues = prevues;

      debugPrint(
          '💰 Dépenses chargées: payées=$payees, engagées=$engagees, prévues=$prevues');
    } catch (e) {
      debugPrint('❌ Erreur chargement dépenses: $e');
      _depensesPayees = 0;
      _depensesEngagees = 0;
      _depensesPrevues = 0;
    }
  }

  // ✅ CORRIGÉ: Utiliser debugPrint et corriger les références
  Future<void> auditComplet() async {
    debugPrint('\n========== AUDIT COMPLET ==========');

    final toutesDepenses = await _depenseRepo.getAll();
    debugPrint('1. TOTAL DÉPENSES: ${toutesDepenses.length}');
    for (final d in toutesDepenses) {
      debugPrint(
          '   - ${d.libelle}: ${d.montant} DT | ${d.statut} | ${d.dateReelle}');
    }

    final depenses2026Payees = toutesDepenses
        .where((d) =>
    d.statut == DepenseStatut.payee &&
        (d.dateReelle?.year == 2026 || d.datePrevue?.year == 2026))
        .toList();
    debugPrint('\n2. DÉPENSES PAYEES 2026: ${depenses2026Payees.length}');
    for (final d in depenses2026Payees) {
      debugPrint('   - ${d.libelle}: ${d.montant} DT');
    }

    final tousPaiements = await _paiementRepo.getAll();
    // ✅ CORRIGÉ: Utiliser p.montant et p.datePaiement
    final paiements2026Paid = tousPaiements
        .where((p) =>
    p.isPaid &&
        p.datePaiement.year == 2026)
        .toList();
    debugPrint('\n3. PAIEMENTS PAID 2026: ${paiements2026Paid.length}');
    for (final p in paiements2026Paid) {
      debugPrint('   - ${p.reference}: ${p.montant} DT');
    }

    final resume = await _budgetRepo.calculerResumeFinancier(2026);
    debugPrint('\n4. RÉSUMÉ FINANCIER 2026:');
    debugPrint('   Encaissé: ${resume.montantEncaisse} DT');
    debugPrint('   Dépenses PAYEES: ${resume.depensesReelles} DT');
    debugPrint('   Solde actuel: ${resume.soldeActuel} DT');
    debugPrint('   Excédent 2025: ${resume.excedentReporte} DT');
    debugPrint('   RESTE EN CAISSE: ${resume.soldeAvecReport} DT');

    debugPrint('========== FIN AUDIT ==========\n');
  }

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

  String _formatMontant(double value) {
    return '${value.toStringAsFixed(2)} DT';
  }

  String _statutToString(LigneStatut statut) {
    switch (statut) {
      case LigneStatut.prevu:
        return 'PREVU';
      case LigneStatut.engage:
        return 'ENGAGE';
      case LigneStatut.paye:
        return 'PAYE';
      case LigneStatut.annule:
        return 'ANNULE';
    }
  }
}