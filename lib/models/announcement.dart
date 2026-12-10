import 'package:equatable/equatable.dart';

class Announcement extends Equatable {
  final String id;
  final String title;
  final String description;
  final String? imageUrl;
  final String? linkUrl;
  final String linkLabel;
  final bool isActive;
  final int sortOrder;
  final DateTime createdAt;

  const Announcement({
    required this.id,
    required this.title,
    required this.description,
    this.imageUrl,
    this.linkUrl,
    this.linkLabel = 'En savoir plus',
    this.isActive = true,
    this.sortOrder = 0,
    required this.createdAt,
  });

  factory Announcement.fromMap(Map<String, dynamic> map) {
    return Announcement(
      id: map['id'] as String,
      title: map['title'] as String,
      description: map['description'] as String,
      imageUrl: map['image_url'] as String?,
      linkUrl: map['link_url'] as String?,
      linkLabel: (map['link_label'] as String?) ?? 'En savoir plus',
      isActive: map['is_active'] as bool? ?? true,
      sortOrder: map['sort_order'] as int? ?? 0,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  Map<String, dynamic> toInsertMap() => {
        'title': title,
        'description': description,
        'image_url': imageUrl,
        'link_url': linkUrl,
        'link_label': linkLabel,
        'is_active': isActive,
        'sort_order': sortOrder,
      };

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        imageUrl,
        linkUrl,
        linkLabel,
        isActive,
        sortOrder,
        createdAt,
      ];
}
