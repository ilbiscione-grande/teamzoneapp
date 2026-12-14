/// Which layout Live takes on a given surface (responsive Matchläge R1,
/// 2026-12-13, docs/implementation/live-analysis-responsive.md). Pure:
/// sizes in, a decision out; no device type, only the room there is.
///
/// Text scaling counts as less room: at 130 % text a 900 px area lays out
/// as a 692 px one, so bigger text never squeezes buttons or clips words.
library;

import 'package:flutter/widgets.dart';

/// The analysis's own area. The approved start values (600, 1024, height
/// 480) are adjusted to what the parts need (2026-12-13: "not absolute"):
/// three regions (centre with two tracks of at least 280 px, right column
/// 340 px) need 900 px of the analysis's own width; three columns on a
/// lying phone need 760 px.
enum MatchLayout {
  /// One column: track over track, the middle box fixed above the bar.
  compact,

  /// Low and wide (a lying phone): columns, each scrolling alone – three
  /// from [shortFrom], else the stronger track beside the middle box.
  short,

  /// A standing tablet: the tracks side by side, the instruction and the
  /// recommendation side by side right under them.
  medium,

  /// Centre (tracks, match picture) and a right column (instructions,
  /// recommendation, then alternatives and earlier decisions).
  wide,
}

const mediumFrom = 600.0;
const wideFrom = 900.0;
const shortBelowHeight = 480.0;
const shortFrom = 760.0;

/// The window width from which the reporting panel can stand beside the
/// analysis, and from which it is on unless the user turned it off.
const panelFrom = 1024.0;
const panelOnFrom = 1280.0;

/// How much bigger than normal the text is (1 or more).
double textScaleOf(BuildContext context) =>
    (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 3.0);

MatchLayout matchLayoutFor(Size area, {double textScale = 1}) {
  final width = area.width / textScale;
  final height = area.height / textScale;
  if (width >= wideFrom && height >= shortBelowHeight) return MatchLayout.wide;
  if (width >= mediumFrom && height < shortBelowHeight) {
    return MatchLayout.short;
  }
  if (width >= mediumFrom) return MatchLayout.medium;
  return MatchLayout.compact;
}

/// Whether reporting and analysis share one workspace (from 1024 px).
bool sharedWorkspace(double windowWidth, {double textScale = 1}) =>
    windowWidth / textScale >= panelFrom;

/// Whether the reporting panel shows: the user's last choice on this
/// device, else on from 1280 px. Too narrow a window hides it without
/// touching the choice, which comes back when the window widens.
bool reportingPanelShown(
  double windowWidth, {
  double textScale = 1,
  bool? choice,
}) {
  if (!sharedWorkspace(windowWidth, textScale: textScale)) return false;
  return choice ?? windowWidth / textScale >= panelOnFrom;
}

/// The panel's width; one place to make it adjustable later.
double reportingPanelWidth(double windowWidth) =>
    windowWidth >= 1800 ? 400 : 360;

/// The stored choice for the panel, on this device only.
const reportingPanelKey = 'live2.panel';

/// Marks the analysis as sitting under the shared match header, which
/// already shows the score and the clock: the analysis's own top row then
/// leaves them out (approved 2026-12-13: nothing shown twice).
class SharedMatchHead extends InheritedWidget {
  const SharedMatchHead({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SharedMatchHead>() != null;

  @override
  bool updateShouldNotify(SharedMatchHead oldWidget) => false;
}
