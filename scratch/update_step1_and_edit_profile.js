const fs = require('fs');

// 1. registration_state_mixin.dart
const mixinPath = 'lib/features/registration/registration_state_mixin.dart';
let mixin = fs.readFileSync(mixinPath, 'utf8');

if (!mixin.includes('final ageController = TextEditingController();')) {
  mixin = mixin.replace(
    '  final _dobDayController = TextEditingController(),',
    '  final ageController = TextEditingController();\n  final _dobDayController = TextEditingController(),'
  );

  mixin = mixin.replace(
    `        setState(() {
          _exactAge = DateTime.now().year - y;
          _updateAutoAgePreference();
        });`,
    `        setState(() {
          _exactAge = DateTime.now().year - y;
          ageController.text = _exactAge.toString();
          _updateAutoAgePreference();
        });`
  );

  mixin = mixin.replace(
    '      _dobDayController,\n      _dobMonthController,\n      _dobYearController,',
    '      ageController,\n      _dobDayController,\n      _dobMonthController,\n      _dobYearController,'
  );

  fs.writeFileSync(mixinPath, mixin, 'utf8');
  console.log('Updated registration_state_mixin.dart');
}

// 2. step1_basic_info.dart
const step1Path = 'lib/features/registration/widgets/step1_basic_info.dart';
let step1 = fs.readFileSync(step1Path, 'utf8');

if (!step1.includes('final TextEditingController? ageController;')) {
  step1 = step1.replace(
    '  final TextEditingController dobDayController;',
    '  final TextEditingController? ageController;\n  final TextEditingController dobDayController;'
  );

  step1 = step1.replace(
    '    required this.dobDayController,',
    '    this.ageController,\n    required this.dobDayController,'
  );

  const step1Target = `                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    widget.exactAge != null
                        ? 'Age: \${widget.exactAge}'
                        : 'Age: --',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ],
            ),`;

  const step1Replacement = `                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    widget.exactAge != null
                        ? 'Age: \${widget.exactAge}'
                        : 'Age: --',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // 2. Age Input / Display Field on Profile Registration Page
            // Add a dedicated TextFormField for age to ensure users can input/update age easily
            TextFormField(
              controller: widget.ageController,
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

  step1 = step1.replace(step1Target, step1Replacement);
  fs.writeFileSync(step1Path, step1, 'utf8');
  console.log('Updated step1_basic_info.dart');
}

// 3. registration_wizard.dart
const wizPath = 'lib/features/registration/registration_wizard.dart';
let wiz = fs.readFileSync(wizPath, 'utf8');

if (!wiz.includes('ageController: ageController,')) {
  wiz = wiz.replace(
    '          dobDayController: _dobDayController,',
    '          ageController: ageController,\n          dobDayController: _dobDayController,'
  );
  fs.writeFileSync(wizPath, wiz, 'utf8');
  console.log('Updated registration_wizard.dart');
}

// 4. personal_details_section.dart
const pdsPath = 'lib/features/dashboard/widgets/edit_profile/personal_details_section.dart';
let pds = fs.readFileSync(pdsPath, 'utf8');

const pdsTarget = `            Expanded(
              child: TextFormField(
                controller: ageController,
                readOnly: true,
                decoration: _buildInputDecoration(
                  'Age (Locked)',
                  Icons.lock,
                  isReadOnly: true,
                ),
              ),
            ),`;

const pdsReplacement = `            Expanded(
              child: TextFormField(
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
            ),`;

if (pds.includes(pdsTarget)) {
  pds = pds.replace(pdsTarget, pdsReplacement);
  fs.writeFileSync(pdsPath, pds, 'utf8');
  console.log('Updated personal_details_section.dart');
}

