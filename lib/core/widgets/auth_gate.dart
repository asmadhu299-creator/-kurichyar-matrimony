import 'package:flutter/material.dart';
import 'auth_flow_wrapper.dart';

/// AuthGate routes user reactively using AuthFlowWrapper
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return const AuthFlowWrapper();
  }
}
