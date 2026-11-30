import 'package:flutter/material.dart';
import '../../moiety_checker/checker_widget.dart';

/// Renders the Guest page's compatibility wheel widget/logic on the Main Screen.
class CompatibilityCheckerWidget extends StatelessWidget {
  const CompatibilityCheckerWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return const CheckerWidget(isGuest: false);
  }
}
