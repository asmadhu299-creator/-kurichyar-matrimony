import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class GuestBackHandler {
  DateTime? _lastBackPressTime;

  void handleBack({
    required BuildContext context,
    required int selectedIndex,
    required VoidCallback onResetToHome,
  }) {
    if (selectedIndex != 0) {
      onResetToHome();
      return;
    }
    final now = DateTime.now();
    if (_lastBackPressTime == null ||
        now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
      _lastBackPressTime = now;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Press back again to exit Kurichiyar Matrimony'),
          duration: Duration(seconds: 2),
          backgroundColor: Color(0xFF000080),
        ),
      );
      return;
    }
    SystemNavigator.pop();
  }
}
