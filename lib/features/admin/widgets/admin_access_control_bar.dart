import 'package:flutter/material.dart';
import 'admin_access_list_dialog.dart';

/// Control bar rendering `Allowed Matches` and `Photo Viewers` action buttons.
class AdminAccessControlBar extends StatelessWidget {
  final String docId, name;
  final List<String> curatedList, photoList;
  final bool isProcessing;
  final VoidCallback onStateChanged;

  const AdminAccessControlBar({
    super.key,
    required this.docId,
    required this.name,
    required this.curatedList,
    required this.photoList,
    required this.isProcessing,
    required this.onStateChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: isProcessing
                  ? null
                  : () => AdminAccessListDialog.show(
                        context: context,
                        docId: docId,
                        title: 'Allowed Matches (Feed Control)',
                        fieldKey: 'curated_match_uids',
                        currentList: curatedList,
                        name: name,
                        onChanged: onStateChanged,
                      ),
              icon: Icon(
                Icons.filter_list_rounded,
                size: 15,
                color: curatedList.isNotEmpty ? const Color(0xFF1D4ED8) : Colors.blueGrey,
              ),
              label: Text(
                'Allowed Matches (${curatedList.length})',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: curatedList.isNotEmpty ? const Color(0xFF1D4ED8) : const Color(0xFF475569),
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: curatedList.isNotEmpty ? const Color(0xFFDBEAFE) : Colors.white,
                side: BorderSide(
                  color: curatedList.isNotEmpty ? const Color(0xFF3B82F6) : const Color(0xFFCBD5E1),
                ),
                padding: const EdgeInsets.symmetric(vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: isProcessing
                  ? null
                  : () => AdminAccessListDialog.show(
                        context: context,
                        docId: docId,
                        title: 'Photo Viewers (Photo Access)',
                        fieldKey: 'photo_allowed_uids',
                        currentList: photoList,
                        name: name,
                        onChanged: onStateChanged,
                      ),
              icon: Icon(
                Icons.lock_person_rounded,
                size: 15,
                color: photoList.isNotEmpty ? const Color(0xFF7C3AED) : Colors.blueGrey,
              ),
              label: Text(
                'Photo Viewers (${photoList.length})',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: photoList.isNotEmpty ? const Color(0xFF7C3AED) : const Color(0xFF475569),
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: photoList.isNotEmpty ? const Color(0xFFEDE9FE) : Colors.white,
                side: BorderSide(
                  color: photoList.isNotEmpty ? const Color(0xFF8B5CF6) : const Color(0xFFCBD5E1),
                ),
                padding: const EdgeInsets.symmetric(vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
