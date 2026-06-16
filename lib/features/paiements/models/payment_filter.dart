// lib/features/paiements/models/payment_filter.dart


import '../../../data/models/paiement_model.dart';

// lib/features/paiements/models/payment_filter.dart

class PaymentFilter {
  final String? searchQuery;
  final String? status;
  final String? appartementId;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? modePaiement;

  // ✅ AJOUTER 'const' devant le constructeur
  const PaymentFilter({
    this.searchQuery,
    this.status,
    this.appartementId,
    this.startDate,
    this.endDate,
    this.modePaiement,
  });

  PaymentFilter copyWith({
    String? searchQuery,
    String? status,
    String? appartementId,
    DateTime? startDate,
    DateTime? endDate,
    String? modePaiement,
  }) {
    return PaymentFilter(
      searchQuery: searchQuery ?? this.searchQuery,
      status: status ?? this.status,
      appartementId: appartementId ?? this.appartementId,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      modePaiement: modePaiement ?? this.modePaiement,
    );
  }

  bool matches(PaymentModel payment) {
    if (status != null) {
      if (status == 'paid' && !payment.isPaid) return false;
      if (status == 'partial' && !payment.isPartial) return false;
      if (status == 'pending' && !payment.isPending) return false;
    }

    if (searchQuery != null && searchQuery!.isNotEmpty) {
      final query = searchQuery!.toLowerCase();
      final matchesRef = payment.reference.toLowerCase().contains(query);
      final matchesNom = payment.coproprietaireNom.toLowerCase().contains(query);
      if (!matchesRef && !matchesNom) return false;
    }

    if (appartementId != null && payment.appartementId != appartementId) return false;

    if (startDate != null && payment.datePaiement.isBefore(startDate!)) return false;
    if (endDate != null && payment.datePaiement.isAfter(endDate!)) return false;

    if (modePaiement != null && payment.modePaiement != modePaiement) return false;

    return true;
  }

  bool get isFiltered =>
      (searchQuery != null && searchQuery!.isNotEmpty) ||
          appartementId != null ||
          startDate != null ||
          endDate != null ||
          modePaiement != null;
}