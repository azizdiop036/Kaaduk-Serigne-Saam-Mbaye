// Web Audio click + navigator.vibrate on the web build; no-ops elsewhere.
export 'web_click_stub.dart' if (dart.library.js_interop) 'web_click_web.dart';
