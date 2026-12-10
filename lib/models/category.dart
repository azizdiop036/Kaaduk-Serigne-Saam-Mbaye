import 'package:equatable/equatable.dart';

class Category extends Equatable {
  final String id;
  final String name;
  final String slug;
  final String? description;

  const Category({
    required this.id,
    required this.name,
    required this.slug,
    this.description,
  });

  factory Category.fromMap(Map<String, dynamic> map) {
    return Category(
      id: map['id'] as String,
      name: map['name'] as String,
      slug: map['slug'] as String,
      description: map['description'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'slug': slug,
        'description': description,
      };

  @override
  List<Object?> get props => [id, name, slug, description];
}
