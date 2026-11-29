import 'package:flutter/material.dart';
import '../../core/services/feature_toggle_service.dart';
import 'family_tree_disabled_view.dart';

/// 🛡️ കുടുംബമാല സ്ക്രീനുകൾക്കുള്ള ഗാർഡ് കോമ്പൊണന്റ്
/// ഫീച്ചർ ഓഫാണെങ്കിൽ [FamilyTreeDisabledView] കാണിക്കുന്നു.
class FamilyTreeGuard extends StatelessWidget {
  final Widget child;
  final bool showBackButton;

  const FamilyTreeGuard({
    super.key,
    required this.child,
    this.showBackButton = true,
  });

  @override
  Widget build(BuildContext context) {
    if (!FeatureToggleService.instance.isFamilyTreeEnabled) {
      return FamilyTreeDisabledView(showBackButton: showBackButton);
    }
    return child;
  }
}
