class CacheService {
  CacheService._();

  static final CacheService instance = CacheService._();

  final Map<String, _CacheEntry<dynamic>> _cache =
      <String, _CacheEntry<dynamic>>{};

  void set<T>(String key, T value, {Duration? ttl}) {
    final expiresAt = ttl == null ? null : DateTime.now().add(ttl);
    _cache[key] = _CacheEntry<T>(value: value, expiresAt: expiresAt);
  }

  T? get<T>(String key) {
    final entry = _cache[key];
    if (entry == null) return null;

    if (entry.isExpired) {
      _cache.remove(key);
      return null;
    }

    final value = entry.value;
    if (value is T) return value;
    return null;
  }

  bool contains(String key) {
    final entry = _cache[key];
    if (entry == null) return false;
    if (entry.isExpired) {
      _cache.remove(key);
      return false;
    }
    return true;
  }

  void remove(String key) {
    _cache.remove(key);
  }

  void clear() {
    _cache.clear();
  }

  void clearExpired() {
    final keys = _cache.keys.toList(growable: false);
    for (final key in keys) {
      if (_cache[key]?.isExpired ?? false) {
        _cache.remove(key);
      }
    }
  }

  int get length {
    clearExpired();
    return _cache.length;
  }
}

class _CacheEntry<T> {
  final T value;
  final DateTime? expiresAt;

  const _CacheEntry({
    required this.value,
    required this.expiresAt,
  });

  bool get isExpired {
    if (expiresAt == null) return false;
    return DateTime.now().isAfter(expiresAt!);
  }
}
