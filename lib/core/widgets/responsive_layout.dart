import 'package:flutter/material.dart';

class ResponsiveLayout extends StatelessWidget {
  final Widget mobile;
  final Widget desktop;
  final double breakpoint;

  const ResponsiveLayout({
    super.key,
    required this.mobile,
    required this.desktop,
    this.breakpoint = 9999, // Force mobile always in this project
  });

  static bool isMobile(BuildContext context) => true;
  static bool isDesktop(BuildContext context) => false;

  @override
  Widget build(BuildContext context) {
    return mobile; // Always return mobile in the mobile project
  }
}
