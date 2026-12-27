import 'package:flutter/material.dart';

/// Default configuration constants and helpers for AppConfigProvider.
class AppConfigDefaults {
  AppConfigDefaults._();

  static const String configDocId = 'global';
  static const String fallbackDocId = 'global_settings';

  static final Map<String, dynamic> defaultVisualTheme = {
    'primary_color': '#000080',
    'accent_color': '#FFC107',
    'festival_mode': false,
  };

  static final Map<String, dynamic> defaultBrandAssets = {
    'splash_logo_url': null,
    'banner_slider_images': [],
  };

  static final Map<String, dynamic> defaultContactInfo = {
    'support_phone': '+91 81290 57934',
    'support_whatsapp': '+918129057934',
    'help_email': 'Kurichar8@gmail.com',
    'website_url': 'https://kurichya-matrimony.web.app',
  };

  static final Map<String, dynamic> defaultPricingTiers = {
    'plans': [],
    'discounts': [],
    'free_contact_limits': 5,
  };

  static final Map<String, dynamic> defaultSystemSwitches = {
    'maintenance_mode': false,
    'force_update_min_version': '1.0.0',
    'auto_approve_profiles': false,
  };

  static Color parseHexColor(dynamic value, Color fallback) {
    try {
      if (value == null) return fallback;
      final hex = value.toString().replaceAll('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      return fallback;
    }
  }
}
