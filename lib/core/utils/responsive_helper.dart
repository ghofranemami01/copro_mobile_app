import 'package:flutter/material.dart';

class ResponsiveHelper {
  // Breakpoints
  static const double mobileBreakpoint = 600;
  static const double tabletBreakpoint = 900;
  static const double desktopBreakpoint = 1200;
  static const double smallMobileBreakpoint = 380;

  // Vérifications
  static bool isSmallMobile(BuildContext context) =>
      MediaQuery.of(context).size.width < smallMobileBreakpoint;

  static bool isMobile(BuildContext context) =>
      MediaQuery.of(context).size.width < mobileBreakpoint;

  static bool isTablet(BuildContext context) =>
      MediaQuery.of(context).size.width >= mobileBreakpoint &&
      MediaQuery.of(context).size.width < tabletBreakpoint;

  static bool isLargeTablet(BuildContext context) =>
      MediaQuery.of(context).size.width >= tabletBreakpoint &&
      MediaQuery.of(context).size.width < desktopBreakpoint;

  static bool isDesktop(BuildContext context) =>
      MediaQuery.of(context).size.width >= desktopBreakpoint;

  static bool isPortrait(BuildContext context) =>
      MediaQuery.of(context).orientation == Orientation.portrait;

  static bool isLandscape(BuildContext context) =>
      MediaQuery.of(context).orientation == Orientation.landscape;

  // Dimensions adaptatives
  static double getWidth(BuildContext context, {double percent = 1.0}) =>
      MediaQuery.of(context).size.width * percent;

  static double getHeight(BuildContext context, {double percent = 1.0}) =>
      MediaQuery.of(context).size.height * percent;

  // Padding adaptatif
  static EdgeInsets getResponsivePadding(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width < 380) return const EdgeInsets.all(8);
    if (width < 600) return const EdgeInsets.all(12);
    if (width < 900) return const EdgeInsets.all(16);
    return const EdgeInsets.all(24);
  }

  // Taille de police adaptative
  static double getFontSize(BuildContext context, {required double baseSize}) {
    final width = MediaQuery.of(context).size.width;
    if (width < 380) return baseSize * 0.85;
    if (width < 600) return baseSize * 0.9;
    if (width < 900) return baseSize;
    return baseSize * 1.1;
  }
}
