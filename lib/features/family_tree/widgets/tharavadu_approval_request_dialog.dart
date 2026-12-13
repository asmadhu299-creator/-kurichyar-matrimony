import 'package:flutter/material.dart';
import '../../clan_feed/tharavadu_list.dart';
import '../../../core/models/models.dart';
import '../family_tree_constants.dart';

/// 🔒 അഡ്മിൻ അപ്പ്രൂവലിനായി 57 ഔദ്യോഗിക തറവാടുകൾ മാത്രം തിരഞ്ഞെടുക്കാനുള്ള മോഡൽ ഡയലോഗ്
class TharavaduApprovalRequestDialog extends StatefulWidget {
  final String currentTharavadu;
  final String userId;
  final String memberName;

  const TharavaduApprovalRequestDialog({
    super.key,
    required this.currentTharavadu,
    required this.userId,
    required this.memberName,
  });

  @override
  State<TharavaduApprovalRequestDialog> createState() =>
      _TharavaduApprovalRequestDialogState();
}

class _TharavaduApprovalRequestDialogState
    extends State<TharavaduApprovalRequestDialog> {
  String? _selectedProposedTharavadu;

  @override
  Widget build(BuildContext context) {
    final current = widget.currentTharavadu.trim();
    final bool isSubmitDisabled = _selectedProposedTharavadu == null ||
        _selectedProposedTharavadu!.trim().isEmpty ||
        _selectedProposedTharavadu!.trim() == current;

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.lock_reset, color: Color(0xFF0F1E36), size: 20),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'തറവാടിൽ മാറ്റം വരുത്തുക',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'നിലവിലെ തറവാട്: ${current.isNotEmpty ? current : "നിശ്ചയിച്ചിട്ടില്ല"}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 14),
            const Text(
              'പുതിയ തറവാട് തിരഞ്ഞെടുക്കുക (അംഗീകൃത 57 തറവാടുകൾ):',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            StreamBuilder<List<Clan>>(
              stream: TharavaduService.staticLiveClansStream,
              initialData: TharavaduService.allClans,
              builder: (streamCtx, snapshot) {
                final rawClans = (snapshot.data ?? TharavaduService.allClans)
                    .where((c) => c.isActive && c.id >= 1 && c.id <= 57);
                final seenLabels = <String>{};
                final clans =
                    rawClans.where((c) => seenLabels.add(c.displayLabel)).toList();

                return DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _selectedProposedTharavadu,
                  hint: const Text(
                    '57 അംഗീകൃത തറവാടുകളിൽ ഒന്ന് തിരഞ്ഞെടുക്കുക',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                    overflow: TextOverflow.ellipsis,
                  ),
                  decoration: InputDecoration(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    prefixIcon: const Icon(
                      Icons.account_balance,
                      size: 20,
                      color: Color(0xFF0F1E36),
                    ),
                  ),
                  items: clans.map((c) {
                    final isCurrent = c.displayLabel == current ||
                        c.name == current ||
                        c.nameMl == current;
                    return DropdownMenuItem<String>(
                      value: c.displayLabel,
                      child: Text(
                        '${c.id}. ${c.displayLabel}${isCurrent ? " (നിലവിലെ തറവാട്)" : ""}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isCurrent ? Colors.grey : Colors.black87,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedProposedTharavadu = val;
                    });
                  },
                );
              },
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.amber.shade200),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 16, color: Color(0xFF8C6D32)),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'ഔദ്യോഗിക 57 കുറിച്യർ തറവാടുകൾ മാത്രമേ തിരഞ്ഞെടുക്കാൻ സാധിക്കൂ. അപേക്ഷ സമർപ്പിച്ച ശേഷം അഡ്മിൻ പരിശോധിച്ചു അംഗീകരിക്കുന്നതാണ്.',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF5C3E00),
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('റദ്ദാക്കുക'),
        ),
        ElevatedButton(
          onPressed: isSubmitDisabled
              ? null
              : () {
                  final proposed = _selectedProposedTharavadu!.trim();
                  Navigator.pop(context);
                  requestAdminApprovalForField(
                    context: context,
                    fieldName: 'തറവാട് (Tharavadu)',
                    newValue: proposed,
                    oldValue: current,
                    memberId: widget.userId,
                    memberName: widget.memberName,
                  );
                },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0F1E36),
            foregroundColor: Colors.white,
          ),
          child: const Text('അഡ്മിൻ അപ്പ്രൂവലിനായി അപേക്ഷിക്കുക'),
        ),
      ],
    );
  }
}

/// 🔒 കസ്റ്റോഡിയൻ / പൂർവ്വിക കുലം എഡിറ്റ് ചെയ്യുമ്പോൾ 57 ഔദ്യോഗിക ലിസ്റ്റിൽ നിന്ന് മാത്രം തിരഞ്ഞെടുക്കാനുള്ള ഡ്രോപ്പ്ഡൗൺ
class CustodianTharavaduSelector extends StatelessWidget {
  final TextEditingController controller;

  const CustodianTharavaduSelector({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Clan>>(
      stream: TharavaduService.staticLiveClansStream,
      initialData: TharavaduService.allClans,
      builder: (streamCtx, snapshot) {
        final rawClans = (snapshot.data ?? TharavaduService.allClans)
            .where((c) => c.isActive && c.id >= 1 && c.id <= 57);
        final seenLabels = <String>{};
        final clans =
            rawClans.where((c) => seenLabels.add(c.displayLabel)).toList();

        final current = controller.text.trim();
        final matchedClan = clans.cast<Clan?>().firstWhere(
          (c) =>
              c != null &&
              (c.displayLabel == current ||
                  c.name == current ||
                  c.nameMl == current ||
                  c.displayName == current),
          orElse: () => null,
        );
        final safeValue = matchedClan?.displayLabel;

        return DropdownButtonFormField<String>(
          key: ValueKey(
              'custodian_tharavadu_${safeValue ?? "none"}_${clans.length}'),
          isExpanded: true,
          initialValue: safeValue,
          hint: const Text(
            '57 അംഗീകൃത തറവാടുകളിൽ ഒന്ന് തിരഞ്ഞെടുക്കുക',
            style: TextStyle(fontSize: 12, color: Colors.grey),
            overflow: TextOverflow.ellipsis,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            prefixIcon: const Icon(
              Icons.account_balance,
              size: 20,
              color: Color(0xFF0F1E36),
            ),
          ),
          items: clans.map((c) {
            return DropdownMenuItem<String>(
              value: c.displayLabel,
              child: Text(
                '${c.id}. ${c.displayLabel}',
                style: const TextStyle(fontSize: 12.5),
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) {
              controller.text = val;
            }
          },
        );
      },
    );
  }
}

