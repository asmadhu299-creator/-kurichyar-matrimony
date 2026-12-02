import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:responsive_framework/responsive_framework.dart';
import '../core/providers/app_config_provider.dart';
import '../core/widgets/app_loading_view.dart';
import '../core/widgets/global_popup_interceptor.dart';
import '../core/widgets/global_security_blocker.dart';
import '../features/verification/verification_call_listener.dart';

Widget buildKurichiyarAppShell(
  BuildContext context,
  Widget? child,
  AppConfigProvider appConfig,
) {
  if (appConfig.isLoading) {
    return const AppLoadingView(statusText: 'ആപ്പ് സജ്ജീകരിക്കുന്നു...');
  }
  if (appConfig.systemSwitches['maintenance_mode'] == true) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.build, size: 60, color: appConfig.primaryColor),
            const SizedBox(height: 16),
            const Text('System Under Maintenance', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('We will be back shortly!'),
          ],
        ),
      ),
    );
  }
  Widget appContent = ResponsiveBreakpoints.builder(
    child: child!,
    breakpoints: const [
      Breakpoint(start: 0, end: 450, name: MOBILE),
      Breakpoint(start: 451, end: 800, name: TABLET),
      Breakpoint(start: 801, end: 1920, name: DESKTOP),
    ],
  );
  if (kIsWeb && MediaQuery.of(context).size.width > 600) {
    appContent = Container(
      color: const Color(0xFF000B4F),
      alignment: Alignment.center,
      child: ClipRRect(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 20, spreadRadius: 5),
            ],
          ),
          child: appContent,
        ),
      ),
    );
  }
  return RepaintBoundary(
    child: MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.0)),
      child: VerificationCallListener(
        child: GlobalPopupInterceptor(
          child: GlobalSecurityBlocker(child: appContent),
        ),
      ),
    ),
  );
}
