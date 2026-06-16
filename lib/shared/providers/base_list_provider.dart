import 'package:flutter/foundation.dart';
import 'package:meta/meta.dart';

/// Abstract base class for list-based providers.
/// 
/// Handles common state management patterns for paginated, filtered lists:
/// - Loading/saving/error states
/// - Search and filtering
/// - Pagination
/// - CRUD operations
/// 
/// Subclasses should:
/// 1. Inject their repository in constructor
/// 2. Override [loadItems] to fetch data from repository
/// 3. Override [_applyFilters] to implement feature-specific filtering
/// 4. Optionally override CRUD methods if custom logic needed
/// 
/// Example:
/// ```dart
/// class MyItemProvider extends BaseListProvider<MyItem> {
///   late MyItemRepository _repo;
///
///   MyItemProvider() {
///     _repo = MyItemRepository();
///   }
///
///   @override
///   Future<List<MyItem>> fetchItems() async => await _repo.getAll();
///
///   @override
///   List<MyItem> _applyFilters(List<MyItem> items) {
///     if (searchQuery.isNotEmpty) {
///       return items.where((item) => 
///         item.name.toLowerCase().contains(searchQuery.toLowerCase())
///       ).toList();
///     }
///     return items;
///   }
/// }
/// ```
abstract class BaseListProvider<T> extends ChangeNotifier {
  // Core state
  List<T> _items = [];
  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;
  String? _successMessage;

  // Search & Filter
  String _searchQuery = '';

  // Pagination
  int _currentPage = 1;
  int _pageSize = 10;

  // Getters - Core State
  List<T> get items => _items;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;
  String get searchQuery => _searchQuery;

  // Getters - Pagination
  int get currentPage => _currentPage;
  int get pageSize => _pageSize;
  int get totalPages =>
      _filteredItems.isEmpty ? 1 : ((_filteredItems.length - 1) ~/ _pageSize) + 1;
  int get totalItems => _filteredItems.length;

  // Computed getters
  List<T> get _filteredItems => _applyFilters(_items);

  List<T> get filteredItems => _filteredItems;

  List<T> get pagedItems {
    final start = (_currentPage - 1) * _pageSize;
    final end = start + _pageSize;
    return _filteredItems.length > start
        ? _filteredItems.sublist(
            start,
            end > _filteredItems.length ? _filteredItems.length : end,
          )
        : [];
  }

  /// Abstract method to fetch items from data source.
  /// Subclasses must implement to define their data fetching logic.
  Future<List<T>> fetchItems();

  /// Abstract method for applying feature-specific filters.
  /// Subclasses must implement to define their filtering logic.
  /// 
  /// [items] - List of items to filter
  /// Returns - Filtered list of items
  List<T> _applyFilters(List<T> items);

  // ==================== CORE METHODS ====================

  /// Load all items from data source with error handling.
  Future<void> loadItems() async {
    _setLoading(true);
    _clearError();
    _clearSuccess();

    try {
      _items = await fetchItems();
      _resetPagination();
      _setSuccess('Items loaded successfully');
      notifyListeners();
    } catch (e) {
      _setError('Failed to load items: ${e.toString()}');
      _items = [];
      notifyListeners();
    } finally {
      _setLoading(false);
    }
  }

  /// Reload items from data source.
  Future<void> reloadItems() => loadItems();

  /// Create a new item.
  /// Override in subclass if custom creation logic needed.
  Future<void> createItem(T item) async {
    _setSaving(true);
    _clearError();
    _clearSuccess();

    try {
      await onCreateItem(item);
      _setSuccess('Item created successfully');
      await loadItems();
      notifyListeners();
    } catch (e) {
      _setError('Failed to create item: ${e.toString()}');
      notifyListeners();
    } finally {
      _setSaving(false);
    }
  }

  /// Update an existing item.
  /// Override in subclass if custom update logic needed.
  Future<void> updateItem(String id, T item) async {
    _setSaving(true);
    _clearError();
    _clearSuccess();

    try {
      await onUpdateItem(id, item);
      _setSuccess('Item updated successfully');
      await loadItems();
      notifyListeners();
    } catch (e) {
      _setError('Failed to update item: ${e.toString()}');
      notifyListeners();
    } finally {
      _setSaving(false);
    }
  }

  /// Delete an existing item.
  /// Override in subclass if custom delete logic needed.
  Future<void> deleteItem(String id) async {
    _setSaving(true);
    _clearError();
    _clearSuccess();

    try {
      await onDeleteItem(id);
      _setSuccess('Item deleted successfully');
      await loadItems();
      notifyListeners();
    } catch (e) {
      _setError('Failed to delete item: ${e.toString()}');
      notifyListeners();
    } finally {
      _setSaving(false);
    }
  }

