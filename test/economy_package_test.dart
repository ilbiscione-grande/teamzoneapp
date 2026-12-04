import 'package:flutter_test/flutter_test.dart';
import 'package:teamzone_app/src/features/economy/economy_models.dart';

void main() {
  test('the economy overview is read-only once the package has ended', () {
    const empty = {'accounts': [], 'entries': []};
    expect(
      EconomyOverview.fromJson({...empty, 'access': 'write'}).writable,
      isTrue,
    );
    expect(
      EconomyOverview.fromJson({...empty, 'access': 'read_only'}).writable,
      isFalse,
    );
    // An older server without the field: as before, the rights decide.
    expect(EconomyOverview.fromJson(empty).writable, isTrue);
  });
}
