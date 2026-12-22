import 'package:flutter/material.dart';

class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.initials,
    required this.hue,
    this.picture,
    this.size = 42,
  });

  final String initials;
  final double hue;
  final String? picture;
  final double size;

  @override
  Widget build(BuildContext context) {
    final url = picture ?? '';
    final text = Center(
      child: Text(
        initials,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: size * (initials.length > 2 ? 0.28 : 0.35),
          height: 1,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
    return ExcludeSemantics(
      child: ClipOval(
        child: ColoredBox(
          color: HSLColor.fromAHSL(1, hue, 0.3, 0.45).toColor(),
          child: SizedBox.square(
            dimension: size,
            child: url.startsWith('https://')
                ? Image.network(
                    url,
                    fit: BoxFit.cover,
                    cacheWidth: (size * 3).round(),
                    errorBuilder: (_, _, _) => text,
                    frameBuilder: (_, child, frame, _) =>
                        frame == null ? text : child,
                  )
                : text,
          ),
        ),
      ),
    );
  }
}
