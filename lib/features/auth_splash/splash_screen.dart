import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/predictive_cache_service.dart';
import '../../core/services/status_service.dart';
import '../../core/widgets/auth_wrapper.dart';
import '../clan_feed/tharavadu_list.dart';
import '../dashboard/dashboard_shell.dart';
import 'guest_page.dart';
import 'widgets/splash_footer.dart';
import 'widgets/splash_logo_content.dart';
import 'widgets/traditional_pattern_painter.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _isLogoAnimate = false;
  bool _isTextAnimate = false;

  @override
  void initState() {
    super.initState();
    _checkFirstOpenAndNavigate();
  }

  Future<void> _checkFirstOpenAndNavigate() async {
    _preloadAppData();
    try {
      final prefs = await SharedPreferences.getInstance();
      final bool hasSeenInitialSplash = prefs.getBool('has_seen_initial_splash') ?? false;

      if (hasSeenInitialSplash && mounted) {
        _navigateImmediately();
        return;
      }

      await prefs.setBool('has_seen_initial_splash', true);
    } catch (_) {}

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) PredictiveCacheService.instance.prewarmApp(context);
    });
    Timer(const Duration(milliseconds: 100), () {
      if (mounted) setState(() => _isLogoAnimate = true);
    });
    Timer(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _isTextAnimate = true);
    });
    Timer(const Duration(milliseconds: 2600), _navigateFromSplash);
  }

  void _navigateImmediately() {
    if (!mounted) return;
    final bool hasAuthUser = Firebase.apps.isNotEmpty &&
        FirebaseAuth.instance.currentUser != null;
    final Widget destination = hasAuthUser
        ? const AuthWrapper(child: DashboardShell())
        : const GuestScreen();

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => destination),
    );
  }

  void _navigateFromSplash() {
    if (!mounted) return;
    final bool hasAuthUser = Firebase.apps.isNotEmpty &&
        FirebaseAuth.instance.currentUser != null;
    final Widget destination = hasAuthUser
        ? const AuthWrapper(child: DashboardShell())
        : const GuestScreen();
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => destination,
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 600),
      ),
    );
  }

  void _preloadAppData() {
    try {
      TharavaduService.instance.loadCachedClans();
      StatusService.instance.fetchStatuses();
    } catch (e) {
      debugPrint('[SplashScreen] Data preloading notice: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0A1128), Color(0xFF000411)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          Positioned.fill(
            child: Opacity(
              opacity: 0.03,
              child: CustomPaint(painter: TraditionalPatternPainter()),
            ),
          ),
          SplashLogoContent(
            isLogoAnimate: _isLogoAnimate,
            isTextAnimate: _isTextAnimate,
          ),
          SplashFooter(isTextAnimate: _isTextAnimate),
        ],
      ),
    );
  }
}
