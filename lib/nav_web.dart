import 'dart:js_interop';
import 'package:web/web.dart' as web;

void launchSameTab(String url) => web.window.location.href = url;

/// Removes #token=... from the address bar after sign-in.
void clearUrlFragment() {
  final loc = web.window.location;
  if (loc.hash.isNotEmpty) {
    web.window.history.replaceState(null, '', '${loc.pathname}${loc.search}');
  }
}

/// Opens the system share sheet (Web Share API) when available.
Future<bool> shareText(String text) async {
  try {
    await web.window.navigator.share(web.ShareData(text: text)).toDart;
    return true;
  } catch (_) {
    return false;
  }
}

/// Fire-and-forget POST that survives page close; never throws.
bool sendBeacon(String url, String body) {
  try {
    return web.window.navigator.sendBeacon(url, body.toJS);
  } catch (_) {
    return false;
  }
}
