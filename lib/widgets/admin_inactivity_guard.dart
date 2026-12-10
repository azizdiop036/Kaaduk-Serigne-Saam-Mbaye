import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/auth_provider.dart';

/// Signs the admin out after 10 minutes without touch, mouse or keyboard
/// activity.
class AdminInactivityGuard extends ConsumerStatefulWidget {
  final Widget child;
  const AdminInactivityGuard({super.key, required this.child});

  @override
  ConsumerState<AdminInactivityGuard> createState() =>
      _AdminInactivityGuardState();
}

class _AdminInactivityGuardState extends ConsumerState<AdminInactivityGuard> {
  static const _timeout = Duration(minutes: 10);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKeyEvent);
    _resetTimer();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKeyEvent);
    _timer?.cancel();
    super.dispose();
  }

  bool _onKeyEvent(KeyEvent event) {
    _resetTimer();
    return false;
  }

  void _resetTimer() {
    _timer?.cancel();
    _timer = Timer(_timeout, _onTimeout);
  }

  Future<void> _onTimeout() async {
    await ref.read(authControllerProvider).signOut();
    if (mounted) context.go('/admin/login');
  }

  void _handleActivity([PointerEvent? _]) => _resetTimer();

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _handleActivity,
      onPointerMove: _handleActivity,
      onPointerHover: _handleActivity,
      onPointerSignal: _handleActivity,
      child: widget.child,
    );
  }
}
