import 'package:dio/dio.dart';

/// Thrown without sending the request when the device has no network.
class OfflineException implements Exception {
  const OfflineException();

  @override
  String toString() => 'OfflineException: no network connection';
}

/// Converts an exception into a short French message for the user.
String friendlyErrorMessage(Object error) {
  // Dio errors (downloads) carry a typed reason.
  if (error is DioException) {
    switch (error.type) {
      case DioExceptionType.connectionError:
        return 'Pas de connexion internet. Vérifiez votre Wi-Fi ou vos données mobiles, puis réessayez.';
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'La connexion est trop lente pour le moment. Réessayez dans un instant.';
      case DioExceptionType.cancel:
        return 'Le téléchargement a été annulé.';
      case DioExceptionType.badResponse:
        final status = error.response?.statusCode ?? 0;
        if (status >= 500) {
          return 'Le serveur rencontre un problème. Réessayez plus tard.';
        }
        if (status == 404) {
          return 'Ce fichier n’est plus disponible.';
        }
        if (status == 401 || status == 403) {
          return 'Accès refusé. Reconnectez-vous et réessayez.';
        }
        break;
      default:
        break;
    }
  }

  final text = error.toString().toLowerCase();

  final looksLikeNoConnection = error is OfflineException ||
      text.contains('socketexception') ||
      text.contains('failed host lookup') ||
      text.contains('network is unreachable') ||
      text.contains('connection refused') ||
      text.contains('connection reset') ||
      text.contains('clientexception');
  if (looksLikeNoConnection) {
    return 'Pas de connexion internet. Vérifiez votre Wi-Fi ou vos données mobiles, puis réessayez.';
  }

  final looksSlow =
      text.contains('timeoutexception') || text.contains('timeout');
  if (looksSlow) {
    return 'La connexion est trop lente pour le moment. Réessayez dans un instant.';
  }

  final looksLikeAuthIssue = text.contains('jwt') ||
      text.contains('401') ||
      text.contains('unauthorized') ||
      text.contains('permission denied') ||
      text.contains('403');
  if (looksLikeAuthIssue) {
    return 'Votre session a expiré ou l’accès est refusé. Reconnectez-vous et réessayez.';
  }

  final looksLikeServerIssue = text.contains('postgrestexception') ||
      text.contains('500') ||
      text.contains('502') ||
      text.contains('503') ||
      text.contains('internal server error');
  if (looksLikeServerIssue) {
    return 'Le serveur rencontre un problème pour le moment. Réessayez plus tard.';
  }

  return 'Une erreur est survenue. Réessayez plus tard.';
}
