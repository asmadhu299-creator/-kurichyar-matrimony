import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/models/models.dart';
import '../../../clan_feed/tharavadu_list.dart';

class AdminRequestDialog {
  /// Resolves the request_type for admin change approval
  static String getRequestType(String fieldName) {
    final lower = fieldName.toLowerCase();
    if (lower.contains('gender') || fieldName.contains('ലിംഗ')) {
      return 'gender_change';
    } else if (lower.contains('tharavad') || fieldName.contains('തറവാട്')) {
      return 'tharavadu_change';
    } else if (lower.contains('dob') || lower.contains('birth') || fieldName.contains('ജനന') || fieldName.contains('വയസ്സ്')) {
      return 'dob_change';
    }
    return 'field_change';
  }

  static void show(
    BuildContext context,
    UserProfile user,
    VoidCallback onRefresh,
    TextEditingController nameController,
    TextEditingController dobController,
    Gender? selectedGender,
    int? selectedFatherClanId,
    int? selectedMotherClanId, {
    String initialField = 'Full Name',
  }) {
    String selectedField = initialField;
    final newValueController = TextEditingController();
    String? selectedClanValue;
    String? selectedFatherClan;
    String? selectedMotherClan;
    String? selectedGenderValue = selectedGender == Gender.male ? 'Female' : 'Male';
    String errorMessage = '';
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (bottomCtx, setModalState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(
                  left: 24,
                  right: 24,
                  top: 24,
                  bottom: MediaQuery.of(bottomCtx).viewInsets.bottom + 24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.lock_reset, color: Color(0xFF000080)),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'അഡ്മിൻ മാറ്റത്തിനായി അപേക്ഷിക്കുക',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF5C3E00),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(bottomCtx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'തിരുത്താൻ ആഗ്രഹിക്കുന്ന ലോക്ക് ചെയ്ത ഫീൽഡ് തിരഞ്ഞെടുത്ത് പുതിയ വിവരങ്ങൾ നൽകുക.',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    const SizedBox(height: 16),

                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: selectedField,
                      decoration: _buildInputDecoration(
                        'തിരുത്തേണ്ട ഫീൽഡ് (Field to Edit)',
                        Icons.list,
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Full Name',
                          child: Text(
                            'Full Name (മുഴുവൻ പേര്)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Date of Birth & Age',
                          child: Text(
                            'Date of Birth & Age (ജനന തീയതി & വയസ്സ്)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Gender',
                          child: Text(
                            'Gender (ലിംഗം)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Tharavadu / Clan',
                          child: Text(
                            'Tharavadu / Clan (തറവാട് / കുലം)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Father\'s Tharavad',
                          child: Text(
                            'Father\'s Tharavad (പിതാവിന്റെ തറവാട്)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Mother\'s Tharavad',
                          child: Text(
                            'Mother\'s Tharavad (മാതാവിന്റെ തറവാട്)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Both Tharavads',
                          child: Text(
                            'Both Tharavads (രണ്ട് തറവാടുകളും മാറ്റാൻ)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() {
                            selectedField = val;
                            newValueController.clear();
                            selectedClanValue = null;
                            selectedFatherClan = null;
                            selectedMotherClan = null;
                            errorMessage = '';
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),

                    if (selectedField == 'Full Name') ...[
                      TextFormField(
                        controller: newValueController,
                        textCapitalization: TextCapitalization.words,
                        decoration: _buildInputDecoration(
                          'പുതിയ പേര് (Proposed Name)',
                          Icons.person,
                        ),
                        onChanged: (_) =>
                            setModalState(() => errorMessage = ''),
                      ),
                    ] else if (selectedField == 'Gender') ...[
                      DropdownButtonFormField<String>(
                        initialValue: selectedGenderValue,
                        decoration: _buildInputDecoration(
                          'പുതിയ ലിംഗം (Proposed Gender)',
                          Icons.wc,
                        ),
                        items: const [
                          DropdownMenuItem(value: 'Male', child: Text('Male')),
                          DropdownMenuItem(
                            value: 'Female',
                            child: Text('Female'),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setModalState(() {
                              selectedGenderValue = val;
                              errorMessage = '';
                            });
                          }
                        },
                      ),
                    ] else if (selectedField == 'Date of Birth & Age') ...[
                      InkWell(
                        onTap: () async {
                          setModalState(() => errorMessage = '');
                          final picked = await showDatePicker(
                            context: bottomCtx,
                            initialDate: DateTime(1998, 1, 1),
                            firstDate: DateTime(1940),
                            lastDate: DateTime.now().subtract(
                              const Duration(days: 365 * 18),
                            ),
                          );
                          if (picked != null) {
                            setModalState(() {
                              newValueController.text =
                                  '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                            });
                          }
                        },
                        child: IgnorePointer(
                          child: TextFormField(
                            controller: newValueController,
                            decoration: _buildInputDecoration(
                              'പുതിയ ജനന തീയതി (Select Proposed DOB)',
                              Icons.calendar_today,
                            ),
                          ),
                        ),
                      ),
                    ] else if (selectedField == 'Father\'s Tharavad') ...[
                      // അച്ഛന്റെ തറവാട് ഡ്രോപ്പ്ഡൗൺ (റീഫ്രഷ് ബട്ടൺ ഒഴിവാക്കിയത്)
                      StreamBuilder<List<Clan>>(
                        stream: TharavaduService.staticLiveClansStream,
                        initialData: TharavaduService.allClans,
                        builder: (context, snapshot) {
                          final rawClans = (snapshot.data ?? TharavaduService.allClans)
                              .where((c) => c.isActive && c.id != 9999);
                          final seenLabels = <String>{};
                          final clans = rawClans.where((c) => seenLabels.add(c.displayLabel)).toList();
                          final safeFather = clans.any((c) => c.displayLabel == selectedFatherClan)
                              ? selectedFatherClan
                              : clans.cast<Clan?>().firstWhere(
                                  (c) => c?.name == selectedFatherClan || c?.displayLabel == selectedFatherClan,
                                  orElse: () => null,
                                )?.displayLabel;

                          return DropdownButtonFormField<String>(
                            key: ValueKey('admin_father_${safeFather ?? "none"}_${clans.length}_${clans.hashCode}'),
                            isExpanded: true,
                            initialValue: safeFather,
                            decoration: _buildInputDecoration(
                              'അച്ഛന്റെ ഗോത്രം / തറവാട് (Father\'s Tharavad)',
                              Icons.family_restroom,
                            ),
                            items: clans.map((c) {
                              return DropdownMenuItem(
                                value: c.displayLabel,
                                child: Text(
                                  c.displayLabel,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setModalState(() {
                                  selectedFatherClan = val;
                                  selectedClanValue = val;
                                  errorMessage = '';
                                });
                              }
                            },
                          );
                        },
                      ),
                    ] else if (selectedField == 'Mother\'s Tharavad' || selectedField == 'Tharavadu / Clan') ...[
                      // അമ്മയുടെ തറവാട് / സ്വന്തം കുലം ഡ്രോപ്പ്ഡൗൺ (റീഫ്രഷ് ബട്ടൺ ഒഴിവാക്കിയത്)
                      StreamBuilder<List<Clan>>(
                        stream: TharavaduService.staticLiveClansStream,
                        initialData: TharavaduService.allClans,
                        builder: (context, snapshot) {
                          final rawClans = (snapshot.data ?? TharavaduService.allClans)
                              .where((c) => c.isActive && c.id != 9999);
                          final seenLabels = <String>{};
                          final clans = rawClans.where((c) => seenLabels.add(c.displayLabel)).toList();
                          final safeMother = clans.any((c) => c.displayLabel == selectedMotherClan)
                              ? selectedMotherClan
                              : clans.cast<Clan?>().firstWhere(
                                  (c) => c?.name == selectedMotherClan || c?.displayLabel == selectedMotherClan,
                                  orElse: () => null,
                                )?.displayLabel;

                          return DropdownButtonFormField<String>(
                            key: ValueKey('admin_mother_${safeMother ?? "none"}_${clans.length}_${clans.hashCode}'),
                            isExpanded: true,
                            initialValue: safeMother,
                            decoration: _buildInputDecoration(
                              'അമ്മയുടെ ഗോത്രം / തറവാട് (Mother\'s Tharavad)',
                              Icons.family_restroom,
                            ),
                            items: clans.map((c) {
                              return DropdownMenuItem(
                                value: c.displayLabel,
                                child: Text(
                                  c.displayLabel,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setModalState(() {
                                  selectedMotherClan = val;
                                  selectedClanValue = val;
                                  errorMessage = '';
                                });
                              }
                            },
                          );
                        },
                      ),
                    ] else if (selectedField == 'Both Tharavads') ...[
                      // അച്ഛന്റെ തറവാട് ഡ്രോപ്പ്ഡൗൺ (റീഫ്രഷ് ബട്ടൺ ഒഴിവാക്കിയത്)
                      StreamBuilder<List<Clan>>(
                        stream: TharavaduService.staticLiveClansStream,
                        initialData: TharavaduService.allClans,
                        builder: (context, snapshot) {
                          final rawClans = (snapshot.data ?? TharavaduService.allClans)
                              .where((c) => c.isActive && c.id != 9999);
                          final seenLabels = <String>{};
                          final clans = rawClans.where((c) => seenLabels.add(c.displayLabel)).toList();
                          final safeFather = clans.any((c) => c.displayLabel == selectedFatherClan)
                              ? selectedFatherClan
                              : clans.cast<Clan?>().firstWhere(
                                  (c) => c?.name == selectedFatherClan || c?.displayLabel == selectedFatherClan,
                                  orElse: () => null,
                                )?.displayLabel;

                          return DropdownButtonFormField<String>(
                            key: ValueKey('admin_both_father_${safeFather ?? "none"}_${clans.length}_${clans.hashCode}'),
                            isExpanded: true,
                            initialValue: safeFather,
                            decoration: _buildInputDecoration(
                              'അച്ഛന്റെ ഗോത്രം / തറവാട് (Father\'s Tharavad)',
                              Icons.family_restroom,
                            ),
                            items: clans.map((c) {
                              return DropdownMenuItem(
                                value: c.displayLabel,
                                child: Text(
                                  c.displayLabel,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setModalState(() {
                                  selectedFatherClan = val;
                                  errorMessage = '';
                                });
                              }
                            },
                          );
                        },
                      ),

                      const SizedBox(height: 16),

                      // അമ്മയുടെ തറവാട് ഡ്രോപ്പ്ഡൗൺ (റീഫ്രഷ് ബട്ടൺ ഒഴിവാക്കിയത്)
                      StreamBuilder<List<Clan>>(
                        stream: TharavaduService.staticLiveClansStream,
                        initialData: TharavaduService.allClans,
                        builder: (context, snapshot) {
                          final rawClans = (snapshot.data ?? TharavaduService.allClans)
                              .where((c) => c.isActive && c.id != 9999);
                          final seenLabels = <String>{};
                          final clans = rawClans.where((c) => seenLabels.add(c.displayLabel)).toList();
                          final safeMother = clans.any((c) => c.displayLabel == selectedMotherClan)
                              ? selectedMotherClan
                              : clans.cast<Clan?>().firstWhere(
                                  (c) => c?.name == selectedMotherClan || c?.displayLabel == selectedMotherClan,
                                  orElse: () => null,
                                )?.displayLabel;

                          return DropdownButtonFormField<String>(
                            key: ValueKey('admin_both_mother_${safeMother ?? "none"}_${clans.length}_${clans.hashCode}'),
                            isExpanded: true,
                            initialValue: safeMother,
                            decoration: _buildInputDecoration(
                              'അമ്മയുടെ ഗോത്രം / തറവാട് (Mother\'s Tharavad)',
                              Icons.family_restroom,
                            ),
                            items: clans.map((c) {
                              return DropdownMenuItem(
                                value: c.displayLabel,
                                child: Text(
                                  c.displayLabel,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setModalState(() {
                                  selectedMotherClan = val;
                                  errorMessage = '';
                                });
                              }
                            },
                          );
                        },
                      ),
                    ],

                    const SizedBox(height: 12),

                    if (errorMessage.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: Colors.red,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                errorMessage,
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    ElevatedButton.icon(
                      icon: isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.send, color: Colors.white),
                      label: Text(
                        isSubmitting
                            ? 'സമർപ്പിക്കുന്നു...'
                            : 'അപേക്ഷ സമർപ്പിക്കുക (Submit Request)',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF000080),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              String finalVal = newValueController.text.trim();
                              if (selectedField == 'Gender') {
                                finalVal = selectedGenderValue ?? 'Male';
                              } else if (selectedField == 'Father\'s Tharavad') {
                                finalVal = selectedFatherClan ?? selectedClanValue ?? '';
                              } else if (selectedField == 'Mother\'s Tharavad') {
                                finalVal = selectedMotherClan ?? selectedClanValue ?? '';
                              } else if (selectedField == 'Both Tharavads') {
                                final parts = <String>[];
                                if (selectedFatherClan != null && selectedFatherClan!.isNotEmpty) {
                                  parts.add('അച്ഛന്റെ തറവാട്: $selectedFatherClan');
                                }
                                if (selectedMotherClan != null && selectedMotherClan!.isNotEmpty) {
                                  parts.add('അമ്മയുടെ തറവാട്: $selectedMotherClan');
                                }
                                finalVal = parts.join(', ');
                              }

                              if (finalVal.isEmpty) {
                                setModalState(() {
                                  errorMessage =
                                      'ദയവായി പുതിയ വിവരം നൽകുക. (Please provide the new information)';
                                });
                                return;
                              }

                              String oldValue = '';
                              if (selectedField == 'Full Name') {
                                oldValue = nameController.text;
                              }
                              if (selectedField == 'Date of Birth & Age') {
                                oldValue = dobController.text;
                              }
                              if (selectedField == 'Gender') {
                                oldValue = selectedGender?.name ?? '';
                              }
                              if (selectedField == 'Father\'s Tharavad') {
                                final fName = (user.fatherTharavadu ?? '').trim();
                                oldValue = fName.isNotEmpty
                                    ? fName
                                    : (allClans
                                            .cast<Clan?>()
                                            .firstWhere(
                                              (c) =>
                                                  c?.id ==
                                                  (selectedFatherClanId ?? 0),
                                              orElse: () => null,
                                            )
                                            ?.displayLabel ??
                                        '');
                              }
                              if (selectedField == 'Mother\'s Tharavad' ||
                                  selectedField == 'Tharavadu / Clan') {
                                final mName = (user.motherTharavadu ?? '').trim();
                                oldValue = mName.isNotEmpty
                                    ? mName
                                    : (allClans
                                            .cast<Clan?>()
                                            .firstWhere(
                                              (c) =>
                                                  c?.id ==
                                                  (selectedMotherClanId ?? 0),
                                              orElse: () => null,
                                            )
                                            ?.displayLabel ??
                                        '');
                              }
                              if (selectedField == 'Both Tharavads') {
                                final fName = (user.fatherTharavadu ?? '').trim();
                                final oldF = fName.isNotEmpty
                                    ? fName
                                    : (allClans
                                            .cast<Clan?>()
                                            .firstWhere(
                                              (c) =>
                                                  c?.id ==
                                                  (selectedFatherClanId ?? 0),
                                              orElse: () => null,
                                            )
                                            ?.displayLabel ??
                                        'ലഭ്യമല്ല');
                                final mName = (user.motherTharavadu ?? '').trim();
                                final oldM = mName.isNotEmpty
                                    ? mName
                                    : (allClans
                                            .cast<Clan?>()
                                            .firstWhere(
                                              (c) =>
                                                  c?.id ==
                                                  (selectedMotherClanId ?? 0),
                                              orElse: () => null,
                                            )
                                            ?.displayLabel ??
                                        'ലഭ്യമല്ല');
                                oldValue = 'അച്ഛന്റെ തറവാട്: $oldF, അമ്മയുടെ തറവാട്: $oldM';
                              }

                              setModalState(() => isSubmitting = true);
                              try {
                                final currentUserId = (FirebaseAuth.instance.currentUser?.uid?.trim().isNotEmpty == true)
                                    ? FirebaseAuth.instance.currentUser!.uid.trim()
                                    : (user.id.trim().isNotEmpty ? user.id.trim() : '');
                                if (currentUserId.isEmpty) {
                                  setModalState(() {
                                    isSubmitting = false;
                                    errorMessage =
                                        'Error: No user session found.';
                                  });
                                  return;
                                }

                                // Write to Firestore for Admin Approval Panel
                                final isDob = selectedField == 'Date of Birth & Age';
                                final isTharavadu = selectedField.contains('Tharavad') ||
                                    selectedField.contains('Clan');
                                final payload = {
                                  'user_id': currentUserId,
                                  'userId': currentUserId,
                                  'user_name': user.name,
                                  'userName': user.name,
                                  'memberId': currentUserId,
                                  'memberName': user.name,
                                  'request_type': getRequestType(selectedField),
                                  'field_name': selectedField,
                                  'fieldName': selectedField,
                                  'old_value': oldValue,
                                  'oldValue': oldValue,
                                  'new_value': finalVal,
                                  'newValue': finalVal,
                                  'requestedValue': finalVal,
                                  'new_tharavadu': finalVal,
                                  'status': 'pending',
                                  'timestamp': FieldValue.serverTimestamp(),
                                  'created_at': FieldValue.serverTimestamp(),
                                };
                                await FirebaseFirestore.instance
                                    .collection('family_change_requests')
                                    .add(payload);
                                await FirebaseFirestore.instance
                                    .collection('admin_approval_requests')
                                    .add(payload);

                                if (bottomCtx.mounted) {
                                  Navigator.pop(bottomCtx);
                                  onRefresh();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'നിങ്ങളുടെ തിരുത്തൽ അപേക്ഷ അഡ്മിന് സമർപ്പിച്ചു!',
                                        ),
                                        backgroundColor: Colors.green,
                                      ),
                                    );
                                  }
                                }
                              } catch (e) {
                                if (bottomCtx.mounted) {
                                  setModalState(() {
                                    isSubmitting = false;
                                    errorMessage =
                                        'പരാജയപ്പെട്ടു: നിങ്ങളുടെ ടേബിൾ നിലവിലില്ലായിരിക്കാം. SQL സ്ക്രിപ്റ്റ് റൺ ചെയ്തോ? ($e)';
                                  });
                                }
                              }
                            },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      newValueController.dispose();
    });
  }

  static InputDecoration _buildInputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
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
}
