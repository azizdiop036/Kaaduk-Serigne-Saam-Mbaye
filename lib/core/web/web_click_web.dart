import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Kourouss click and vibration for the web build, using the Web Audio API.
///
/// audioplayers cannot preload on the web before a user gesture, so its
/// AudioPool stays silent. Here the clip is decoded once and each tap
/// starts a new buffer source.
class WebClick {
  WebClick._();

  static _AudioContext? _context;
  static _AudioBuffer? _buffer;
  static Future<void>? _loading;

  /// Fetches and decodes [url]; no user gesture is required.
  static Future<void> preload(String url) => _loading ??= _load(url);

  static Future<void> _load(String url) async {
    try {
      final context = _context ??= _AudioContext();
      final response = await _fetch(url).toDart;
      final data = await response.arrayBuffer().toDart;
      _buffer = await context.decodeAudioData(data).toDart;
    } catch (_) {
      _loading = null; // allow a retry on the next preload()
    }
  }

  /// Plays the click, resuming the AudioContext suspended by the browser
  /// until the first user gesture.
  static void play() {
    final context = _context;
    final buffer = _buffer;
    if (context == null || buffer == null) return;
    try {
      if (context.state == 'suspended') context.resume();
      final source = context.createBufferSource();
      source.buffer = buffer;
      source.connect(context.destination);
      source.start();
    } catch (_) {
      // A click must never break the counter.
    }
  }

  /// No-op where navigator.vibrate is missing (Safari, desktop).
  static void vibrate(int milliseconds) {
    try {
      final navigator = globalContext['navigator'] as JSObject?;
      if (navigator != null && navigator.has('vibrate')) {
        navigator.callMethod('vibrate'.toJS, milliseconds.toJS);
      }
    } catch (_) {}
  }
}

@JS('fetch')
external JSPromise<_Response> _fetch(String url);

extension type _Response._(JSObject _) implements JSObject {
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

@JS('AudioContext')
extension type _AudioContext._(JSObject _) implements JSObject {
  external factory _AudioContext();
  external String get state;
  external JSPromise<JSAny?> resume();
  external JSObject get destination;
  external JSPromise<_AudioBuffer> decodeAudioData(JSArrayBuffer data);
  external _AudioBufferSourceNode createBufferSource();
}

extension type _AudioBuffer._(JSObject _) implements JSObject {}

extension type _AudioBufferSourceNode._(JSObject _) implements JSObject {
  external set buffer(_AudioBuffer value);
  external void connect(JSObject destination);
  external void start();
}
