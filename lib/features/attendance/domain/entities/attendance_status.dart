enum AttendanceStatus {
  presentOnTime('present_on_time'),
  late('late'),
  absent('absent');

  const AttendanceStatus(this.apiValue);
  final String apiValue;

  static AttendanceStatus? fromApi(String? value) {
    if (value == null) return null;
    for (final s in AttendanceStatus.values) {
      if (s.apiValue == value) return s;
    }
    return null;
  }
}
