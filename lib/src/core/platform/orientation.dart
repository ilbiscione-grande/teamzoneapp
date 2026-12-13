/// Which way the installed app may turn (2026-12-13): a phone stands, a
/// tablet turns freely. Decided by the screen's shortest side, not by the
/// kind of device, as the layouts are.
library;

import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart';

/// From this shortest side (logical pixels) a screen counts as a tablet.
const tabletShortestSide = 600.0;

/// A phone's only orientation.
const phoneOrientations = [DeviceOrientation.portraitUp];

/// Whether the screen the app starts on is a tablet's.
bool isTablet([PlatformDispatcher? dispatcher]) {
  final views = (dispatcher ?? PlatformDispatcher.instance).views;
  if (views.isEmpty) return false;
  final view = views.first;
  final size = view.physicalSize / view.devicePixelRatio;
  return size.shortestSide >= tabletShortestSide;
}
