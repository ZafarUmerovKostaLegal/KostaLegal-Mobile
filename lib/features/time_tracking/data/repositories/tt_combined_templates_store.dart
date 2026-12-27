import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/tt_combined_invoice.dart';
import '../../domain/repositories/tt_combined_templates.dart';

class TtCombinedTemplatesStore implements TtCombinedTemplates {
  const TtCombinedTemplatesStore(this._prefs);

  static const _key = 'tt_combined_invoice_templates_v1';

  final SharedPreferences _prefs;

  @override
  List<CombinedTemplate> read() {
    final raw = _prefs.getString(_key);
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw);
      return [
        if (decoded is List)
          for (final item in decoded)
            if (item is Map) ?_parse(item),
      ];
    } on FormatException {
      return const [];
    }
  }

  static CombinedTemplate? _parse(Map<Object?, Object?> m) {
    final id = '${m['id'] ?? ''}';
    final name = '${m['name'] ?? ''}';
    if (id.isEmpty || name.isEmpty) return null;
    final projects = m['projectIds'];
    final split = m['splitPayers'];
    return CombinedTemplate(
      id: id,
      name: name,
      payerId: '${m['payerClientId'] ?? ''}',
      projectIds: [
        if (projects is List)
          for (final project in projects) '$project',
      ],
      allocation:
          CombinedAllocation.values.asNameMap()[m['allocation']] ??
          CombinedAllocation.hours,
      layout:
          CombinedLayout.values.asNameMap()[m['layout']] ??
          CombinedLayout.merged,
      feeTitle: '${m['feeTitle'] ?? ''}',
      split: [
        if (split is List)
          for (final payer in split)
            if (payer is Map)
              CombinedPayer(
                clientId: '${payer['clientId'] ?? ''}',
                percent: switch (payer['percent']) {
                  final num value => value.toDouble(),
                  _ => 0,
                },
              ),
      ],
    );
  }

  @override
  Future<void> write(List<CombinedTemplate> templates) async {
    await _prefs.setString(
      _key,
      jsonEncode([
        for (final t in templates)
          {
            'id': t.id,
            'name': t.name,
            'payerClientId': t.payerId,
            'projectIds': t.projectIds,
            'allocation': t.allocation.name,
            'layout': t.layout.name,
            'feeTitle': t.feeTitle,
            if (t.split.isNotEmpty)
              'splitPayers': [
                for (final p in t.split)
                  {'clientId': p.clientId, 'percent': p.percent},
              ],
          },
      ]),
    );
  }
}
