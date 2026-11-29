import 'package:flutter/material.dart';
import '../../features/dashboard/dashboard_shell.dart';
import 'auth_wrapper.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AuthWrapper(child: DashboardShell());
  }
}
