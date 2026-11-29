import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';
import 'mixins/family_registration_state_mixin.dart';
import 'mixins/family_registration_section_builders.dart';
import 'widgets/registration/family_registration_form.dart';
import 'widgets/registration/family_registration_loading_view.dart';
import 'widgets/registration/family_tree_login_view.dart';
import '../../core/services/feature_toggle_service.dart';
import 'disabled_family_tree_placeholder.dart';

/// Typedef alias for backwards compatibility
typedef FamilyRegistrationPage = FamilyRegistrationScreen;

/// Single-page complete registration & login portal for Kurichiyar Family Tree (Kudumbamala)
class FamilyRegistrationScreen extends StatefulWidget {
  final String? rejectionReason;
  final String? initialName;
  final String? initialEmail;
  final String? initialPhotoUrl;
  final bool hideAppBar;
  final int initialTabIndex;
  final void Function(Map<String, dynamic> memberData)? onRegistrationSuccess;

  const FamilyRegistrationScreen({
    super.key,
    this.rejectionReason,
    this.initialName,
    this.initialEmail,
    this.initialPhotoUrl,
    this.hideAppBar = false,
    this.initialTabIndex = 0,
    this.onRegistrationSuccess,
  });

  @override
  State<FamilyRegistrationScreen> createState() =>
      _FamilyRegistrationScreenState();
}

class _FamilyRegistrationScreenState extends State<FamilyRegistrationScreen>
    with FamilyRegistrationStateMixin, FamilyRegistrationSectionBuilders {
  late int _selectedTabIndex;

  @override
  void initState() {
    super.initState();
    _selectedTabIndex = widget.initialTabIndex;
  }

  Widget _buildTopTabBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: RegistrationTheme.cardBorder, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (_selectedTabIndex != 0) {
                  setState(() => _selectedTabIndex = 0);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _selectedTabIndex == 0
                      ? const Color(0xFF000080)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: _selectedTabIndex == 0
                      ? [
                          BoxShadow(
                            color: const Color(0xFF000080).withValues(alpha: 0.3),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.app_registration_rounded,
                      size: 16,
                      color: _selectedTabIndex == 0
                          ? Colors.white
                          : Colors.grey.shade700,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'രജിസ്റ്റർ ചെയ്യുക',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: _selectedTabIndex == 0
                            ? Colors.white
                            : Colors.grey.shade800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (_selectedTabIndex != 1) {
                  setState(() => _selectedTabIndex = 1);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _selectedTabIndex == 1
                      ? const Color(0xFF000080)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: _selectedTabIndex == 1
                      ? [
                          BoxShadow(
                            color: const Color(0xFF000080).withValues(alpha: 0.3),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.login_rounded,
                      size: 16,
                      color: _selectedTabIndex == 1
                          ? Colors.white
                          : Colors.grey.shade700,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'ലോഗിൻ ചെയ്യുക',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: _selectedTabIndex == 1
                            ? Colors.white
                            : Colors.grey.shade800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!FeatureToggleService.instance.isFamilyTreeEnabled) {
      return DisabledFamilyTreePlaceholder(showAppBar: !widget.hideAppBar);
    }
    return Theme(
      data: RegistrationTheme.theme(context),
      child: Scaffold(
        backgroundColor: RegistrationTheme.canvasBackground,
        appBar: widget.hideAppBar
            ? null
            : AppBar(
                title: Text(
                  _selectedTabIndex == 0
                      ? 'കുടുംബമാല രജിസ്ട്രേഷൻ'
                      : 'കുടുംബമാല ലോഗിൻ',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontSize: 18,
                  ),
                ),
                flexibleSpace: Container(
                  decoration: const BoxDecoration(
                    gradient: RegistrationTheme.navyGradient,
                  ),
                ),
                elevation: 0,
                centerTitle: true,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded,
                      color: Colors.white, size: 20),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
        body: SafeArea(
          child: Column(
            children: [
              _buildTopTabBar(),
              Expanded(
                child: _selectedTabIndex == 1
                    ? FamilyTreeLoginView(
                        onSwitchToRegister: () {
                          if (mounted) {
                            setState(() => _selectedTabIndex = 0);
                          }
                        },
                      )
                    : isFetchingExistingData
                        ? FamilyRegistrationLoadingView.fetchingData()
                        : isLoading
                            ? FamilyRegistrationLoadingView.submitting()
                            : FamilyRegistrationForm(
                                formKey: formKey,
                                rejectionReason: widget.rejectionReason,
                                personalSection: buildPersonalSection(),
                                lineageSection: buildLineageSection(),
                                birthSiblingSection: buildBirthSiblingSection(),
                                marriageChildrenSection:
                                    buildMarriageChildrenSection(),
                                submitButton: buildSubmitButton(),
                                onSwitchToLogin: () {
                                  if (mounted) {
                                    setState(() => _selectedTabIndex = 1);
                                  }
                                },
                              ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
