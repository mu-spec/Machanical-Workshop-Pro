/// Riverpod bindings for the studio session. One non-autodispose
/// controller so the editor, motion readout (m73) and export
/// (massembly-export) screens all read the SAME live document; the
/// hub resets it when a different assembly is opened.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'studio_controller.dart';

/// The open studio session.
final ChangeNotifierProvider<StudioController> studioControllerProvider =
    ChangeNotifierProvider<StudioController>(
        (Ref ref) => StudioController());
