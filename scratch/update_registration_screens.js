const fs = require('fs');

// 1. smart_tharavadu_registration_screen.dart
let smartPath = 'lib/features/registration/smart_tharavadu_registration_screen.dart';
let smart = fs.readFileSync(smartPath, 'utf8');

if (!smart.includes('final TextEditingController ageController = TextEditingController();')) {
  smart = smart.replace(
    '  final TextEditingController _dobController = TextEditingController();',
    '  final TextEditingController _dobController = TextEditingController();\n  final TextEditingController ageController = TextEditingController();'
  );

  smart = smart.replace(
    '    _dobController.dispose();',
    '    _dobController.dispose();\n    ageController.dispose();'
  );

  smart = smart.replace(
    `      setState(() {
        _selectedDob = picked;
        _dobController.text = DateFormat('dd/MM/yyyy').format(picked);
      });`,
    `      setState(() {
        _selectedDob = picked;
        _dobController.text = DateFormat('dd/MM/yyyy').format(picked);
        ageController.text = (now.year - picked.year).toString();
      });`
  );

  // Add dedicated TextFormField after Date of Birth
  const smartDobField = `                              validator: (val) =>
                                  val == null || val.trim().isEmpty
                                      ? 'ദയവായി ജനന തീയതി തിരഞ്ഞെടുക്കുക'
                                      : null,
                            ),
                            const SizedBox(height: 14),`;

  const smartAgeField = `                              validator: (val) =>
                                  val == null || val.trim().isEmpty
                                      ? 'ദയവായി ജനന തീയതി തിരഞ്ഞെടുക്കുക'
                                      : null,
                            ),
                            const SizedBox(height: 14),

                            // 2. Age Input / Display Field on Profile Registration Page
                            // Add a dedicated TextFormField for age to ensure users can input/update age easily
                            TextFormField(
                              controller: ageController,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'വയസ്സ് (Age)',
                                hintText: 'നിങ്ങളുടെ വയസ്സ് നൽകുക',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'ദയവായി വയസ്സ് നൽകുക';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),`;

  smart = smart.replace(smartDobField, smartAgeField);

  // Include age in payload
  smart = smart.replace(
    `        'dob_formatted': DateFormat('dd/MM/yyyy').format(_selectedDob!),`,
    `        'dob_formatted': DateFormat('dd/MM/yyyy').format(_selectedDob!),\n        'age': int.tryParse(ageController.text.trim()) ?? (DateTime.now().year - _selectedDob!.year),`
  );

  fs.writeFileSync(smartPath, smart, 'utf8');
  console.log('Updated smart_tharavadu_registration_screen.dart');
}

// 2. community_registration_screen.dart
let commPath = 'lib/features/registration/community_registration_screen.dart';
let comm = fs.readFileSync(commPath, 'utf8');

if (!comm.includes('final TextEditingController ageController = TextEditingController();')) {
  comm = comm.replace(
    '  final TextEditingController _phoneController = TextEditingController();',
    '  final TextEditingController _phoneController = TextEditingController();\n  final TextEditingController ageController = TextEditingController();'
  );

  comm = comm.replace(
    '    _phoneController.dispose();',
    '    _phoneController.dispose();\n    ageController.dispose();'
  );

  // Add dedicated TextFormField in community registration under personal details
  const commPhoneField = `                        validator: (val) => val == null || val.length < 10
                            ? 'സാധുവായ ഫോൺ നമ്പർ നൽകുക'
                            : null,
                      ),`;

  const commAgeField = `                        validator: (val) => val == null || val.length < 10
                            ? 'സാധുവായ ഫോൺ നമ്പർ നൽകുക'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      // 2. Age Input / Display Field on Profile Registration Page
                      // Add a dedicated TextFormField for age to ensure users can input/update age easily
                      TextFormField(
                        controller: ageController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'വയസ്സ് (Age)',
                          hintText: 'നിങ്ങളുടെ വയസ്സ് നൽകുക',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'ദയവായി വയസ്സ് നൽകുക';
                          }
                          return null;
                        },
                      ),`;

  comm = comm.replace(commPhoneField, commAgeField);

  comm = comm.replace(
    `        'gender': selectedGender ?? 'male',`,
    `        'gender': selectedGender ?? 'male',\n        'age': int.tryParse(ageController.text.trim()) ?? 24,`
  );

  fs.writeFileSync(commPath, comm, 'utf8');
  console.log('Updated community_registration_screen.dart');
}

