import 'dart:convert';

import 'package:equatable/equatable.dart';

/// A biography chapter ("série"), unrelated to the audio `series` table.
/// All chapters are stored in order as JSON in the `biography_series`
/// setting.
class BiographySeries extends Equatable {
  final String title;
  final String text;

  const BiographySeries({required this.title, required this.text});

  BiographySeries copyWith({String? title, String? text}) =>
      BiographySeries(title: title ?? this.title, text: text ?? this.text);

  Map<String, dynamic> toMap() => {'title': title, 'text': text};

  /// Returns an empty list when the value is missing or malformed.
  static List<BiographySeries> decodeList(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((m) => BiographySeries(
                title: (m['title'] as String? ?? '').trim(),
                text: (m['text'] as String? ?? '').trim(),
              ))
          .where((s) => s.title.isNotEmpty || s.text.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static String encodeList(List<BiographySeries> series) =>
      jsonEncode(series.map((s) => s.toMap()).toList());

  @override
  List<Object?> get props => [title, text];
}
