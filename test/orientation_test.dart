import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/core/platform/orientation.dart';

/// A phone stands; a tablet turns freely (2026-12-13).
void main() {
  testWidgets('a phone is not a tablet; a tablet is, either way up', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    final dispatcher = tester.binding.platformDispatcher;
    for (final (size, ratio, tablet) in const [
      (Size(1080, 2340), 2.75, false), // a phone, 393 x 851
      (Size(1170, 2532), 3.0, false), // a phone, 390 x 844
      (Size(1536, 2048), 2.0, true), // a tablet standing, 768 x 1024
      (Size(2048, 1536), 2.0, true), // the same lying
      (Size(1600, 2560), 2.0, true), // a 10" Android tablet, 800 x 1280
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = ratio;
      expect(isTablet(dispatcher), tablet, reason: '$size @ $ratio');
    }
  });
}
