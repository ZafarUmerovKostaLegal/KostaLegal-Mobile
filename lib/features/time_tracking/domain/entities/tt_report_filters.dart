import 'package:equatable/equatable.dart';

import '../tt_report_period.dart';
import 'tt_partner_confirmation.dart';
import 'tt_report_models.dart';

class TtReportFilters extends Equatable {
  const TtReportFilters({
    required this.anchor,
    this.section = TtReportSection.build,
    this.partnerScope = TtPartnerScope.all,
    this.type = TtReportType.time,
    this.groupBy = TtReportGroupBy.projects,
    this.granularity = TtPeriodGranularity.month,
    this.customFrom = '',
    this.customTo = '',
    this.userIds = const [],
    this.onlyMyProjects = false,
    this.includeFixedFee = true,
  });

  factory TtReportFilters.fromJson(
    Map<String, Object?> json, {
    required DateTime today,
  }) {
    final type = _byName(TtReportType.values, json['type'], TtReportType.time);
    final group = _byName<TtReportGroupBy?>(
      type.groups,
      json['groupBy'],
      type.defaultGroup,
    );
    final from = ttParseIsoDate('${json['from'] ?? ''}');
    final to = ttParseIsoDate('${json['to'] ?? ''}');
    final custom = from != null && to != null && !to.isBefore(from);
    return TtReportFilters(
      section: _byName(
        TtReportSection.values,
        json['section'],
        TtReportSection.build,
      ),
      partnerScope: _byName(
        TtPartnerScope.values,
        json['partnerScope'],
        TtPartnerScope.all,
      ),
      type: type,
      groupBy: group,
      granularity: _byName(
        TtPeriodGranularity.values,
        json['granularity'],
        TtPeriodGranularity.month,
      ),
      anchor: ttParseIsoDate('${json['anchor'] ?? ''}') ?? today,
      customFrom: custom ? ttIsoDate(from) : '',
      customTo: custom ? ttIsoDate(to) : '',
      userIds: [
        if (json['userIds'] case final List<Object?> ids)
          for (final id in ids)
            if (id is int) id,
      ],
      onlyMyProjects: json['onlyMyProjects'] == true,
      includeFixedFee: json['includeFixedFee'] != false,
    );
  }

  final TtReportSection section;
  final TtPartnerScope partnerScope;
  final TtReportType type;
  final TtReportGroupBy? groupBy;
  final TtPeriodGranularity granularity;
  final DateTime anchor;
  final String customFrom;
  final String customTo;
  final List<int> userIds;
  final bool onlyMyProjects;
  final bool includeFixedFee;

  bool get isCustom =>
      !section.isPartnerScoped && customFrom.isNotEmpty && customTo.isNotEmpty;

  ({String dateFrom, String dateTo}) get range => isCustom
      ? (dateFrom: customFrom, dateTo: customTo)
      : ttPeriodToDates(anchor, granularity);

  bool get confirmedOnly =>
      section.isPartnerScoped && partnerScope == TtPartnerScope.confirmed;

  bool isCurrentPeriod(DateTime today) =>
      !isCustom && range == ttPeriodToDates(today, granularity);

  TtReportQuery query({List<String> projectIds = const []}) => TtReportQuery(
    type: type,
    dateFrom: range.dateFrom,
    dateTo: range.dateTo,
    groupBy: groupBy,
    userIds: userIds,
    projectIds: projectIds,
    includeFixedFee: type != TtReportType.time || includeFixedFee,
    partnerConfirmedOnly: confirmedOnly,
  );

  TtReportFilters withSection(TtReportSection next, DateTime today) =>
      next.isPartnerScoped
      ? copyWith(
          section: next,
          granularity: next == TtReportSection.weekly
              ? TtPeriodGranularity.week
              : TtPeriodGranularity.month,
          anchor: today,
          customFrom: '',
          customTo: '',
        )
      : copyWith(section: next);

  TtReportFilters withType(TtReportType next) => TtReportFilters(
    anchor: anchor,
    section: section,
    partnerScope: partnerScope,
    type: next,
    groupBy: next.defaultGroup,
    granularity: granularity,
    customFrom: customFrom,
    customTo: customTo,
    userIds: userIds,
    onlyMyProjects: onlyMyProjects,
    includeFixedFee: includeFixedFee,
  );

  TtReportFilters shifted(int delta) =>
      copyWith(anchor: ttShiftPeriod(anchor, granularity, delta));

  TtReportFilters copyWith({
    TtReportSection? section,
    TtPartnerScope? partnerScope,
    TtReportGroupBy? groupBy,
    TtPeriodGranularity? granularity,
    DateTime? anchor,
    String? customFrom,
    String? customTo,
    List<int>? userIds,
    bool? onlyMyProjects,
    bool? includeFixedFee,
  }) => TtReportFilters(
    section: section ?? this.section,
    partnerScope: partnerScope ?? this.partnerScope,
    type: type,
    groupBy: groupBy ?? this.groupBy,
    granularity: granularity ?? this.granularity,
    anchor: anchor ?? this.anchor,
    customFrom: customFrom ?? this.customFrom,
    customTo: customTo ?? this.customTo,
    userIds: userIds ?? this.userIds,
    onlyMyProjects: onlyMyProjects ?? this.onlyMyProjects,
    includeFixedFee: includeFixedFee ?? this.includeFixedFee,
  );

  Map<String, Object?> toJson() => {
    'section': section.name,
    'partnerScope': partnerScope.name,
    'type': type.name,
    'groupBy': groupBy?.name,
    'granularity': granularity.name,
    'anchor': ttIsoDate(anchor),
    'from': customFrom,
    'to': customTo,
    'userIds': userIds,
    'onlyMyProjects': onlyMyProjects,
    'includeFixedFee': includeFixedFee,
  };

  static T _byName<T>(List<T> values, Object? raw, T fallback) {
    for (final value in values) {
      if (value is Enum && value.name == raw) return value;
    }
    return fallback;
  }

  @override
  List<Object?> get props => [
    section,
    partnerScope,
    type,
    groupBy,
    granularity,
    ttIsoDate(anchor),
    customFrom,
    customTo,
    userIds,
    onlyMyProjects,
    includeFixedFee,
  ];
}

class TtReportPreviewArgs {
  const TtReportPreviewArgs({
    required this.filters,
    this.projectIds = const [],
    this.projectId = '',
    this.projectName = '',
    this.clientId = '',
    this.clientName = '',
    this.confirmation,
  });

  factory TtReportPreviewArgs.ofConfirmation(TtPartnerConfirmation item) =>
      TtReportPreviewArgs(
        filters: TtReportFilters(
          anchor: ttParseIsoDate(item.dateFrom) ?? DateTime(2000),
          customFrom: item.dateFrom,
          customTo: item.dateTo,
        ),
        projectId: item.projectId,
        projectName: item.displayTitle,
        clientName: item.clientName,
        confirmation: item,
      );

  final TtReportFilters filters;
  final List<String> projectIds;
  final String projectId;
  final String projectName;
  final String clientId;
  final String clientName;
  final TtPartnerConfirmation? confirmation;

  bool get periodLocked => confirmation != null;
  bool get readOnly => confirmation?.isFullyConfirmed ?? false;
}
