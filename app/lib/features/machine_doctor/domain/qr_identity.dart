/// QR identity payloads for machines and inventory (Phase 07 §12).
///
/// The app's only two payload schemes, both generated offline from stable
/// local ids:
///
///   * `workshop-machine:<assetId>` — machine labels (mnameplate).
///   * `workshop-stock:<id>`       — Phase 06 inventory labels.
///
/// Parsing is whitelist-only: anything else is [QrInvalid] or
/// [QrUnknownIdentity] — the scanner never executes URLs, never follows
/// external schemes and never transmits an id anywhere. The camera screen
/// and the manual-entry field feed the same parser, so both paths behave
/// identically.
library;

/// What a scanned or typed payload resolved to.
sealed class QrParseResult {
  const QrParseResult();
}

class QrMachineIdentity extends QrParseResult {
  const QrMachineIdentity(this.assetId);

  final String assetId;
}

class QrStockIdentity extends QrParseResult {
  const QrStockIdentity(this.itemId);

  final String itemId;
}

/// A known scheme whose id matches nothing stored — lookup runs, finds
/// nothing, and the UI says so honestly.
class QrUnknownIdentity extends QrParseResult {
  const QrUnknownIdentity(this.kind, this.id);

  final String kind; // 'machine' | 'stock'
  final String id;
}

/// Not one of our payloads (URL, foreign QR, corrupted content).
class QrInvalid extends QrParseResult {
  const QrInvalid(this.reason);

  final String reason;
}

const String _machinePrefix = 'workshop-machine:';
const String _stockPrefix = 'workshop-stock:';

/// Builds a machine label payload from the stable asset id.
String machineQrPayload(String assetId) => '$_machinePrefix$assetId';

/// Builds an inventory label payload (same scheme Phase 06 labels use).
String stockQrPayload(String itemId) => '$_stockPrefix$itemId';

/// Whitelist parser for scanned or manually typed content.
QrParseResult parseQrPayload(String raw) {
  final String text = raw.trim();
  if (text.isEmpty) {
    return const QrInvalid('Empty code — nothing to look up.');
  }
  // Only the two literal prefixes are ever acted on. A URL or any other
  // scheme is rejected outright: no network, no command, no exceptions.
  if (text.startsWith(_machinePrefix)) {
    final String id = text.substring(_machinePrefix.length).trim();
    if (id.isEmpty) {
      return const QrInvalid('Machine code has no identifier after the '
          'prefix.');
    }
    if (id.length > 120 || id.contains(RegExp(r'[\s/]'))) {
      return const QrInvalid('Machine identifier looks malformed.');
    }
    return QrMachineIdentity(id);
  }
  if (text.startsWith(_stockPrefix)) {
    final String id = text.substring(_stockPrefix.length).trim();
    if (id.isEmpty) {
      return const QrInvalid('Stock code has no identifier after the '
          'prefix.');
    }
    if (id.length > 120 || id.contains(RegExp(r'[\s/]'))) {
      return const QrInvalid('Stock identifier looks malformed.');
    }
    return QrStockIdentity(id);
  }
  return const QrInvalid(
    'This code is not a workshop label. Only this app\'s machine and '
    'inventory labels are read; other codes are ignored and never opened.',
  );
}
