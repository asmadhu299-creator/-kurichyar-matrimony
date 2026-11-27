import 'package:flutter/material.dart';

/// Text input field for spouse name with validation
class SpouseNameField extends StatelessWidget {
  final String spouseLabel;
  final bool isMarried;
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onEditingComplete;

  const SpouseNameField({
    super.key,
    required this.spouseLabel,
    required this.isMarried,
    required this.controller,
    required this.focusNode,
    required this.onEditingComplete,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      decoration: InputDecoration(
        labelText: '$spouseLabel പേര്',
        hintText: '$spouseLabel പേര് നൽകുക',
        prefixIcon: const Icon(Icons.person),
      ),
      onEditingComplete: onEditingComplete,
      validator: (v) => isMarried && (v == null || v.trim().isEmpty)
          ? '$spouseLabel പേര് നൽകുക'
          : null,
    );
  }
}

