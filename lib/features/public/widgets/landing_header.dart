import 'package:flutter/material.dart';
import '../../../core/utils/mock_data.dart';
import '../../../core/widgets/logo_widget.dart';

class LandingHeader extends StatelessWidget implements PreferredSizeWidget {
  const LandingHeader({super.key});
  static const navy = Color(0xFF10223A);

  @override
  Size get preferredSize => const Size.fromHeight(76);

  @override
  Widget build(BuildContext context) => AppBar(
        backgroundColor: navy,
        foregroundColor: const Color(0xFFF8F2E7),
        titleSpacing: 24,
        title: Row(children: [
          const LogoWidget(width: 42, height: 42),
          const SizedBox(width: 12),
          const Text('KRM', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.4)),
          const Spacer(),
          for (final item in [
            ('en', MediaQuery.sizeOf(context).width < 760 ? 'EN' : 'EN'),
            ('ml', MediaQuery.sizeOf(context).width < 760 ? 'മ' : 'മലയാളം'),
            ('hi', MediaQuery.sizeOf(context).width < 760 ? 'हि' : 'हिंदी'),
          ])
            TextButton(
              onPressed: () => MockData().setLocale(Locale(item.$1)),
              style: TextButton.styleFrom(minimumSize: const Size(32, 40), padding: const EdgeInsets.symmetric(horizontal: 6)),
              child: Text(item.$2, style: TextStyle(
                color: MockData().appLocale.languageCode == item.$1
                    ? const Color(0xFFE8C985) : Colors.white70,
                fontWeight: FontWeight.w600,
              )),
            ),
          const SizedBox(width: 10),
          FilledButton(
            onPressed: () => Navigator.pushNamed(context, '/registration_type_selection'),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE8C985), foregroundColor: navy),
            child: const Text('രജിസ്റ്റർ', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 18),
        ]),
      );
}
