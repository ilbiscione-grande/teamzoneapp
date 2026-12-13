/// Opens Webtools (Tacticsboard) already signed in as the TeamZone user.
///
/// The app asks the session-handoff function for a sealed 60-second code and
/// opens Webtools with it in the address fragment ("#tz_handoff=…"), which
/// browsers never send to a server. Webtools takes it out of the address at
/// once and trades it for its own session; Auth accepts the code's token only
/// once (supabase/functions/_shared/session_handoff.ts). When no code can be
/// had, Webtools opens as before and asks for a sign-in.
library;

import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../observability/app_errors.dart';
import 'pending_tab_stub.dart'
    if (dart.library.js_interop) 'pending_tab_web.dart';

/// The fragment parameter Webtools reads (webtools/lib/session-handoff.ts).
const webtoolsHandoffParameter = 'tz_handoff';

final _code = RegExp(r'^[A-Za-z0-9_-]{40,400}$');

abstract final class WebtoolsHandoff {
  /// Asks for a handoff code; null when there is none to be had.
  static Future<String?> Function()? createCode;

  static void configure(SupabaseClient client) {
    createCode = () async {
      if (client.auth.currentUser == null) return null;
      final response = await client.functions
          .invoke('session-handoff', body: const {'action': 'create'})
          .timeout(const Duration(seconds: 8));
      final data = response.data;
      final code = data is Map ? data['code'] : null;
      return response.status == 200 && code is String && _code.hasMatch(code)
          ? code
          : null;
    };
  }

  /// [url] with the code in its fragment, or [url] itself without a code.
  static String signedInUrl(String url, String? code) =>
      code == null ? url : '$url#$webtoolsHandoffParameter=$code';

  /// Opens [url] in a new tab (web) or the browser (Android), signed in.
  static Future<void> open(String url) => openWhenReady(() async => url);

  /// Like [open] for an address that is fetched first, such as a board's
  /// short link. When [url] fails, the waiting tab closes and the error is
  /// passed on, so the caller can say so.
  static Future<void> openWhenReady(Future<String> Function() url) async {
    // On the web the tab opens at the tap, before any wait, so no popup
    // blocker stops it; the address follows once it and the code are there.
    final tab = PendingTab.open();
    final code = _handoffCode();
    final String address;
    try {
      address = await url();
    } catch (_) {
      tab?.close();
      rethrow;
    }
    final target = signedInUrl(address, await code);
    if (tab != null) {
      tab.go(target);
      return;
    }
    await launchUrl(Uri.parse(target), mode: LaunchMode.externalApplication);
  }

  /// A handoff code, or null; never throws.
  static Future<String?> _handoffCode() async {
    try {
      return await createCode?.call();
    } catch (error) {
      // Only the error's kind: the code itself is never logged.
      AppErrors.caught('webtools_handoff.create', error.runtimeType);
      return null;
    }
  }
}
