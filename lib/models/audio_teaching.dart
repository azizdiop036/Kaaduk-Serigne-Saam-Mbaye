import 'package:equatable/equatable.dart';

class AudioTeaching extends Equatable {
  final String id;
  final String title;
  final String? description;
  final List<String> categoryIds;
  final String? seriesId;
  final String audioUrl;
  final String? imageUrl;
  final int durationSeconds;
  final String status;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int playCount;

  const AudioTeaching({
    required this.id,
    required this.title,
    this.description,
    this.categoryIds = const [],
    this.seriesId,
    required this.audioUrl,
    this.imageUrl,
    this.durationSeconds = 0,
    this.status = 'draft',
    this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.playCount = 0,
  });

  /// First category, for places where only one is shown.
  String? get categoryId => categoryIds.isEmpty ? null : categoryIds.first;

  factory AudioTeaching.fromMap(Map<String, dynamic> map) {
    // Embedded `audio_categories` rows, or the legacy `category_id` column.
    final joined = map['audio_categories'] as List<dynamic>?;
    final categoryIds = joined != null && joined.isNotEmpty
        ? joined.map((r) => (r as Map)['category_id'] as String).toList()
        : (map['category_id'] != null
            ? [map['category_id'] as String]
            : <String>[]);
    return AudioTeaching(
      id: map['id'] as String,
      title: map['title'] as String,
      description: map['description'] as String?,
      categoryIds: categoryIds,
      seriesId: map['series_id'] as String?,
      audioUrl: map['audio_url'] as String,
      imageUrl: map['image_url'] as String?,
      durationSeconds: (map['duration_seconds'] as num?)?.toInt() ?? 0,
      status: map['status'] as String? ?? 'draft',
      createdBy: map['created_by'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
      playCount: (map['play_count'] as num?)?.toInt() ?? 0,
    );
  }

  /// Rebuilds a teaching from its download record (`LocalStore.saveDownload`)
  /// for offline use. Status and dates are placeholders.
  factory AudioTeaching.fromDownloadEntry(Map entry) {
    final now = DateTime.now();
    final rawCategoryIds = entry['categoryIds'] as List?;
    return AudioTeaching(
      id: entry['audioId'] as String,
      title: entry['title'] as String? ?? 'Enseignement',
      categoryIds: rawCategoryIds != null
          ? rawCategoryIds.cast<String>()
          : (entry['categoryId'] != null
              ? [entry['categoryId'] as String]
              : <String>[]),
      audioUrl: entry['audioUrl'] as String? ?? '',
      imageUrl: entry['imageUrl'] as String?,
      durationSeconds: (entry['durationSeconds'] as num?)?.toInt() ?? 0,
      status: 'published',
      createdAt: now,
      updatedAt: now,
    );
  }

  Map<String, dynamic> toInsertMap() => {
        'title': title,
        'description': description,
        'series_id': seriesId,
        'audio_url': audioUrl,
        'image_url': imageUrl,
        'duration_seconds': durationSeconds,
        'status': status,
      };

  Duration get duration => Duration(seconds: durationSeconds);

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        categoryIds,
        seriesId,
        audioUrl,
        imageUrl,
        durationSeconds,
        status,
        updatedAt,
      ];
}
