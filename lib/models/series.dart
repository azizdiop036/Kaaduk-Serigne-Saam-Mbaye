import 'package:equatable/equatable.dart';

class AudioSeries extends Equatable {
  final String id;
  final String name;
  final String? categoryId;
  final String? description;

  const AudioSeries({
    required this.id,
    required this.name,
    this.categoryId,
    this.description,
  });

  factory AudioSeries.fromMap(Map<String, dynamic> map) {
    return AudioSeries(
      id: map['id'] as String,
      name: map['name'] as String,
      categoryId: map['category_id'] as String?,
      description: map['description'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'category_id': categoryId,
        'description': description,
      };

  @override
  List<Object?> get props => [id, name, categoryId, description];
}
