/// Identifier generation.
///
/// A UUID v4 built from [Random.secure] without adding a package dependency.
/// Project ids are persisted, so they must be stable and globally unique rather
/// than sequential — an autoincrement integer would collide the moment data is
/// ever exported, imported or synced in a later phase.
library;

import 'dart:math';

final Random _random = Random.secure();

String newUuidV4() {
  final List<int> bytes = List<int>.generate(16, (_) => _random.nextInt(256));

  // Version 4.
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  // Variant 1 (RFC 4122).
  bytes[8] = (bytes[8] & 0x3f) | 0x80;

  String hex(int start, int end) => bytes
      .sublist(start, end)
      .map((int b) => b.toRadixString(16).padLeft(2, '0'))
      .join();

  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}
