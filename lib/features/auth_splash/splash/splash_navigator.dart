import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../core/services/status_service.dart';
import '../../../core/widgets/auth_wrapper.dart';
import '../../clan_feed/tharavadu_list.dart';
import '../../dashboard/dashboard_shell.dart';
import '../guest_page.dart';

void preloadSplashData() {
  try {
    TharavaduService.instance.loadCachedClans();
    StatusService.instance.fetchStatuses();
  } catch (e) {
    debugPrint('[SplashScreen] Data preloading notice: $e');
  }
}

void navigateFromSplash(BuildContext context) {
  final user = FirebaseAuth.instance.currentUser;
  final Widget nextPage = (user == null)
      ? const GuestScreen()
      : const AuthWrapper(child: DashboardShell());
  Navigator.of(context).pushReplacement(
    PageRouteBuilder(
      pageBuilder: (_, __, ___) => nextPage,
      transitionsBuilder: (_, anim, __, child) =>
          FadeTransition(opacity: anim, child: child),
      transitionDuration: const Duration(milliseconds: 800),
    ),
  );
}
