import 'package:flutter/material.dart';
import '../widgets/registration/family_category_helper.dart';

/// Mixin managing children list, controllers, and dynamic tharavadu synchronization
mixin FamilyRegistrationChildrenMixin {
  List<Map<String, dynamic>> childrenList = [];

  void addChild(Map<String, dynamic>? effectiveTharavadu) {
    childrenList.add({
      'name_controller': TextEditingController(),
      'phone_controller': TextEditingController(),
      'gender': 'Male',
      'dob': null,
      'time': null,
      'is_deceased': false,
      'tharavadu': effectiveTharavadu != null
          ? FamilyCategoryHelper.formatTharavaduName(effectiveTharavadu)
          : '',
      'tharavadu_id': effectiveTharavadu?['id']?.toString() ?? '',
      'tharavadu_sub_name':
          effectiveTharavadu?['sub_name']?.toString() ?? '',
    });
  }

  void removeChild(int index) {
    if (index >= 0 && index < childrenList.length) {
      (childrenList[index]['name_controller'] as TextEditingController).dispose();
      (childrenList[index]['phone_controller'] as TextEditingController?)?.dispose();
      childrenList.removeAt(index);
    }
  }

  void syncChildrenTharavadu(Map<String, dynamic>? effectiveTharavadu) {
    final tName = effectiveTharavadu != null
        ? FamilyCategoryHelper.formatTharavaduName(effectiveTharavadu)
        : '';
    final tId = effectiveTharavadu?['id']?.toString() ?? '';
    final tSub = effectiveTharavadu?['sub_name']?.toString() ?? '';

    for (var c in childrenList) {
      c['tharavadu'] = tName;
      c['tharavadu_id'] = tId;
      c['tharavadu_sub_name'] = tSub;
    }
  }

  void disposeChildrenControllers() {
    for (var c in childrenList) {
      (c['name_controller'] as TextEditingController).dispose();
      (c['phone_controller'] as TextEditingController?)?.dispose();
    }
  }
}

