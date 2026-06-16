class AppStringUtils {
  static bool isNullOrBlank(String? value) {
    return value == null || value.trim().isEmpty;
  }

  static String capitalize(String? value) {
    if (isNullOrBlank(value)) return '';
    final text = value!.trim();
    return text[0].toUpperCase() + text.substring(1).toLowerCase();
  }

  static String titleCase(String? value) {
    if (isNullOrBlank(value)) return '';
    final words = value!.trim().split(RegExp(r'\s+'));
    return words.map(capitalize).join(' ');
  }

  static String truncate(String? value, int maxLength,
      {String suffix = '...'}) {
    if (isNullOrBlank(value)) return '';
    if (value!.length <= maxLength) return value;
    if (maxLength <= suffix.length) return value.substring(0, maxLength);
    return value.substring(0, maxLength - suffix.length) + suffix;
  }

  static String initials(String? value, {int maxLetters = 2}) {
    if (isNullOrBlank(value)) return '';
    final words = value!
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();

    if (words.isEmpty) return '';
    if (words.length == 1) {
      final firstWord = words.first;
      final length =
          firstWord.length < maxLetters ? firstWord.length : maxLetters;
      return firstWord.substring(0, length).toUpperCase();
    }

    return words
        .take(maxLetters)
        .map((word) => word.substring(0, 1).toUpperCase())
        .join();
  }

  static String removeDiacritics(String value) {
    return value
        .replaceAll('à', 'a')
        .replaceAll('á', 'a')
        .replaceAll('â', 'a')
        .replaceAll('ã', 'a')
        .replaceAll('ä', 'a')
        .replaceAll('å', 'a')
        .replaceAll('ç', 'c')
        .replaceAll('è', 'e')
        .replaceAll('é', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('ë', 'e')
        .replaceAll('ì', 'i')
        .replaceAll('í', 'i')
        .replaceAll('î', 'i')
        .replaceAll('ï', 'i')
        .replaceAll('ñ', 'n')
        .replaceAll('ò', 'o')
        .replaceAll('ó', 'o')
        .replaceAll('ô', 'o')
        .replaceAll('õ', 'o')
        .replaceAll('ö', 'o')
        .replaceAll('ù', 'u')
        .replaceAll('ú', 'u')
        .replaceAll('û', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('ý', 'y')
        .replaceAll('ÿ', 'y')
        .replaceAll('À', 'A')
        .replaceAll('Á', 'A')
        .replaceAll('Â', 'A')
        .replaceAll('Ã', 'A')
        .replaceAll('Ä', 'A')
        .replaceAll('Å', 'A')
        .replaceAll('Ç', 'C')
        .replaceAll('È', 'E')
        .replaceAll('É', 'E')
        .replaceAll('Ê', 'E')
        .replaceAll('Ë', 'E')
        .replaceAll('Ì', 'I')
        .replaceAll('Í', 'I')
        .replaceAll('Î', 'I')
        .replaceAll('Ï', 'I')
        .replaceAll('Ñ', 'N')
        .replaceAll('Ò', 'O')
        .replaceAll('Ó', 'O')
        .replaceAll('Ô', 'O')
        .replaceAll('Õ', 'O')
        .replaceAll('Ö', 'O')
        .replaceAll('Ù', 'U')
        .replaceAll('Ú', 'U')
        .replaceAll('Û', 'U')
        .replaceAll('Ü', 'U')
        .replaceAll('Ý', 'Y');
  }

  static String normalizeRoleName(String? role) {
    if (isNullOrBlank(role)) return '';
    final normalized = removeDiacritics(role!.toLowerCase().trim());
    return normalized
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAll('-', '')
        .replaceAll('_', '');
  }

  static String onlyDigits(String? value) {
    if (isNullOrBlank(value)) return '';
    return value!.replaceAll(RegExp(r'[^0-9]'), '');
  }

  static String normalizeWhitespace(String? value) {
    if (isNullOrBlank(value)) return '';
    return value!.replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
