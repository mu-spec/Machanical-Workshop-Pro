/// Entry point.
///
/// `ProviderScope` wraps the app so every provider has an owner. Batch 1 has no
/// async initialisation before the first frame: Drift opens lazily on first
/// query, and Recent Projects shows a real loading state while that happens, so
/// there is no fake splash screen covering a cold start.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Light theme only: force dark status/nav bar icons so they stay legible on
  // the cool off-white background, and match the canvas behind the system bars.
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFFF9FAFD),
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  // The design is portrait-first. Landscape is supported by scrolling rather
  // than by a separate composition, so every orientation is allowed and nothing
  // is locked — a locked orientation would be a worse experience on tablets.
  runApp(const ProviderScope(child: MwpApp()));
}
