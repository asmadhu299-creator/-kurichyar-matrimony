import 'package:flutter/material.dart';
import 'permission_router.dart';

class PermissionSplashScreen extends StatefulWidget {
  final Widget? nextScreen;
  const PermissionSplashScreen({super.key, this.nextScreen});

  @override
  State<PermissionSplashScreen> createState() => _PermissionSplashScreenState();
}

class _PermissionSplashScreenState extends State<PermissionSplashScreen> {
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initPermissionsAndRoute();
  }

  Future<void> _initPermissionsAndRoute() async {
    await PermissionRouter.requestEssentialPermissions()
        .timeout(const Duration(seconds: 2), onTimeout: () {});
    if (mounted) {
      if (widget.nextScreen != null) {
        setState(() => _isLoading = false);
      } else {
        final targetRoute = await PermissionRouter.getInitialRoute()
            .timeout(const Duration(seconds: 3), onTimeout: () => '/waiting');
        if (mounted) {
          Navigator.of(context).pushReplacementNamed(targetRoute);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return widget.nextScreen ?? const SizedBox.shrink();
  }
}

