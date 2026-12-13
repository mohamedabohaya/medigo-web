import 'package:flutter/material.dart';

/// Shared breakpoints so every screen branches its layout at the same
/// widths instead of each screen picking its own — the spec's "use
/// responsive layouts rather than simply stretching mobile screens".
class Breakpoints {
  static const double tablet = 700;
  static const double desktop = 1100;
}

bool isDesktop(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= Breakpoints.desktop;

bool isTablet(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= Breakpoints.tablet;

/// Centers content with a sensible max width on a wide screen instead of
/// letting a column designed for a phone stretch edge-to-edge on a
/// desktop monitor. Reused across the patient/doctor list-style screens.
class CenteredContent extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const CenteredContent({super.key, required this.child, this.maxWidth = 860});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
