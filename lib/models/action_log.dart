import 'package:equatable/equatable.dart';

class ActionLog extends Equatable {
  final String id;
  final String? adminId;
  final String action;
  final String targetType;
  final String? targetId;
  final String result;
  final DateTime createdAt;

  const ActionLog({
    required this.id,
    this.adminId,
    required this.action,
    required this.targetType,
    this.targetId,
    this.result = 'success',
    required this.createdAt,
  });

  factory ActionLog.fromMap(Map<String, dynamic> map) {
    return ActionLog(
      id: map['id'] as String,
      adminId: map['admin_id'] as String?,
      action: map['action'] as String,
      targetType: map['target_type'] as String,
      targetId: map['target_id'] as String?,
      result: map['result'] as String? ?? 'success',
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  @override
  List<Object?> get props =>
      [id, adminId, action, targetType, targetId, result, createdAt];
}
