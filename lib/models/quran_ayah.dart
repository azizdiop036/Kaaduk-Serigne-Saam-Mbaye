import 'package:equatable/equatable.dart';

class QuranAyah extends Equatable {
  final int numberInSurah;
  final String arabicText;
  final String? frenchText;
  final String? audioUrl;

  /// Mushaf page the verse starts on, when the text comes with its own
  /// pagination (Warsh); null = Madinah Hafs pages.
  final int? page;

  /// Set when [audioUrl] is the whole surah's recording: where this verse
  /// starts and ends in it (Warsh, timings from mp3quran.net).
  final int? audioStartMs;
  final int? audioEndMs;

  const QuranAyah({
    required this.numberInSurah,
    required this.arabicText,
    this.frenchText,
    this.audioUrl,
    this.page,
    this.audioStartMs,
    this.audioEndMs,
  });

  @override
  List<Object?> get props => [
        numberInSurah,
        arabicText,
        frenchText,
        audioUrl,
        page,
        audioStartMs,
        audioEndMs
      ];
}