  // ==================== OVERRIDE HOOKS ====================

  /// Hook for custom create logic. Override in subclass.
  Future<void> onCreateItem(T item) async {
    // Override in subclass to implement custom logic
  }

  /// Hook for custom update logic. Override in subclass.
  Future<void> onUpdateItem(String id, T item) async {
    // Override in subclass to implement custom logic
  }

  /// Hook for custom delete logic. Override in subclass.
  Future<void> onDeleteItem(String id) async {
    // Override in subclass to implement custom logic
  }

  // ==================== SEARCH & FILTER ====================

  /// Set search query and reset to first page.
  void setSearchQuery(String query) {
    _searchQuery = query;
    _resetPagination();
    notifyListeners();
  }

  /// Clear search query.
  void clearSearchQuery() {
    _searchQuery = '';
    _resetPagination();
    notifyListeners();
  }

  /// Clear all filters (search, etc).
  void clearFilters() {
    _searchQuery = '';
    _resetPagination();
    notifyListeners();
  }

  // ==================== PAGINATION ====================

  /// Go to specific page.
  void setCurrentPage(int page) {
    if (page >= 1 && page <= totalPages) {
      _currentPage = page;
      notifyListeners();
    }
  }

  /// Go to next page.
  void nextPage() {
    if (_currentPage < totalPages) {
      setCurrentPage(_currentPage + 1);
    }
  }

  /// Go to previous page.
  void previousPage() {
    if (_currentPage > 1) {
      setCurrentPage(_currentPage - 1);
    }
  }

  /// Set page size for pagination.
  void setPageSize(int size) {
    if (size > 0) {
      _pageSize = size;
      _resetPagination();
      notifyListeners();
    }
  }

  /// Reset pagination to first page.
  void _resetPagination() {
    _currentPage = 1;
  }

  // ==================== STATE MANAGEMENT ====================

  /// Protected: Set loading state. Call from subclass to update loading state.
  /// Usage: `_setLoading(true);`
  void _setLoading(bool value) {
    _isLoading = value;
  }

  /// Protected: Set saving state. Call from subclass to update saving state.
  /// Usage: `_setSaving(true);`
  void _setSaving(bool value) {
    _isSaving = value;
  }

  /// Protected: Set error message. Call from subclass to set error.
  /// Usage: `_setError('Error message');`
  void _setError(String message) {
    _errorMessage = message;
    _successMessage = null;
  }

  /// Protected: Clear error message. Call from subclass.
  /// Usage: `_clearError();`
  void _clearError() {
    _errorMessage = null;
  }

  /// Protected: Set success message. Call from subclass.
  /// Usage: `_setSuccess('Success message');`
  void _setSuccess(String message) {
    _successMessage = message;
    _errorMessage = null;
  }

  /// Protected: Clear success message. Call from subclass.
  /// Usage: `_clearSuccess();`
  void _clearSuccess() {
    _successMessage = null;
  }

  /// Protected: Reset pagination to page 1. Call from subclass.
  /// Usage: `_resetPage();`
  // ignore: unused_element
  void _resetPage() {
    _currentPage = 1;
  }

  /// Protected: Notify listeners. Call from subclass after state changes.
  /// This is inherited from ChangeNotifier.
  @override
  void notifyListeners() => super.notifyListeners();

  /// Protected: Access to items list for modification by subclass.
  /// Usage in subclass: `_items = newList;`
  @protected
  // ignore: unused_element
  List<T> get _protectedItems => _items;

  /// Protected: Set items directly. Use from subclass only.
  /// Usage: `_protectedItems = newList;`
  @protected
  // ignore: unused_element
  set _protectedItems(List<T> value) {
    _items = value;
  }

  /// Dismiss error message.
  void dismissError() {
    _clearError();
    notifyListeners();
  }

  /// Dismiss success message.
  void dismissSuccess() {
    _clearSuccess();
    notifyListeners();
  }

  // ==================== UTILITY ====================

  /// Check if list is empty.
  bool get isEmpty => _items.isEmpty;

  /// Check if list is not empty.
  bool get isNotEmpty => _items.isNotEmpty;

  /// Get total count of items (unfiltered).
  int get totalCount => _items.length;

  /// Get filtered count of items.
  int get filteredCount => _filteredItems.length;

  /// Find item by predicate.
  T? findItem(bool Function(T) predicate) {
    try {
      return _items.firstWhere(predicate);
    } catch (e) {
      return null;
    }
  }

  /// Check if item exists by predicate.
  bool existsItem(bool Function(T) predicate) {
    return _items.any(predicate);
  }
}
