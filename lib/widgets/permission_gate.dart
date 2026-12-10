import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/admin_profile.dart';
import '../providers/auth_provider.dart';

/// Hides [child] unless [allow] accepts the admin's profile. UI only:
/// access is enforced by RLS on the server.
class PermissionGate extends ConsumerWidget {
  final bool Function(AdminProfile admin) allow;
  final Widget child;
  final Widget? fallback;

  const PermissionGate({
    super.key,
    required this.allow,
    required this.child,
    this.fallback,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adminAsync = ref.watch(currentAdminProvider);
    return adminAsync.when(
      data: (admin) {
        if (admin != null && allow(admin)) return child;
        return fallback ?? const SizedBox.shrink();
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => fallback ?? const SizedBox.shrink(),
    );
  }
}
