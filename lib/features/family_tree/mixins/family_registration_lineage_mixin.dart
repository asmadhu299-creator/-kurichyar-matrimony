import 'dart:async';
import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/clan_feed/tharavadu_list.dart';
import '../widgets/registration/family_category_helper.dart';
import '../widgets/registration/family_registration_dialogs.dart';

/// Mixin managing father/mother lineage tharavadu selection and moiety validation
mixin FamilyRegistrationLineageMixin {
  List<Map<String, dynamic>> tharavaduList = [];
  bool isLoadingTharavadu = true;
  StreamSubscription? tharavaduSub;

  String? selectedFatherTharavaduId;
  String? selectedMotherTharavaduId;

  Map<String, dynamic>? get selectedFatherTharavadu {
    if (selectedFatherTharavaduId == null) return null;
    try {
      final res = tharavaduList.firstWhere(
        (t) => t['id']?.toString() == selectedFatherTharavaduId,
      );
      return res.isNotEmpty ? res : null;
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic>? get selectedMotherTharavadu {
    if (selectedMotherTharavaduId == null) return null;
    try {
      final res = tharavaduList.firstWhere(
        (t) => t['id']?.toString() == selectedMotherTharavaduId,
      );
      return res.isNotEmpty ? res : null;
    } catch (_) {
      return null;
    }
  }

  void validateMoietySelection(BuildContext context) {
    if (selectedFatherTharavadu == null || selectedMotherTharavadu == null) {
      return;
    }
    final String fatherTharavaduName =
        FamilyCategoryHelper.formatTharavaduName(selectedFatherTharavadu ?? {});
    final String motherTharavaduName =
        FamilyCategoryHelper.formatTharavaduName(selectedMotherTharavadu ?? {});

    if (fatherTharavaduName.isNotEmpty &&
        motherTharavaduName.isNotEmpty &&
        fatherTharavaduName == motherTharavaduName &&
        !motherTharavaduName.contains('മറ്റ്')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('അമ്മയുടെയും അച്ഛന്റെയും തറവാട് ഒന്നാവാൻ പാടില്ല'),
        ),
      );
      return;
    }

    final String fatherCat =
        FamilyCategoryHelper.getCategory(selectedFatherTharavadu);
    final String motherCat =
        FamilyCategoryHelper.getCategory(selectedMotherTharavadu);

    if (fatherCat.isNotEmpty && motherCat.isNotEmpty) {
      final validation =
          FamilyCategoryHelper.validateParentsCategory(fatherCat, motherCat);
      if (validation['isValid'] != true) {
        FamilyRegistrationDialogs.showCategoryMismatchDialog(
            context, validation['message']?.toString() ?? '');
      }
    }
  }

  void startTharavaduSubscription({
    required VoidCallback onUpdate,
  }) {
    try {
      final uniqueList = FamilyCategoryHelper.parseRawTharavaduList(
          TharavaduService.tharavadList);
      tharavaduList = uniqueList;
      isLoadingTharavadu = false;
      onUpdate();

      tharavaduSub =
          TharavaduService.instance.liveRawListStream.listen((list) {
        tharavaduList = FamilyCategoryHelper.parseRawTharavaduList(list);
        isLoadingTharavadu = false;
        onUpdate();
      }, onError: (e) {
        debugPrint('[FamilyRegistrationLineageMixin] Stream error: $e');
      });
    } catch (e) {
      debugPrint('[FamilyRegistrationLineageMixin] error: $e');
    }
  }

  void cancelTharavaduSubscription() {
    tharavaduSub?.cancel();
    tharavaduSub = null;
  }
}

