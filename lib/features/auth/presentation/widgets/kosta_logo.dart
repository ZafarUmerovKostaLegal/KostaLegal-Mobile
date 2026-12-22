import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/constants/assets.dart';

class KostaLogo extends StatelessWidget {
  const KostaLogo({super.key, this.height = 72});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      AppAssets.logo,
      height: height,
      fit: BoxFit.contain,
    );
  }
}
