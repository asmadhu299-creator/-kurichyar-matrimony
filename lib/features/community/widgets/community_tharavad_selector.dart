import 'package:flutter/material.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/services/tharavadu_master_service.dart';

class CommunityTharavadSelector extends StatelessWidget {
  final String? value;
  final ValueChanged<String> onSelected;

  const CommunityTharavadSelector({
    super.key,
    required this.value,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final label = AppStrings.of(context, 'commSelectTharavad');
    return OutlinedButton(
      onPressed: () async {
        final selected = await showSearch<String?>(
          context: context,
          delegate: _TharavadSearch(
            names: TharavaduMasterService.cachedList,
            hint: label,
          ),
        );
        if (selected != null) onSelected(selected);
      },
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.search_rounded, size: 16),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              value ?? label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class _TharavadSearch extends SearchDelegate<String?> {
  final List<String> names;

  _TharavadSearch({required this.names, required String hint})
      : super(searchFieldLabel: hint);

  @override
  List<Widget> buildActions(BuildContext context) => [
        if (query.isNotEmpty)
          IconButton(
              icon: const Icon(Icons.clear), onPressed: () => query = ''),
      ];

  @override
  Widget buildLeading(BuildContext context) => BackButton(
        onPressed: () => close(context, null),
      );

  @override
  Widget buildResults(BuildContext context) => _list(context);

  @override
  Widget buildSuggestions(BuildContext context) => _list(context);

  Widget _list(BuildContext context) {
    final matches = names
        .where(
            (name) => name.toLowerCase().contains(query.trim().toLowerCase()))
        .toList();
    return ListView.builder(
      itemCount: matches.length,
      itemBuilder: (_, index) => ListTile(
        title: Text(matches[index]),
        onTap: () => close(context, matches[index]),
      ),
    );
  }
}
