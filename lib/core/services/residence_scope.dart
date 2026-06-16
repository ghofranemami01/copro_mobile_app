import 'dart:async';

class ResidenceScope {
  ResidenceScope._();

  static final ResidenceScope instance = ResidenceScope._();

  String? _currentResidenceId;
  final StreamController<String?> _controller =
      StreamController<String?>.broadcast();

  Stream<String?> get stream => _controller.stream;

  String? get currentResidenceId => _currentResidenceId;

  bool get hasScope =>
      _currentResidenceId != null && _currentResidenceId!.isNotEmpty;

  void setResidence(String? residenceId) {
    final sanitized = (residenceId == null || residenceId.trim().isEmpty)
        ? null
        : residenceId.trim();

    if (_currentResidenceId == sanitized) return;
    _currentResidenceId = sanitized;
    _controller.add(_currentResidenceId);
  }

  void clear() {
    if (_currentResidenceId == null) return;
    _currentResidenceId = null;
    _controller.add(null);
  }

  bool matches(String? residenceId) {
    if (!hasScope) return true;
    if (residenceId == null || residenceId.trim().isEmpty) return false;
    return residenceId.trim() == _currentResidenceId;
  }

  List<T> filterByResidence<T>(
    List<T> items,
    String? Function(T item) residenceIdSelector,
  ) {
    if (!hasScope) return items;
    return items.where((item) => matches(residenceIdSelector(item))).toList();
  }

  Future<R> withTemporaryScope<R>(
    String? residenceId,
    Future<R> Function() action,
  ) async {
    final previous = _currentResidenceId;
    setResidence(residenceId);
    try {
      return await action();
    } finally {
      setResidence(previous);
    }
  }

  void dispose() {
    _controller.close();
  }
}
