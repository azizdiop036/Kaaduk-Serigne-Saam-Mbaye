import 'package:equatable/equatable.dart';

class AdminProfile extends Equatable {
  final String id;
  final String displayName;
  final String role;
  final bool active;

  const AdminProfile({
    required this.id,
    required this.displayName,
    required this.role,
    this.active = true,
  });

  factory AdminProfile.fromMap(Map<String, dynamic> map) {
    return AdminProfile(
      id: map['id'] as String,
      displayName: map['display_name'] as String,
      role: map['role'] as String,
      active: map['active'] as bool? ?? true,
    );
  }

  bool get isPrincipal => role == 'principal';
  bool get canManageAudio => role == 'principal' || role == 'admin_audio';
  bool get canManageTranscription =>
      role == 'principal' || role == 'admin_transcription';
  bool get canHardDelete => isPrincipal;
  bool get canManageAdmins => isPrincipal;
  bool get canManageSettings => isPrincipal;
  bool get canViewLogs => isPrincipal;

  @override
  List<Object?> get props => [id, displayName, role, active];
}
