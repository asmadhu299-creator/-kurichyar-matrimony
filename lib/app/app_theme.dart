import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

ThemeData buildKurichiyarAppTheme({
  VerifiedThemeTier tier = VerifiedThemeTier.neutral,
}) =>
    buildAppTheme(tier: tier);
