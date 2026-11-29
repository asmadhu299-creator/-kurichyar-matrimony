import '../../core/services/feature_toggle_service.dart';

/// 🌳 കുടുംബമാല (Family Tree) ഫീച്ചർ കോൺഫിഗറേഷൻ & ഫീച്ചർ ഫ്ലാഗ്
///
/// കുടുംബമാല ഫീച്ചർ താത്കാലികമായി നിർത്തിവെച്ചിരിക്കുന്നതിനായി
/// ഈ കോൺഫിഗറേഷൻ ഉപയോഗിക്കുന്നു.
///
/// **ഭാവിയിൽ പുനഃസ്ഥാപിക്കാൻ (To Re-enable in Future Update):**
/// 1. `isFamilyTreeEnabled` ടോഗിൾ `true` ആക്കുക (അല്ലെങ്കിൽ FeatureToggleService.instance).
/// 2. `FeatureToggleService`-ലെ default `_isFamilyTreeEnabled` `true` ആക്കുക.
class FamilyTreeFeatureConfig {
  FamilyTreeFeatureConfig._();

  /// കുടുംബമാല ഫീച്ചർ താൽക്കാലികമായി നിർത്തിവെച്ചിട്ടുണ്ടോ എന്ന് പരിശോധിക്കുന്നു
  static bool get isEnabled => FeatureToggleService.instance.isFamilyTreeEnabled;

  /// താൽക്കാലിക അറിയിപ്പ് സന്ദേശം (Malayalam Status Message)
  static const String disabledMessage =
      'കുടുംബമാല (Family Tree) ഫീച്ചർ താത്കാലികമായി നിർത്തിവെച്ചിരിക്കുകയാണ്. അടുത്ത അപ്‌ഡേറ്റിൽ ലഭ്യമാകും.';
}
