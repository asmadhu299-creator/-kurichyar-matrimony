import 'package:flutter/material.dart';

/// യൂസറുടെ വയസ്സും ജെൻഡറും അനുസരിച്ച് പ്രായപരിധി ഓട്ടോമാറ്റിക് ആയി സെറ്റ് ചെയ്യുന്ന ഫങ്ഷൻ
RangeValues calculateAgeRange(int userAge, String userGender) {
  double minAge;
  double maxAge;

  final isMale = userGender.trim().toLowerCase() == 'male';

  if (isMale) {
    // ആൺകുട്ടിയാണ് (ഉദാഹരണത്തിന് 33 വയസ്സ്) എങ്കിൽ:
    // പങ്കാളിയുടെ വയസ്സ് തന്നേക്കാൾ കുറവായിരിക്കണം (ഉദാ: 25 മുതൽ 33 വരെ)
    minAge = (userAge - 8).toDouble();
    maxAge = userAge.toDouble(); // തന്റേതുപോലെ അല്ലെങ്കിൽ താഴേക്ക്
    if (minAge < 18) minAge = 18;
    if (maxAge < 18) maxAge = 18;
  } else {
    // പെൺകുട്ടിയാണ് (ഉദാഹരണത്തിന് 33 വയസ്സ്) എങ്കിൽ:
    // പങ്കാളിയുടെ വയസ്സ് തന്നേക്കാൾ കൂടുതലായിരിക്കണം (ഉദാ: 33 മുതൽ 36/40 വരെ)
    minAge = userAge.toDouble();
    maxAge = (userAge + 7).toDouble(); // 3 വയസ്സ് മുതൽ മുകളിലേക്ക്
    if (minAge < 18) minAge = 18;
    if (maxAge > 60) maxAge = 60;
  }

  // കുറഞ്ഞ പരിധി 18-ൽ താഴെ പോകാതിരിക്കാനും കൂടിയ പരിധി 60 കവിയാതിരിക്കാനും
  if (minAge < 18) minAge = 18;
  if (maxAge > 60) maxAge = 60;

  // സ്ലൈഡറിൽ min > max ആവാതിരിക്കാൻ (RangeSlider values.start <= values.end സുരക്ഷ)
  if (minAge > maxAge) {
    minAge = maxAge;
  }

  return RangeValues(minAge, maxAge);
}

/// calculateAgePreference അപരനാമം (Backward compatibility)
RangeValues calculateAgePreference(int userAge, String userGender) =>
    calculateAgeRange(userAge, userGender);
