import 'package:flutter/material.dart';
import 'compatibility_checker_widget.dart';

class LineageCheckerCard extends StatelessWidget {
  const LineageCheckerCard({super.key});

  @override
  Widget build(BuildContext context) {
    final isMl = Localizations.localeOf(context).languageCode.toLowerCase() == 'ml';
    return Card(
      margin: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 8.0),
      elevation: 4,
      color: Colors.white.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.0),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: Material(
          color: Colors.transparent,
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            iconColor: Colors.pinkAccent,
            collapsedIconColor: Colors.white70,
            leading: const Icon(Icons.favorite, color: Colors.pinkAccent),
            title: Text(
              isMl ? 'ഗോത്ര പൊരുത്ത പരിശോധന' : 'Lineage Compatibility Checker',
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
            ),
            subtitle: Text(
              isMl ? 'തറവാടുകൾ തമ്മിൽ വിവാഹം ആലോചിക്കാമോ എന്ന് പരിശോധിക്കുക' : 'Check if two Tharavadus can marry',
              style: const TextStyle(color: Colors.white70),
            ),
            children: const [
              Padding(
                padding: EdgeInsets.all(16.0),
                child: CompatibilityCheckerWidget(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
