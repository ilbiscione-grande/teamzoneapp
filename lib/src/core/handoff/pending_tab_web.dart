import 'package:web/web.dart' as web;

/// A browser tab opened at the tap and sent to its address a moment later.
class PendingTab {
  PendingTab._(this._window);

  final web.Window _window;

  /// Null when the browser blocked the tab.
  static PendingTab? open() {
    try {
      final window = web.window.open('', '_blank');
      if (window == null) return null;
      // The new page gets no handle back to TeamZone.
      window.opener = null;
      return PendingTab._(window);
    } catch (_) {
      return null;
    }
  }

  void go(String url) => _window.location.href = url;

  /// The address could not be had: the empty tab goes away again.
  void close() => _window.close();
}
