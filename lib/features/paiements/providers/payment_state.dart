import '../../../data/models/paiement_model.dart';
import '../models/payment_filter.dart';

class PaymentState {
  final bool isLoading;
  final bool isRefreshing;
  final String? error;
  final List<AppartementWithDebt> appartements;
  final List<PaymentModel> payments;
  final PaymentFilter filter;
  final Map<String, double> totals;
  final double globalTotalPaye;
  final double globalTotalDu;

  // ✅ Nouveaux champs pour les statistiques des chèques
  final int chequeCount;
  final double chequeTotal;
  final Map<String, int> bankStats;

  const PaymentState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.error,
    this.appartements = const [],
    this.payments = const [],
    this.filter = const PaymentFilter(),
    this.totals = const {},
    this.globalTotalPaye = 0,
    this.globalTotalDu = 0,
    this.chequeCount = 0,
    this.chequeTotal = 0,
    this.bankStats = const {},
  });

  PaymentState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    String? error,
    List<AppartementWithDebt>? appartements,
    List<PaymentModel>? payments,
    PaymentFilter? filter,
    Map<String, double>? totals,
    double? globalTotalPaye,
    double? globalTotalDu,
    int? chequeCount,
    double? chequeTotal,
    Map<String, int>? bankStats,
  }) {
    return PaymentState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      error: error ?? this.error,
      appartements: appartements ?? this.appartements,
      payments: payments ?? this.payments,
      filter: filter ?? this.filter,
      totals: totals ?? this.totals,
      globalTotalPaye: globalTotalPaye ?? this.globalTotalPaye,
      globalTotalDu: globalTotalDu ?? this.globalTotalDu,
      chequeCount: chequeCount ?? this.chequeCount,
      chequeTotal: chequeTotal ?? this.chequeTotal,
      bankStats: bankStats ?? this.bankStats,
    );
  }

  List<AppartementWithDebt> get filteredAppartements {
    if (filter.searchQuery == null || filter.searchQuery!.isEmpty) {
      return appartements;
    }
    final query = filter.searchQuery!.toLowerCase();
    return appartements.where((apt) {
      return apt.numero.toLowerCase().contains(query) ||
          apt.coproprietaireNom.toLowerCase().contains(query);
    }).toList();
  }

  List<PaymentModel> get filteredPayments {
    return payments.where((p) => filter.matches(p)).toList();
  }

  // ✅ Getters pour les statistiques des chèques
  int get totalChequeCount => chequeCount;
  double get totalChequeAmount => chequeTotal;

  String getTopBank() {
    if (bankStats.isEmpty) return 'Aucune';
    return bankStats.entries.reduce((a, b) => a.value > b.value ? a : b).key;
  }

  double getChequePercentage() {
    if (payments.isEmpty) return 0;
    return (chequeCount / payments.length) * 100;
  }
}