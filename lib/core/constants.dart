class AppConstants {
  AppConstants._();

  static const String appName = 'Kaddug Seriñ Saam Mbay';
  static const String appVersion = '0.1.0';

  /// Store pages used by update notifications. The admin always sends the
  /// Play Store link; the iPhone app replaces it with [appStoreUrl].
  static const String playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.kaaduk.serignesaammbaye';

  /// 'https://apps.apple.com/app/id<Apple ID>' once published. While null,
  /// update links are hidden on iPhone.
  static const String? appStoreUrl = null;

  /// Public website, also the host of shared audio links.
  static const String siteUrl = 'https://kaddugserignesaam.com';

  /// Link opening a teaching in the app, or on the website when the app is
  /// not installed.
  static String audioShareUrl(String audioId) => '$siteUrl/audio/$audioId';

  static const List<double> playbackSpeeds = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

  static const List<int> sleepTimerMinutes = [5, 10, 15, 30, 45, 60];

  static const String audioBucket = 'audio-files';
  static const String imagesBucket = 'images';
  static const String documentsBucket = 'documents';

  /// Default artwork when an audio has no `image_url`.
  static const String portraitAsset = 'assets/images/serigne_saam_mbaye.jpg';

  /// Logo shown in the Home header.
  static const String logoAsset = 'assets/images/app_logo.jpeg';

  /// Wave logo on the donation card.
  static const String waveLogoAsset = 'assets/images/wave_logo.jpg';

  /// Kourouss (Tasbih) tab icon.
  static const String tasbihIconAsset = 'assets/images/tasbih_icon.png';

  /// Audios tab icon.
  static const String audioIconAsset = 'assets/images/audio_icon.png';

  /// Coran tab icon.
  static const String coranIconAsset = 'assets/images/coran_icon.png';

  /// Header banner shown at the top of the Xassida list screen.
  static const String xassidaBannerAsset = 'assets/images/xassida_banner.png';

  /// Small Xassida icon (Plus menu, Coran screen shortcut).
  static const String xassidaSmallIconAsset =
      'assets/images/xassida_small_icon.png';

  /// Default image of the email tile on the contact screen.
  static const String gmailIconAsset = 'assets/images/gmail_icon.png';
}

class AdminRoles {
  AdminRoles._();

  static const String principal = 'principal';
  static const String adminAudio = 'admin_audio';
  static const String adminTranscription = 'admin_transcription';
}

class AudioStatus {
  AudioStatus._();

  static const String draft = 'draft';
  static const String published = 'published';
  static const String trash = 'trash';
}
