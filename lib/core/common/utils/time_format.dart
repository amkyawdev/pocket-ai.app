/// Formats milliseconds as hh:mm:ss or mm:ss.
class TimeFormat {
  TimeFormat._();

  static String clock(int ms) {
    final total = (ms < 0 ? 0 : ms) ~/ 1000;
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:'
          '${m.toString().padLeft(2, '0')}:'
          '${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  static String timecode(int ms) {
    final total = (ms < 0 ? 0 : ms) ~/ 1;
    final h = total ~/ 3_600_000;
    final m = (total % 3_600_000) ~/ 60_000;
    final s = (total % 60_000) ~/ 1000;
    final milli = total % 1000;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:'
        '${s.toString().padLeft(2, '0')}.${(milli ~/ 10).toString().padLeft(2, '0')}';
  }

  static String relative(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${time.day.toString().padLeft(2, '0')}/'
        '${time.month.toString().padLeft(2, '0')}/'
        '${time.year}';
  }
}
