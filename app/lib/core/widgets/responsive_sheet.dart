import 'package:flutter/material.dart';

/// A bounded, keyboard-aware sheet for non-lazy form and action content.
class ResponsiveSheet extends StatelessWidget {
  const ResponsiveSheet({required this.child, this.padding = EdgeInsets.zero, super.key});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final double keyboard = MediaQuery.viewInsetsOf(context).bottom;
      final double available = (constraints.maxHeight - keyboard).clamp(0.0, constraints.maxHeight);
      return Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: available * .9),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: padding,
              child: child,
            ),
          ),
        ),
      );
    });
  }
}
