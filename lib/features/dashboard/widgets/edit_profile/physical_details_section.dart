import 'package:flutter/material.dart';

class PhysicalDetailsSection extends StatelessWidget {
  final TextEditingController fatherNameController;
  final bool isFatherDeceased;
  final ValueChanged<bool?> onFatherDeceasedChanged;
  final TextEditingController motherNameController;
  final bool isMotherDeceased;
  final ValueChanged<bool?> onMotherDeceasedChanged;
  final TextEditingController houseNameController;
  final TextEditingController heightController;
  final TextEditingController weightController;
  final TextEditingController bloodGroupController;
  final TextEditingController physicalStatusController;

  const PhysicalDetailsSection({
    super.key,
    required this.fatherNameController,
    required this.isFatherDeceased,
    required this.onFatherDeceasedChanged,
    required this.motherNameController,
    required this.isMotherDeceased,
    required this.onMotherDeceasedChanged,
    required this.houseNameController,
    required this.heightController,
    required this.weightController,
    required this.bloodGroupController,
    required this.physicalStatusController,
  });

  InputDecoration _buildInputDecoration(
    BuildContext context,
    String labelMl,
    String labelEn,
    IconData icon,
  ) {
    final isMl = Localizations.localeOf(context).languageCode.toLowerCase() == 'ml';
    return InputDecoration(
      labelText: isMl ? labelMl : labelEn,
      prefixIcon: Icon(icon, color: const Color(0xFFD4AF37)),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFD4AF37), width: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMl = Localizations.localeOf(context).languageCode.toLowerCase() == 'ml';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Family Status (Deceased Checkboxes only - Names handled in locked upper section)
        Text(
          isMl ? 'കുടുംബ പശ്ചാത്തലം' : 'FAMILY DETAILS',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Color(0xFF5C3E00),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Checkbox(
                  value: isFatherDeceased,
                  onChanged: onFatherDeceasedChanged,
                  activeColor: const Color(0xFF000080),
                ),
                Text(
                  isMl ? 'അച്ഛൻ അന്തരിച്ചു' : 'Father Late (Deceased)',
                  style: const TextStyle(fontSize: 13, color: Colors.black87),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Checkbox(
                  value: isMotherDeceased,
                  onChanged: onMotherDeceasedChanged,
                  activeColor: const Color(0xFF000080),
                ),
                Text(
                  isMl ? 'അമ്മ അന്തരിച്ചു' : 'Mother Late (Deceased)',
                  style: const TextStyle(fontSize: 13, color: Colors.black87),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Physical Attributes
        Text(
          isMl ? 'ശാരീരിക വിവരങ്ങൾ' : 'PHYSICAL DETAILS',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Color(0xFF5C3E00),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: heightController,
                decoration: _buildInputDecoration(
                  context,
                  'ഉയരം (cm)',
                  'Height (cm)',
                  Icons.height,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: weightController,
                decoration: _buildInputDecoration(
                  context,
                  'ഭാരം (kg)',
                  'Weight (kg)',
                  Icons.monitor_weight,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: bloodGroupController,
                decoration: _buildInputDecoration(
                  context,
                  'രക്ത ഗ്രൂപ്പ്',
                  'Blood Group',
                  Icons.bloodtype,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: physicalStatusController,
                decoration: _buildInputDecoration(
                  context,
                  'ശാരീരിക അവസ്ഥ',
                  'Physical Status',
                  Icons.fitness_center,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
