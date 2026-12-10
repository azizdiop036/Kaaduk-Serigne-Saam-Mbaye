import 'package:equatable/equatable.dart';

class QuranLink extends Equatable {
  final String id;
  final int surah;
  final int ayah;
  final String? note;
  final String audioId;
  final DateTime createdAt;

  const QuranLink({
    required this.id,
    required this.surah,
    required this.ayah,
    this.note,
    required this.audioId,
    required this.createdAt,
  });

  factory QuranLink.fromMap(Map<String, dynamic> map) {
    return QuranLink(
      id: map['id'] as String,
      surah: (map['surah'] as num).toInt(),
      ayah: (map['ayah'] as num).toInt(),
      note: map['note'] as String?,
      audioId: map['audio_id'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  Map<String, dynamic> toInsertMap() => {
        'surah': surah,
        'ayah': ayah,
        'note': note,
        'audio_id': audioId,
      };

  @override
  List<Object?> get props => [id, surah, ayah, note, audioId, createdAt];
}
