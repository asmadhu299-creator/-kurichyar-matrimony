const fs = require('fs');
const path = require('path');

// 1. Update user_family_details.dart
const familyDetailsPath = 'lib/core/models/profile/user_family_details.dart';
let familyDetails = fs.readFileSync(familyDetailsPath, 'utf8');

if (!familyDetails.includes('final String? spouseName;')) {
  familyDetails = familyDetails.replace(
    '  final String? motherName;\r\n  final bool isFatherDeceased;',
    '  final String? motherName;\r\n  final String? spouseName;\r\n  final bool isFatherDeceased;'
  ).replace(
    '  final String? motherName;\n  final bool isFatherDeceased;',
    '  final String? motherName;\n  final String? spouseName;\n  final bool isFatherDeceased;'
  );

  familyDetails = familyDetails.replace(
    '    this.motherName,\r\n    this.isFatherDeceased = false,',
    '    this.motherName,\r\n    this.spouseName,\r\n    this.isFatherDeceased = false,'
  ).replace(
    '    this.motherName,\n    this.isFatherDeceased = false,',
    '    this.motherName,\n    this.spouseName,\n    this.isFatherDeceased = false,'
  );

  familyDetails = familyDetails.replace(
    "      motherName: row['mother_name']?.toString() ?? row['motherName']?.toString(),",
    "      motherName: row['mother_name']?.toString() ?? row['motherName']?.toString(),\n      spouseName: row['spouse_name']?.toString() ?? row['spouseName']?.toString() ?? row['wife_name']?.toString() ?? row['husband_name']?.toString(),"
  );

  familyDetails = familyDetails.replace(
    "      'mother_name': motherName,",
    "      'mother_name': motherName,\n      'spouse_name': spouseName,"
  );

  familyDetails = familyDetails.replace(
    '    String? motherName,\r\n    bool? isFatherDeceased,',
    '    String? motherName,\r\n    String? spouseName,\r\n    bool? isFatherDeceased,'
  ).replace(
    '    String? motherName,\n    bool? isFatherDeceased,',
    '    String? motherName,\n    String? spouseName,\n    bool? isFatherDeceased,'
  );

  familyDetails = familyDetails.replace(
    '      motherName: motherName ?? this.motherName,\r\n      isFatherDeceased: isFatherDeceased ?? this.isFatherDeceased,',
    '      motherName: motherName ?? this.motherName,\r\n      spouseName: spouseName ?? this.spouseName,\r\n      isFatherDeceased: isFatherDeceased ?? this.isFatherDeceased,'
  ).replace(
    '      motherName: motherName ?? this.motherName,\n      isFatherDeceased: isFatherDeceased ?? this.isFatherDeceased,',
    '      motherName: motherName ?? this.motherName,\n      spouseName: spouseName ?? this.spouseName,\n      isFatherDeceased: isFatherDeceased ?? this.isFatherDeceased,'
  );

  fs.writeFileSync(familyDetailsPath, familyDetails, 'utf8');
  console.log('Updated user_family_details.dart');
}

// 2. Update user_profile_compatibility.dart
const compatPath = 'lib/core/models/profile/user_profile_compatibility.dart';
let compat = fs.readFileSync(compatPath, 'utf8');
if (!compat.includes('String? get spouseName =>')) {
  compat = compat.replace(
    "  String? get motherName => familyDetails.motherName;\n",
    "  String? get motherName => familyDetails.motherName;\n  String? get spouseName => familyDetails.spouseName;\n"
  ).replace(
    "  String? get motherName => familyDetails.motherName;\r\n",
    "  String? get motherName => familyDetails.motherName;\r\n  String? get spouseName => familyDetails.spouseName;\r\n"
  );
  fs.writeFileSync(compatPath, compat, 'utf8');
  console.log('Updated user_profile_compatibility.dart');
}

