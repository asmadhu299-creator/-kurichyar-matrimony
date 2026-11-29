import 'package:flutter/material.dart';

/// Prevents vertical and horizontal overflow across small, large, and scaled phones.
class ResponsiveSafeScaffold extends StatelessWidget {
  final Widget child;
  final PreferredSizeWidget? appBar;
  final Widget? drawer;
  final Widget? bottomNavigationBar;
  final double maxContentWidth;
  final EdgeInsetsGeometry padding;

  const ResponsiveSafeScaffold({
    super.key,
    required this.child,
    this.appBar,
    this.drawer,
    this.bottomNavigationBar,
    this.maxContentWidth = 900,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar,
      drawer: drawer,
      bottomNavigationBar: bottomNavigationBar,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > maxContentWidth;
            return SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              padding: padding,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isWide ? maxContentWidth : constraints.maxWidth,
                    minHeight: (constraints.maxHeight - padding.vertical)
                        .clamp(0.0, double.infinity),
                  ),
                  child: child,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
