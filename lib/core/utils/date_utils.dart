import 'package:intl/intl.dart';

class AppDateUtils {
  static String formatDate(
    DateTime? date, {
    String pattern = 'dd/MM/yyyy',
    String locale = 'fr',
  }) {
    if (date == null) return '-';
    return DateFormat(pattern, locale).format(date);
  }

  static String formatDateTime(
    DateTime? date, {
    String pattern = 'dd/MM/yyyy HH:mm',
    String locale = 'fr',
  }) {
    if (date == null) return '-';
    return DateFormat(pattern, locale).format(date);
  }

  static String formatMonthYear(
    DateTime? date, {
    String locale = 'fr',
  }) {
    if (date == null) return '-';
    return DateFormat('MMMM yyyy', locale).format(date);
  }

  static String monthLabel(int? month, {String locale = 'fr'}) {
    if (month == null || month < 1 || month > 12) return '-';
    final date = DateTime(2000, month, 1);
    final raw = DateFormat('MMMM', locale).format(date);
    return _capitalize(raw);
  }

  static String relativeTime(DateTime? date, {DateTime? now}) {
    if (date == null) return '-';

    final current = now ?? DateTime.now();
    final diff = current.difference(date);

    if (diff.inSeconds < 60) return 'A l\'instant';
    if (diff.inMinutes < 60) return 'Il y a ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'Il y a ${diff.inHours} h';
    if (diff.inDays < 7) return 'Il y a ${diff.inDays} j';

    return formatDate(date);
  }

  static bool isSameDay(DateTime? a, DateTime? b) {
    if (a == null || b == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static DateTime startOfDay(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  static DateTime endOfDay(DateTime date) {
    return DateTime(date.year, date.month, date.day, 23, 59, 59, 999);
  }

  static DateTime? parseFlexible(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final input = value.trim();

    final iso = DateTime.tryParse(input);
    if (iso != null) return iso;

    const patterns = ['dd/MM/yyyy', 'yyyy-MM-dd', 'dd-MM-yyyy'];
    for (final pattern in patterns) {
      try {
        return DateFormat(pattern).parseStrict(input);
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  static String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }
}
