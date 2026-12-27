import 'package:flutter/material.dart';
import '../../../core/models/models.dart';

/// Displays complete Matrimony registration details (Personal, Location, Education, Career, Bio)
/// inside KM's Admin/Agent profile review card.
class ProfileReviewDetailsSection extends StatelessWidget {
  final UserProfile profile;
  const ProfileReviewDetailsSection({super.key, required this.profile});

  @override
  Widget build(BuildContext context) {
    final raw = profile.rawProfileData ?? const <String, dynamic>{};
    String val(dynamic primary, List<String> keys) {
      if (primary != null && primary.toString().trim().isNotEmpty) {
        return primary.toString().trim();
      }
      for (final k in keys) {
        final v = raw[k]?.toString().trim() ?? '';
        if (v.isNotEmpty && v != 'null') return v;
      }
      return 'N/A';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 32),
        _header('Personal, Physical & Location Details'),
        _row('House Name', val(profile.houseName, const ['house_name', 'houseName'])),
        _row('Tharavadu', val(profile.tharavadu, const ['primary_tharavadu', 'tharavadu'])),
        _row('District / Taluk', '${val(profile.district, const ['district'])} / ${val(profile.taluk, const ['taluk'])}'),
        _row('Panchayath / PIN', '${val(profile.panchayath, const ['panchayath', 'grama_panchayath'])} • ${val(profile.pincode, const ['pincode'])}'),
        _row('DIGIPIN', val(profile.digipin, const ['digipin'])),
        _row('Height / Blood', '${val(profile.heightCm, const ['height', 'height_cm'])} cm • ${val(raw['blood_group'], const ['bloodGroup'])}'),
        _row('Marital Status', profile.maritalStatus.name.toUpperCase()),
        const Divider(height: 32),
        _header('Education, Career & Bio'),
        _row('Education', val(profile.educationLevel, const ['education_level', 'educationLevel', 'education'])),
        _row('Career / Job', '${val(raw['career_sector'], const ['careerSector'])} • ${val(profile.job, const ['job', 'career', 'occupation'])}'),
        _row('Partner Age Pref', '${raw['pref_age_min'] ?? 20} - ${raw['pref_age_max'] ?? 50} Yrs'),
        _row('About Me', val(profile.bio, const ['bio', 'about'])),
      ],
    );
  }

  Widget _header(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(t, style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.indigo.shade900)),
      );

  Widget _row(String l, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final label = Text(l, style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.black54));
            final value = Text(v, style: const TextStyle(fontWeight: FontWeight.w500));
            if (constraints.maxWidth < 360) {
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [label, value]);
            }
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 130, child: label), Expanded(child: value),
            ]);
          },
        ),
      );
}
