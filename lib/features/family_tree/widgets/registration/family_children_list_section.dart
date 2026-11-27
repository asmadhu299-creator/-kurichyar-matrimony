import 'package:flutter/material.dart';
import 'family_children_header.dart';

/// Children list sub-section within the family registration form
class FamilyChildrenListSection extends StatelessWidget {
  final List<Map<String, dynamic>> childrenList;
  final VoidCallback onAddChild;
  final Widget Function(BuildContext context, int index, Map<String, dynamic> child)
      buildChildItem;

  const FamilyChildrenListSection({
    super.key,
    required this.childrenList,
    required this.onAddChild,
    required this.buildChildItem,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FamilyChildrenHeader(onAddChild: onAddChild),
        if (childrenList.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Center(
              child: Text(
                'കുട്ടികൾ ഉണ്ടെങ്കിൽ "+ Add Child" ക്ലിക്ക് ചെയ്ത് ചേർക്കുക.',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          )
        else ...[
          const SizedBox(height: 12),
          ...childrenList.asMap().entries.map((entry) {
            return buildChildItem(context, entry.key, entry.value);
          }),
        ],
      ],
    );
  }
}

