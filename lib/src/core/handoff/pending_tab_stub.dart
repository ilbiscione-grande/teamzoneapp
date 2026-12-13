/// Outside the web there is no tab to open ahead: the browser is started
/// with the finished address.
class PendingTab {
  PendingTab._();

  static PendingTab? open() => null;

  void go(String url) {}

  void close() {}
}
