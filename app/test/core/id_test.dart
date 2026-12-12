/// UUID generation sanity checks.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/utils/id.dart';

void main() {
  test('generates RFC 4122 v4 shaped ids', () {
    final RegExp v4 = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    for (int i = 0; i < 500; i++) {
      expect(v4.hasMatch(newUuidV4()), isTrue);
    }
  });

  test('does not collide across many calls', () {
    final Set<String> ids = <String>{
      for (int i = 0; i < 5000; i++) newUuidV4(),
    };
    expect(ids, hasLength(5000));
  });
}
