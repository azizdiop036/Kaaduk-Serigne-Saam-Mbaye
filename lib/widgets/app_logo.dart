import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/theme.dart';

/// Portrait of Serigne Saam Mbaye in a gold ring, shown in the Home header.
class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppTheme.accentOf(context),
      ),
      child: ClipOval(
        child: Image.asset(AppConstants.logoAsset, fit: BoxFit.cover),
      ),
    );
  }
}
