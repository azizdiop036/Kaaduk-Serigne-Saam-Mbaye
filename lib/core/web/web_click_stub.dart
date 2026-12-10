/// Non-web stand-in for [WebClick] (see web_click_web.dart): every call is a
/// no-op, since Android/iOS use audioplayers + the vibration plugin instead.
class WebClick {
  WebClick._();

  static Future<void> preload(String url) async {}

  static void play() {}

  static void vibrate(int milliseconds) {}
}
