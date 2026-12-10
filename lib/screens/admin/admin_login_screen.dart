import 'dart:async';

import 'package:cloudflare_turnstile/cloudflare_turnstile.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants.dart';
import '../../core/services/local_store.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_logo.dart';

/// Failed attempts before a lockout, which doubles each time (1, 2, 4...
/// minutes, up to 30).
const int _maxAttemptsBeforeLockout = 5;
const Duration _baseLockoutDuration = Duration(minutes: 1);
const Duration _maxLockoutDuration = Duration(minutes: 30);

/// Web only: the mobile entry point already requires the device, and the
/// widget's domain allowlist does not apply to native apps.
const String _turnstileSiteKey = '0x4AAAAAAEpitXDdPeij16HB';

class AdminLoginScreen extends ConsumerStatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  ConsumerState<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends ConsumerState<AdminLoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _totpController = TextEditingController();

  bool _loading = false;
  String? _error;

  // Set when the sign-in succeeded but the account requires an MFA challenge.
  String? _pendingFactorId;
  String? _pendingChallengeId;

  DateTime? _lockedUntil;
  Timer? _lockoutTicker;

  String? _captchaToken;
  final _turnstileController = TurnstileController();

  @override
  void initState() {
    super.initState();
    _lockedUntil = LocalStore.adminLoginLockoutUntil();
    if (_lockedUntil != null) _startLockoutTicker();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _totpController.dispose();
    _lockoutTicker?.cancel();
    _turnstileController.dispose();
    super.dispose();
  }

  void _startLockoutTicker() {
    _lockoutTicker?.cancel();
    _lockoutTicker = Timer.periodic(const Duration(seconds: 1), (timer) {
      final until = _lockedUntil;
      if (until == null || !DateTime.now().isBefore(until)) {
        timer.cancel();
        setState(() => _lockedUntil = null);
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _registerFailedAttempt() async {
    final failCount = LocalStore.adminLoginFailCount() + 1;
    if (failCount >= _maxAttemptsBeforeLockout) {
      final level = LocalStore.adminLoginLockoutLevel();
      final duration = _baseLockoutDuration * (1 << level);
      final capped =
          duration > _maxLockoutDuration ? _maxLockoutDuration : duration;
      final until = DateTime.now().add(capped);
      await LocalStore.setAdminLoginLockoutUntil(until);
      await LocalStore.setAdminLoginLockoutLevel(level + 1);
      await LocalStore.setAdminLoginFailCount(0);
      setState(() => _lockedUntil = until);
      _startLockoutTicker();
    } else {
      await LocalStore.setAdminLoginFailCount(failCount);
    }
  }

  String _formatRemaining(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return minutes > 0 ? '$minutes min $seconds s' : '$seconds s';
  }

  bool get _isLockedOut =>
      _lockedUntil != null && DateTime.now().isBefore(_lockedUntil!);

  bool get _needsCaptcha => kIsWeb;

  Future<void> _signIn() async {
    if (_isLockedOut) return;
    if (_needsCaptcha && _captchaToken == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final auth = ref.read(authControllerProvider);
    try {
      await auth.signIn(
        _emailController.text.trim(),
        _passwordController.text,
        captchaToken: _captchaToken,
      );
      await LocalStore.clearAdminLoginThrottle();

      final factors = await Supabase.instance.client.auth.mfa.listFactors();
      final totpFactor =
          factors.totp.where((f) => f.status == FactorStatus.verified);
      if (totpFactor.isNotEmpty) {
        final factorId = totpFactor.first.id;
        final challenge = await Supabase.instance.client.auth.mfa
            .challenge(factorId: factorId);
        setState(() {
          _pendingFactorId = factorId;
          _pendingChallengeId = challenge.id;
        });
      } else if (mounted) {
        context.go('/admin');
      }
    } on AuthException catch (e) {
      await _registerFailedAttempt();
      setState(() => _error = e.message);
      _captchaToken = null;
      _turnstileController.refreshToken();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyTotp() async {
    if (_pendingFactorId == null || _pendingChallengeId == null) return;
    if (_isLockedOut) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = ref.read(authControllerProvider);
      await auth.verifyTotpChallenge(
        _pendingFactorId!,
        _pendingChallengeId!,
        _totpController.text.trim(),
      );
      await LocalStore.clearAdminLoginThrottle();
      if (mounted) context.go('/admin');
    } on AuthException catch (e) {
      await _registerFailedAttempt();
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? AppTheme.darkBackground : AppTheme.background,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: isDark ? AppTheme.darkSurface : Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.06),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: _pendingFactorId != null
                  ? _buildTotpForm()
                  : _buildLoginForm(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoginForm() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppLogo(size: 64),
        const SizedBox(height: 16),
        const Text(
          AppConstants.appName,
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        const SizedBox(height: 4),
        Text(
          'Administration',
          textAlign: TextAlign.center,
          style: TextStyle(
              color: AppTheme.accentOf(context),
              fontWeight: FontWeight.w600,
              fontSize: 13),
        ),
        const SizedBox(height: 28),
        TextField(
          controller: _emailController,
          decoration: const InputDecoration(
            labelText: 'Email',
            prefixIcon: Icon(Icons.email_outlined),
          ),
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _passwordController,
          enabled: !_isLockedOut,
          decoration: const InputDecoration(
            labelText: 'Mot de passe',
            prefixIcon: Icon(Icons.lock_outline),
          ),
          obscureText: true,
          onSubmitted: (_) => _loading || _isLockedOut ? null : _signIn(),
        ),
        if (_needsCaptcha && !_isLockedOut) ...[
          const SizedBox(height: 16),
          CloudflareTurnstile(
            siteKey: _turnstileSiteKey,
            baseUrl: 'https://kaaduk-admin.pages.dev',
            controller: _turnstileController,
            options: TurnstileOptions(size: TurnstileSize.normal),
            onTokenReceived: (token) => setState(() => _captchaToken = token),
            onTokenExpired: () => setState(() => _captchaToken = null),
          ),
        ],
        const SizedBox(height: 20),
        if (_isLockedOut) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.lock_clock, color: Colors.red, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Trop de tentatives échouées. Réessayez dans '
                    '${_formatRemaining(_lockedUntil!.difference(DateTime.now()))}.',
                    style: const TextStyle(color: Colors.red, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ] else if (_error != null) ...[
          Text(_error!,
              style: const TextStyle(color: Colors.red),
              textAlign: TextAlign.center),
          const SizedBox(height: 12),
        ],
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _loading ||
                    _isLockedOut ||
                    (_needsCaptcha && _captchaToken == null)
                ? null
                : _signIn,
            child: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Text('Se connecter'),
          ),
        ),
      ],
    );
  }

  Widget _buildTotpForm() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppLogo(size: 64),
        const SizedBox(height: 16),
        const Icon(Icons.security, size: 32, color: AppTheme.primary),
        const SizedBox(height: 12),
        const Text(
          'Entrez le code de votre application d’authentification (2FA).',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _totpController,
          enabled: !_isLockedOut,
          textAlign: TextAlign.center,
          decoration: const InputDecoration(labelText: 'Code à 6 chiffres'),
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 20),
        if (_isLockedOut) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.lock_clock, color: Colors.red, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Trop de tentatives échouées. Réessayez dans '
                    '${_formatRemaining(_lockedUntil!.difference(DateTime.now()))}.',
                    style: const TextStyle(color: Colors.red, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ] else if (_error != null) ...[
          Text(_error!,
              style: const TextStyle(color: Colors.red),
              textAlign: TextAlign.center),
          const SizedBox(height: 12),
        ],
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _loading || _isLockedOut ? null : _verifyTotp,
            child: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Text('Vérifier'),
          ),
        ),
      ],
    );
  }
}
