import 'package:flutter/material.dart';
import 'family_husband_match_service.dart';
import '../widgets/registration/husband_match_dialog.dart';
import '../widgets/registration/family_category_helper.dart';

/// Coordinator that handles checking auto-match candidate and presenting the link dialog
class FamilyHusbandLinkCoordinator {
  static Future<void> checkAutoMatch({
    required BuildContext context,
    required bool isFemale,
    required bool isMarried,
    required String? linkedHusbandUid,
    required String wifeName,
    required String? selectedWifeTharavaduId,
    required String? selectedMotherTharavaduId,
    required Map<String, dynamic>? selectedWifeTharavadu,
    required Map<String, dynamic>? selectedMotherTharavadu,
    required String herName,
    required String phone,
    required List<Map<String, dynamic>> childrenList,
    required Set<String> skippedDocIds,
    required bool manualTrigger,
    required ValueChanged<bool> onCheckingChanged,
    required void Function(
      String husbandDocId,
      Map<String, dynamic> husbandData,
      String wifePhone,
      List<Map<String, dynamic>> extractedChildren,
    ) onConfirmLink,
  }) async {
    if (linkedHusbandUid != null) return;
    if (!isFemale || !isMarried) return;

    if (wifeName.length < 2) {
      if (manualTrigger) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ദയവായി ഭർത്താവിന്റെ പേര് നൽകുക')),
        );
      }
      return;
    }

    if (selectedWifeTharavaduId == null || selectedWifeTharavaduId.isEmpty) {
      if (manualTrigger) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('ദയവായി ഭർത്താവിന്റെ തറവാട് തിരഞ്ഞെടുക്കുക')),
        );
      }
      return;
    }

    if (selectedMotherTharavaduId == null ||
        selectedMotherTharavaduId.isEmpty) {
      if (manualTrigger) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('ദയവായി നിങ്ങളുടെ അമ്മയുടെ തറവാട് തിരഞ്ഞെടുക്കുക')),
        );
      }
      return;
    }

    if (manualTrigger) {
      skippedDocIds.clear();
    }

    onCheckingChanged(true);

    try {
      final matchResult = await FamilyHusbandMatchService.findHusbandMatch(
        enteredHusbandName: wifeName,
        husbandTharavaduIdStr: selectedWifeTharavaduId.toString(),
        husbandTharavaduName: selectedWifeTharavadu != null
            ? (selectedWifeTharavadu['name']?.toString().toLowerCase().trim() ??
                '')
            : '',
        herMotherTharavaduIdStr: selectedMotherTharavaduId.toString(),
        herMotherTharavaduName: selectedMotherTharavadu != null
            ? (selectedMotherTharavadu['name']
                    ?.toString()
                    .toLowerCase()
                    .trim() ??
                '')
            : '',
        herNameClean: herName.trim().toLowerCase(),
        skippedDocIds: skippedDocIds,
      );

      if (matchResult != null) {
        if (!context.mounted) return;
        await showMatchDialog(
          context: context,
          husbandDocId: matchResult.docId,
          husbandData: matchResult.data,
          wifeName: wifeName,
          selectedWifeTharavadu: selectedWifeTharavadu,
          selectedMotherTharavadu: selectedMotherTharavadu,
          phone: phone,
          skippedDocIds: skippedDocIds,
          onConfirmLink: onConfirmLink,
        );
      } else if (manualTrigger) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'ഈ വിവരങ്ങളുമായി പൊരുത്തപ്പെടുന്ന ഭർത്താവിന്റെ പ്രൊഫൈൽ കണ്ടെത്തിയില്ല'),
          ),
        );
      }
    } catch (e) {
      debugPrint('Auto-matching check error: $e');
    } finally {
      onCheckingChanged(false);
    }
  }

  static Future<void> showMatchDialog({
    required BuildContext context,
    required String husbandDocId,
    required Map<String, dynamic> husbandData,
    required String wifeName,
    required Map<String, dynamic>? selectedWifeTharavadu,
    required Map<String, dynamic>? selectedMotherTharavadu,
    required String phone,
    required Set<String> skippedDocIds,
    required void Function(
      String husbandDocId,
      Map<String, dynamic> husbandData,
      String wifePhone,
      List<Map<String, dynamic>> extractedChildren,
    ) onConfirmLink,
  }) async {
    final husbandName = husbandData['full_name'] ?? wifeName;
    final husbandTharavadu = husbandData['mother_tharavadu_name'] ??
        husbandData['panthi_tharavadu'] ??
        husbandData['bandhu_tharavadu'] ??
        (selectedWifeTharavadu != null
            ? FamilyCategoryHelper.formatTharavaduName(selectedWifeTharavadu)
            : '');

    final initialWifePhone = phone.isNotEmpty
        ? phone
        : (husbandData['wife_phone']?.toString() ?? '');

    await HusbandMatchDialog.show(
      context: context,
      husbandDocId: husbandDocId,
      husbandData: husbandData,
      husbandName: husbandName,
      husbandTharavadu: husbandTharavadu,
      initialWifePhone: initialWifePhone,
      onSkip: () {
        skippedDocIds.add(husbandDocId);
        Navigator.of(context).pop();
      },
      onConfirmLink: (wifePhone) async {
        final messenger = ScaffoldMessenger.of(context);
        final nav = Navigator.of(context);

        try {
          final defaultTharavaduName = selectedMotherTharavadu != null
              ? FamilyCategoryHelper.formatTharavaduName(selectedMotherTharavadu)
              : '';
          final defaultTharavaduId =
              selectedMotherTharavadu?['id']?.toString() ?? '';
          final defaultTharavaduSubName =
              selectedMotherTharavadu?['sub_name']?.toString() ?? '';

          final extractedChildren =
              FamilyHusbandMatchService.extractChildrenFromHusbandData(
            husbandData: husbandData,
            defaultTharavaduName: defaultTharavaduName,
            defaultTharavaduId: defaultTharavaduId,
            defaultTharavaduSubName: defaultTharavaduSubName,
          );

          onConfirmLink(
            husbandDocId,
            husbandData,
            wifePhone,
            extractedChildren,
          );

          nav.pop();
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                  'ഭർത്താവ് $husbandName-ന്റെ കുടുംബവുമായി വിജയകരമായി ബന്ധിപ്പിച്ചു!'),
              backgroundColor: Colors.green.shade700,
            ),
          );
        } catch (err) {
          messenger.showSnackBar(
            SnackBar(
              content: Text('ലിങ്ക് ചെയ്യുന്നതിൽ തടസ്സം: $err'),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
    );
  }
}

