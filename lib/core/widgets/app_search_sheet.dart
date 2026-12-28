import 'package:flutter/material.dart';

import '../text/keyboard_layout.dart';
import 'app_controls.dart';
import 'app_sheet.dart';

Future<T?> showAppSearchSheet<T>({
  required BuildContext context,
  required String title,
  required IconData icon,
  required String searchHint,
  required String emptyText,
  required List<T> Function(String query) search,
  required Widget Function(BuildContext context, T item, VoidCallback onTap)
  itemBuilder,
  String? subtitle,
}) => showAppSheet<T>(
  context: context,
  expand: true,
  builder: (_) => _SearchSheet<T>(
    title: title,
    subtitle: subtitle,
    icon: icon,
    searchHint: searchHint,
    emptyText: emptyText,
    search: search,
    itemBuilder: itemBuilder,
  ),
);

class _SearchSheet<T> extends StatefulWidget {
  const _SearchSheet({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.searchHint,
    required this.emptyText,
    required this.search,
    required this.itemBuilder,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final String searchHint;
  final String emptyText;
  final List<T> Function(String query) search;
  final Widget Function(BuildContext context, T item, VoidCallback onTap)
  itemBuilder;

  @override
  State<_SearchSheet<T>> createState() => _SearchSheetState<T>();
}

class _SearchSheetState<T> extends State<_SearchSheet<T>> {
  late List<T> _items = widget.search('');

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    scrollable: false,
    bodyPadding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
    header: AppSheetHeader(
      icon: widget.icon,
      title: widget.title,
      subtitle: widget.subtitle,
    ),
    body: Column(
      children: [
        TextField(
          onChanged: (query) =>
              setState(() => _items = searchAnyLayout(query, widget.search)),
          decoration: appInputDecoration(
            context,
            widget.searchHint,
            icon: Icons.search_rounded,
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _items.isEmpty
              ? Center(child: AppHint(widget.emptyText))
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 8),
                  itemCount: _items.length,
                  itemBuilder: (context, index) {
                    final item = _items[index];
                    return widget.itemBuilder(
                      context,
                      item,
                      () => Navigator.pop(context, item),
                    );
                  },
                ),
        ),
      ],
    ),
  );
}
