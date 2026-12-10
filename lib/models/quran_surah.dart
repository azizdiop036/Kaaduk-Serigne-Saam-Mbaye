import 'package:equatable/equatable.dart';

class QuranSurah extends Equatable {
  final int number;
  final String name;
  final String englishName;
  final String englishNameTranslation;
  final int numberOfAyahs;

  const QuranSurah({
    required this.number,
    required this.name,
    required this.englishName,
    required this.englishNameTranslation,
    required this.numberOfAyahs,
  });

  @override
  List<Object?> get props =>
      [number, name, englishName, englishNameTranslation, numberOfAyahs];
}
