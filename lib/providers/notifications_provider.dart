import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/local_store.dart';
import '../core/services/notification_service.dart';
import '../models/app_notification.dart';

/// All notifications, for the admin.
final notificationsProvider = FutureProvider<List<AppNotification>>((ref) {
  return NotificationService.fetchAll();
});

/// Notifications sent since this installation
/// (LocalStore.notificationsVisibleSince).
final listenerNotificationsProvider =
    FutureProvider<List<AppNotification>>((ref) async {
  final all = await ref.watch(notificationsProvider.future);
  final since = LocalStore.notificationsVisibleSince();
  return all.where((n) => !n.createdAt.isBefore(since)).toList();
});

final notificationsRevisionProvider = StateProvider<int>((ref) => 0);

final unreadNotificationsCountProvider = Provider<int>((ref) {
  ref.watch(notificationsRevisionProvider);
  final notificationsAsync = ref.watch(listenerNotificationsProvider);
  final lastSeen = NotificationService.lastSeenAt();
  return notificationsAsync.maybeWhen(
    data: (notifications) {
      if (lastSeen == null) return notifications.length;
      return notifications.where((n) => n.createdAt.isAfter(lastSeen)).length;
    },
    orElse: () => 0,
  );
});

class NotificationsController {
  NotificationsController(this._ref);
  final Ref _ref;

  Future<void> markSeen() async {
    await NotificationService.markSeenNow();
    _ref.read(notificationsRevisionProvider.notifier).state++;
  }

  Future<void> send(
      {required String title, required String body, String? linkUrl}) async {
    await NotificationService.send(title: title, body: body, linkUrl: linkUrl);
    _ref.invalidate(notificationsProvider);
  }

  Future<void> delete(String id) async {
    await NotificationService.delete(id);
    _ref.invalidate(notificationsProvider);
  }
}

final notificationsControllerProvider =
    Provider((ref) => NotificationsController(ref));
