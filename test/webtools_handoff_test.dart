import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/core/handoff/webtools_handoff.dart';

void main() {
  const url = 'https://webtools.example/tacticsboard';

  test('the code rides in the fragment, never the query', () {
    final code = 'A' * 60;
    final signedIn = WebtoolsHandoff.signedInUrl(url, code);
    expect(signedIn, '$url#tz_handoff=$code');
    final uri = Uri.parse(signedIn);
    expect(uri.query, isEmpty);
    expect(uri.fragment, 'tz_handoff=$code');
  });

  test('without a code Webtools opens as before', () {
    expect(WebtoolsHandoff.signedInUrl(url, null), url);
  });

  test('a board link that cannot be fetched is passed on to the caller', () {
    expect(
      WebtoolsHandoff.openWhenReady(() async => throw StateError('no board')),
      throwsStateError,
    );
  });
}
