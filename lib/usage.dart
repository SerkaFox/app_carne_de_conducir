part of 'main.dart';

/// Anonymous usage counter (no names, no accounts, no IP stored).
/// A random device id lives in SharedPreferences ('anon_id'); events are
/// batched for a moment and sent fire-and-forget to /api/ev. Every failure is
/// swallowed: offline, blocked or slow network never affects the app.
class Usage {
  Usage._();
  static final _pending = <List<String>>[];
  static final _recent = <String, DateTime>{};
  static String? _device;
  static bool _flushScheduled = false;

  // Disabled in debug/test builds so tests and local runs never send anything.
  static bool get _enabled => !kDebugMode;

  static String get _url => kIsWeb ? '/api/ev' : 'https://coche.listoya.es/api/ev';

  /// Records an event. With [dedupe], the same type+item is counted at most
  /// once per 10 minutes (pages rebuild; reopening the same lesson is one view).
  static void track(String type, [String item = '', bool dedupe = false]) {
    if (!_enabled) return;
    try {
      final key = '$type|$item';
      final now = DateTime.now();
      if (dedupe) {
        final last = _recent[key];
        if (last != null && now.difference(last).inMinutes < 10) return;
        _recent[key] = now;
      }
      _pending.add([type, if (item.isNotEmpty) item]);
      if (_pending.length > 40) _pending.removeAt(0);
      if (!_flushScheduled) {
        _flushScheduled = true;
        Future<void>.delayed(const Duration(seconds: 2), _flush);
      }
    } catch (_) {}
  }

  static Future<void> _flush() async {
    _flushScheduled = false;
    try {
      if (_pending.isEmpty) return;
      final events = List<List<String>>.of(_pending.take(20));
      _pending.removeRange(0, events.length);
      if (_pending.isNotEmpty) {
        _flushScheduled = true;
        Future<void>.delayed(const Duration(seconds: 2), _flush);
      }
      final body = jsonEncode({
        'd': await _deviceId(),
        'p': kIsWeb ? 'web' : 'android',
        'v': _appVersion,
        'e': events,
      });
      if (kIsWeb && sendBeacon(_url, body)) return;
      await http
          .post(Uri.parse(_url), headers: {'Content-Type': 'text/plain'}, body: body)
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  static Future<String> _deviceId() async {
    if (_device != null) return _device!;
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString('anon_id');
    if (id == null || id.length < 8) {
      final r = Random.secure();
      id = List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      await prefs.setString('anon_id', id);
    }
    return _device = id;
  }
}
