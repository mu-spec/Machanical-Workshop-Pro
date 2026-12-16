/// Entry point.
///
/// `ProviderScope` wraps the app so every provider has an owner. Batch 1 has no
/// async initialisation before the first frame: Drift opens lazily on first
/// query, and Recent Projects shows a real loading state while that happens, so
/// there is no fake splash screen covering a cold start.
library;

// Flutter 3.50 deprecates the SDK-bundled Material library in favour of
// package:material_ui. This import is intentionally left as-is: migrating is a
// project-wide change requiring several new dependencies and a compatibility
// bridge, which needs owner approval. Scoped ignore so any *other* deprecation
// in this file is still reported.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/providers/app_providers.dart';
import 'core/theme/app_system_ui.dart';
import 'features/machine_doctor/infrastructure/ml_kit_ocr_reader.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Light theme only: dark status/nav bar icons for legibility on the cool
  // off-white surface. Defined once in AppSystemUiOverlayStyle and re-asserted
  // per-frame by the app builder (and the shell), because this call alone does
  // not survive an Activity recreation.
  SystemChrome.setSystemUIOverlayStyle(appSystemUiOverlayStyle);

  // The design is portrait-first. Landscape is supported by scrolling rather
  // than by a separate composition, so every orientation is allowed and nothing
  // is locked — a locked orientation would be a worse experience on tablets.
  // Phase 07: the reviewed on-device reader replaces the honest default
  // at the composition root. Tests that build their own ProviderScope keep
  // UnavailableOcrReader — nothing else changes (ocr_reader.dart).
  runApp(
    ProviderScope(
      overrides: <Override>[
        ocrReaderProvider.overrideWithValue(const MlKitOcrReader()),
      ],
      child: const MwpApp(),
    ),
  );
}
