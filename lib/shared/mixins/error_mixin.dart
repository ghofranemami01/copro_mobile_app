mixin ErrorMixin {
  String? _errorMessage;

  String? get errorMessage => _errorMessage;
  bool get hasError => _errorMessage != null && _errorMessage!.isNotEmpty;

  void setError(String? message) {
    _errorMessage = message;
  }

  void clearError() {
    _errorMessage = null;
  }
}
