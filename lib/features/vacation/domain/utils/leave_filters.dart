import 'package:equatable/equatable.dart';

import '../entities/vacation_models.dart';
import 'vacation_logic.dart';
import 'vacation_staff.dart';

enum LeaveSort { submitted, start }

class LeaveFilters extends Equatable {
  const LeaveFilters({
    this.kind,
    this.partner,
    this.month,
    this.sort = LeaveSort.submitted,
  });

  final String? kind;
  final String? partner;
  final String? month;
  final LeaveSort sort;

  int get count =>
      [kind, partner, month].whereType<String>().length +
      (sort == LeaveSort.submitted ? 0 : 1);

  LeaveFilters copyWith({
    String? Function()? kind,
    String? Function()? partner,
    String? Function()? month,
    LeaveSort? sort,
  }) => LeaveFilters(
    kind: kind == null ? this.kind : kind(),
    partner: partner == null ? this.partner : partner(),
    month: month == null ? this.month : month(),
    sort: sort ?? this.sort,
  );

  @override
  List<Object?> get props => [kind, partner, month, sort];
}

String? leavePartnerKey(LeaveRequest request) =>
    request.partnerUserId?.toString() ?? request.partnerName?.toLowerCase();

List<String> leaveMonths(LeaveRequest request) {
  final from = vacationParseYmd(request.dateFrom);
  final last = request.dateTo.substring(0, 7);
  final out = <String>[];
  for (var step = 0; step < 24; step++) {
    final key = vacationYmd(
      DateTime(from.year, from.month + step),
    ).substring(0, 7);
    out.add(key);
    if (key.compareTo(last) >= 0) break;
  }
  return out;
}

String leaveMonthLabel(String key) {
  final [year, month] = key.split('-');
  return '${ruMonths[int.parse(month) - 1]} $year';
}

typedef LeaveFilterOptions = ({
  List<String> kinds,
  List<(String, String)> partners,
  List<String> months,
});

LeaveFilterOptions leaveFilterOptions(Iterable<LeaveRequest> requests) {
  final partners = <String, String>{};
  final months = <String>{};
  final kinds = <String>{};
  for (final request in requests) {
    if (leavePartnerKey(request) case final key?) {
      partners[key] = request.partnerName ?? '#$key';
    }
    months.addAll(leaveMonths(request));
    if (request.kind.isNotEmpty) kinds.add(request.kind);
  }
  return (
    kinds: kinds.toList(),
    partners: [
      for (final MapEntry(:key, :value) in partners.entries) (key, value),
    ]..sort((a, b) => compareNames(a.$2, b.$2)),
    months: months.toList()..sort((a, b) => b.compareTo(a)),
  );
}

List<LeaveRequest> filterLeaves(
  Iterable<LeaveRequest> requests,
  LeaveFilters filters,
) {
  final out = [
    for (final request in requests)
      if ((filters.kind == null || request.kind == filters.kind) &&
          (filters.partner == null ||
              leavePartnerKey(request) == filters.partner) &&
          (filters.month == null ||
              leaveMonths(request).contains(filters.month)))
        request,
  ];
  if (filters.sort == LeaveSort.start) {
    out.sort((a, b) {
      final byDate = a.dateFrom.compareTo(b.dateFrom);
      return byDate != 0 ? byDate : b.id.compareTo(a.id);
    });
  }
  return out;
}
