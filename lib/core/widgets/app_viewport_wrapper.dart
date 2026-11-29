import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:responsive_framework/responsive_framework.dart';
import '../../features/verification/verification_call_listener.dart';
import '../providers/app_config_provider.dart';
import 'app_loading_view.dart';
import 'global_popup_interceptor.dart';
import 'global_security_blocker.dart';
import 'maintenance_screen.dart';

/// Wraps MaterialApp routes with responsiveness, security, and popup interceptors.
class AppViewportWrapper extends StatelessWidget {
  final Widget? child;
  final AppConfigProvider config;

  const AppViewportWrapper({
    super.key,
    required this.child,
    required this.config,
  });

  @override
  Widget build(BuildContext context) {
    if (config.isLoading) {
      return const AppLoadingView(statusText: 'ആപ്പ് സജ്ജീകരിക്കുന്നു...');
    }
    if (config.systemSwitches['maintenance_mode'] == true) {
      return const MaintenanceScreen();
    }
    Widget content = ResponsiveBreakpoints.builder(
      child: child!,
      breakpoints: const [
        Breakpoint(start: 0, end: 450, name: MOBILE),
        Breakpoint(start: 451, end: 800, name: TABLET),
        Breakpoint(start: 801, end: 1920, name: DESKTOP),
      ],
    );
    if (kIsWeb && MediaQuery.of(context).size.width > 600) {
      content = Container(
        color: const Color(0xFF000B4F),
        alignment: Alignment.center,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480),
          child: content,
        ),
      );
    }
    return RepaintBoundary(
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.0)),
        child: VerificationCallListener(
          child: GlobalPopupInterceptor(child: GlobalSecurityBlocker(child: content)),
        ),
      ),
    );
  }
}
