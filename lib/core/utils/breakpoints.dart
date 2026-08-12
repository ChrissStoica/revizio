import 'package:flutter/material.dart';

enum AppBreakpoint { mobile, tablet, desktop }

AppBreakpoint breakpointOf(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  if (width < 768) return AppBreakpoint.mobile;
  if (width < 1100) return AppBreakpoint.tablet;
  return AppBreakpoint.desktop;
}

bool isMobile(BuildContext context) =>
    breakpointOf(context) == AppBreakpoint.mobile;

bool isTablet(BuildContext context) =>
    breakpointOf(context) == AppBreakpoint.tablet;

bool isDesktop(BuildContext context) =>
    breakpointOf(context) == AppBreakpoint.desktop;
