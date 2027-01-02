abstract final class TimesheetDescription {
  static const minNotesLength = 5;

  static bool notesAreValid(String notes) =>
      notes.trim().length >= minNotesLength;

  static ({String task, String notes}) parse(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return (task: '', notes: '');
    }
    final idx = raw.indexOf('\n');
    if (idx < 0) return (task: raw.trim(), notes: '');
    return (
      task: raw.substring(0, idx).trim(),
      notes: raw.substring(idx + 1).trim(),
    );
  }

  static String? build(String task, String notes) {
    final t = task.trim();
    final n = notes.trim();
    if (t.isEmpty && n.isEmpty) return null;
    if (t.isEmpty) return n;
    if (n.isEmpty) return t;
    return '$t\n$n';
  }
}
