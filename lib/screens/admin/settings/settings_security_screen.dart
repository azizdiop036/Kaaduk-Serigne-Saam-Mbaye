import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/error_messages.dart';
import '../../../providers/auth_provider.dart';

class SettingsSecurityScreen extends ConsumerStatefulWidget {
  const SettingsSecurityScreen({super.key});

  @override
  ConsumerState<SettingsSecurityScreen> createState() =>
      _SettingsSecurityScreenState();
}

class _SettingsSecurityScreenState
    extends ConsumerState<SettingsSecurityScreen> {
  bool _enrollingMfa = false;
  String? _mfaQrUri;
  String? _mfaFactorId;
  String? _mfaError;
  final _mfaCodeController = TextEditingController();

  bool _loadingMfaStatus = true;
  Factor? _verifiedFactor;
  bool _disablingMfa = false;

  @override
  void initState() {
    super.initState();
    _refreshMfaStatus();
  }

  @override
  void dispose() {
    _mfaCodeController.dispose();
    super.dispose();
  }

  Future<void> _refreshMfaStatus() async {
    setState(() => _loadingMfaStatus = true);
    try {
      final factors = await Supabase.instance.client.auth.mfa.listFactors();
      final verified =
          factors.totp.where((f) => f.status == FactorStatus.verified);
      setState(() {
        _verifiedFactor = verified.isEmpty ? null : verified.first;
        _loadingMfaStatus = false;
      });
    } catch (_) {
      setState(() => _loadingMfaStatus = false);
    }
  }

  Future<void> _disableMfa() async {
    final factor = _verifiedFactor;
    if (factor == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Désactiver la 2FA ?'),
        content: const Text(
          'Vous ne serez plus invité à entrer un code de vérification à la connexion.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Désactiver'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      _disablingMfa = true;
      _mfaError = null;
    });
    try {
      await Supabase.instance.client.auth.mfa.unenroll(factor.id);
      await _refreshMfaStatus();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Double authentification désactivée.')),
        );
      }
    } catch (e) {
      setState(() => _mfaError = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _disablingMfa = false);
    }
  }

  Future<void> _startMfaEnrollment() async {
    setState(() {
      _enrollingMfa = true;
      _mfaError = null;
    });
    final auth = ref.read(authControllerProvider);
    try {
      // Removes unverified factors left by abandoned attempts, which would
      // make the new enrollment fail.
      final factors = await Supabase.instance.client.auth.mfa.listFactors();
      for (final factor in factors.totp) {
        if (factor.status == FactorStatus.unverified) {
          await Supabase.instance.client.auth.mfa.unenroll(factor.id);
        }
      }
      final response = await auth.enrollTotp();
      setState(() {
        _mfaFactorId = response.id;
        _mfaQrUri = response.totp?.qrCode;
      });
    } catch (e) {
      setState(() {
        _enrollingMfa = false;
        _mfaError = friendlyErrorMessage(e);
      });
    }
  }

  Future<void> _confirmMfaEnrollment() async {
    if (_mfaFactorId == null) return;
    setState(() => _mfaError = null);
    final auth = ref.read(authControllerProvider);
    try {
      await auth.verifyTotpEnrollment(
          _mfaFactorId!, _mfaCodeController.text.trim());
      if (mounted) {
        setState(() {
          _enrollingMfa = false;
          _mfaQrUri = null;
          _mfaFactorId = null;
        });
        await _refreshMfaStatus();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Double authentification activée.')),
          );
        }
      }
    } catch (e) {
      setState(() => _mfaError = friendlyErrorMessage(e));
    }
  }

  /// Extracts the SVG markup from the `data:image/svg+xml` URI returned by
  /// Supabase.
  String _svgFromDataUri(String dataUri) {
    final raw = dataUri.substring(dataUri.indexOf(',') + 1);
    try {
      return Uri.decodeComponent(raw);
    } on ArgumentError {
      return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Double authentification (2FA)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_mfaError != null) ...[
            Text(_mfaError!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 8),
          ],
          if (_loadingMfaStatus)
            const LinearProgressIndicator()
          else if (_verifiedFactor != null) ...[
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.verified_user, color: Colors.green),
              title: Text('2FA activée sur ce compte'),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.no_encryption_gmailerrorred_outlined),
              label: _disablingMfa
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Désactiver la 2FA'),
              style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
              onPressed: _disablingMfa ? null : _disableMfa,
            ),
          ] else if (!_enrollingMfa)
            FilledButton.icon(
              icon: const Icon(Icons.security),
              label: const Text('Activer la 2FA sur ce compte'),
              onPressed: _startMfaEnrollment,
            )
          else ...[
            if (_mfaQrUri != null) ...[
              const Text(
                  'Scannez ce QR code avec votre application d’authentification :'),
              const SizedBox(height: 8),
              Container(
                width: 220,
                height: 220,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SvgPicture.string(_svgFromDataUri(_mfaQrUri!)),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _mfaCodeController,
              decoration:
                  const InputDecoration(labelText: 'Code de vérification'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _confirmMfaEnrollment,
              child: const Text('Confirmer l’activation'),
            ),
          ],
        ],
      ),
    );
  }
}
