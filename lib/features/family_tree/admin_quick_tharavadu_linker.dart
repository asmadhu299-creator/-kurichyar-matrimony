import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/services/tharavadu_master_service.dart';

/// അഡ്മിന് യൂസറുടെ കുടുംബവൃക്ഷത്തിലേക്ക് തറവാട് നേരിട്ട് ലിങ്ക് ചെയ്യാനുള്ള വിഡ്ജറ്റ്
class AdminQuickTharavaduLinker extends StatefulWidget {
  final String userId; // യൂസറുടെ ID (ഉദാ: മധുസൂദൻ)
  final String targetRoleKey; // 'self' (ഡിഫോൾട്ട്), 'father', 'mother', 'spouse', 'child'
  final VoidCallback? onLinked;

  const AdminQuickTharavaduLinker({
    super.key,
    required this.userId,
    this.targetRoleKey = 'self',
    this.onLinked,
  });

  @override
  State<AdminQuickTharavaduLinker> createState() => _AdminQuickTharavaduLinkerState();
}

class _AdminQuickTharavaduLinkerState extends State<AdminQuickTharavaduLinker> {
  String? _selectedTharavadu;
  bool _isLoading = false;

  // അഡ്മിൻ ലിങ്ക് ചെയ്യുന്ന ഫംഗ്ഷൻ
  Future<void> _linkTharavaduDirectly() async {
    if (_selectedTharavadu == null) return;

    setState(() => _isLoading = true);

    try {
      final batch = FirebaseFirestore.instance.batch();

      // 1. യൂസറുടെ കുടുംബവൃക്ഷത്തിലേക്ക് തറവാട് ബാച്ചിൽ ചേർക്കുന്നു
      final userTreeRef = FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .collection('family_tree')
          .doc('tree_data');
      batch.set(userTreeRef, {
        widget.targetRoleKey: {
          'tharavadu': _selectedTharavadu,
        }
      }, SetOptions(merge: true));

      // 2. കുറിച്ച്യ മാതൃദായ പാരമ്പര്യപ്രകാരം അമ്മയുടെ തറവാട് മാറുമ്പോൾ കുട്ടികളുടെ തറവാടും ഒപ്പം അറ്റോമിക് ബാച്ചിൽ അപ്ഡേറ്റ് ചെയ്യുന്നു
      if (widget.targetRoleKey == 'mother') {
        final childrenQuery = await FirebaseFirestore.instance
            .collection('users')
            .where('mother_id', isEqualTo: widget.userId)
            .get();
        for (var childDoc in childrenQuery.docs) {
          batch.update(childDoc.reference, {'tharavadu': _selectedTharavadu});
          final childTreeRef = childDoc.reference.collection('family_tree').doc('tree_data');
          batch.set(childTreeRef, {
            'self': {'tharavadu': _selectedTharavadu},
            'mother': {'tharavadu': _selectedTharavadu},
          }, SetOptions(merge: true));
        }
      }

      await batch.commit();

      widget.onLinked?.call();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.green,
            content: Text('തറവാട് ($_selectedTharavadu) നേരിട്ട് ലിങ്ക് ചെയ്തു!'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red,
            content: Text('ലിങ്ക് ചെയ്യുന്നത് പരാജയപ്പെട്ടു: $e'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. ആപ്പിലുള്ള തറവാടുകളുടെ ഡ്രോപ്പ്ഡൗൺ (തത്സമയ സ്ട്രീം)
        StreamBuilder<List<String>>(
          initialData: TharavaduMasterService.cachedList,
          stream: TharavaduMasterService.liveTharavaduListStream,
          builder: (context, snapshot) {
            List<String> tharavadList = snapshot.data ?? [];

            // നിലവിൽ തിരഞ്ഞെടുത്തത് ലിസ്റ്റിൽ ഉണ്ടെന്ന് ഉറപ്പാക്കുന്നു
            final currentValue = (tharavadList.contains(_selectedTharavadu))
                ? _selectedTharavadu
                : null;

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFD4AF37)),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  hint: const Text('തറവാട് തിരഞ്ഞെടുക്കുക', style: TextStyle(fontSize: 12)),
                  value: currentValue,
                  items: tharavadList.map((name) {
                    return DropdownMenuItem<String>(
                      value: name,
                      child: Text(
                        name,
                        style: const TextStyle(fontSize: 12, color: Color(0xFF0F1E36)),
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setState(() => _selectedTharavadu = val);
                  },
                ),
              ),
            );
          },
        ),

        const SizedBox(width: 8),

        // 2. അഡ്മിന് ലിങ്ക് ചെയ്യാനുള്ള ബട്ടൺ
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0F1E36),
            foregroundColor: const Color(0xFFF7D070),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: (_selectedTharavadu == null || _isLoading)
              ? null
              : _linkTharavaduDirectly,
          child: _isLoading
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFFF7D070),
                  ),
                )
              : const Text(
                  'ലിങ്ക് ചെയ്യുക',
                  style: TextStyle(color: Color(0xFFF7D070), fontSize: 12, fontWeight: FontWeight.bold),
                ),
        ),
      ],
    );
  }
}
