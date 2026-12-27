import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/widgets/app_icon.dart';

class InfoMailLink extends StatelessWidget {
  const InfoMailLink({
    super.key,
    required this.email,
    required this.color,
    this.launch = launchUrl,
  });

  final String email;
  final Color color;
  final Future<bool> Function(Uri) launch;

  Future<void> _open(BuildContext context) async {
    try {
      if (await launch(Uri(scheme: 'mailto', path: email))) return;
    } on PlatformException {
    } on MissingPluginException {}
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(email)));
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => _open(context),
    icon: const AppIcon(Icons.mail_outline_rounded, size: 18),
    label: Text(email),
    style: TextButton.styleFrom(
      foregroundColor: color,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
    ),
  );
}
