import 'package:flutter/widgets.dart';

/// [padding] plus the system navigation bar's height at the bottom.
///
/// Needed for lists with explicit padding in the edge-to-edge layout, which
/// do not add system insets themselves. Returns [padding] unchanged inside
/// the bottom navigation shell.
EdgeInsets withBottomInset(BuildContext context, EdgeInsets padding) => padding
    .copyWith(bottom: padding.bottom + MediaQuery.paddingOf(context).bottom);
