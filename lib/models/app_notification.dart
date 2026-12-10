import 'package:equatable/equatable.dart';

class AppNotification extends Equatable {
  final String id;
  final String title;
  final String body;

  /// Opened when the listener taps the notification (e.g. the Play Store
  /// page for an update announcement). Null when there is no link.
  final String? linkUrl;
  final String? createdBy;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    this.linkUrl,
    this.createdBy,
    required this.createdAt,
  });

  factory AppNotification.fromMap(Map<String, dynamic> map) {
    final link = (map['link_url'] as String?)?.trim();
    return AppNotification(
      id: map['id'] as String,
      title: map['title'] as String,
      body: map['body'] as String,
      linkUrl: link == null || link.isEmpty ? null : link,
      createdBy: map['created_by'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  Map<String, dynamic> toInsertMap() => {
        'title': title,
        'body': body,
        'link_url': linkUrl,
      };

  @override
  List<Object?> get props => [id, title, body, linkUrl, createdBy, createdAt];
}
