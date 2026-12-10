import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/services/supabase_service.dart';
import '../models/admin_profile.dart';

final authStateProvider = StreamProvider<AuthState>((ref) {
  return SupabaseService.client.auth.onAuthStateChange;
});

/// The signed-in admin's profile+role, or null if not signed in / not an admin.
final currentAdminProvider = FutureProvider<AdminProfile?>((ref) async {
  ref.watch(authStateProvider);
  final user = SupabaseService.client.auth.currentUser;
  if (user == null) return null;
  return SupabaseService.fetchAdminProfile(user.id);
});

class AuthController {
  Future<AuthResponse> signIn(String email, String password,
      {String? captchaToken}) {
    return SupabaseService.client.auth.signInWithPassword(
      email: email,
      password: password,
      captchaToken: captchaToken,
    );
  }

  Future<void> signOut() => SupabaseService.client.auth.signOut();

  /// Starts TOTP enrollment for the current user and returns the factor id
  /// and the otpauth URI for the QR code.
  ///
  /// The friendly name must be unique per user, hence the timestamp.
  Future<AuthMFAEnrollResponse> enrollTotp() {
    return SupabaseService.client.auth.mfa.enroll(
      factorType: FactorType.totp,
      friendlyName: 'totp-${DateTime.now().millisecondsSinceEpoch}',
    );
  }

  Future<void> verifyTotpEnrollment(String factorId, String code) async {
    final challenge =
        await SupabaseService.client.auth.mfa.challenge(factorId: factorId);
    await SupabaseService.client.auth.mfa.verify(
      factorId: factorId,
      challengeId: challenge.id,
      code: code,
    );
  }

  Future<void> verifyTotpChallenge(
    String factorId,
    String challengeId,
    String code,
  ) {
    return SupabaseService.client.auth.mfa.verify(
      factorId: factorId,
      challengeId: challengeId,
      code: code,
    );
  }
}

final authControllerProvider = Provider((ref) => AuthController());
