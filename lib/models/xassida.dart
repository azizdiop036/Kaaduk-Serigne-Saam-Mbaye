import 'package:equatable/equatable.dart';

class Xassida extends Equatable {
  final String id;
  final String title;
  final String pdfUrl;
  final DateTime createdAt;

  const Xassida({
    required this.id,
    required this.title,
    required this.pdfUrl,
    required this.createdAt,
  });

  factory Xassida.fromMap(Map<String, dynamic> map) {
    return Xassida(
      id: map['id'] as String,
      title: map['title'] as String,
      pdfUrl: map['pdf_url'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  Map<String, dynamic> toInsertMap() => {
        'title': title,
        'pdf_url': pdfUrl,
      };

  @override
  List<Object?> get props => [id, title, pdfUrl, createdAt];
}
