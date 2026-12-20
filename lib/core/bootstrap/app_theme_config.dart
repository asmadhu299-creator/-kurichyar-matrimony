import 'package:flutter/material.dart';
import '../providers/app_config_provider.dart';
import '../../theme/app_theme.dart';

/// Builds the global Material 3 ThemeData for Kurichiyar Matrimony.
ThemeData buildKurichiyarAppTheme(
  AppConfigProvider appConfig, {
  VerifiedThemeTier tier = VerifiedThemeTier.neutral,
}) =>
    buildAppTheme(tier: tier);
