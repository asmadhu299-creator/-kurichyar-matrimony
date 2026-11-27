const fs = require('fs');

const filePath = 'lib/features/family_tree/widgets/family_tree_content.dart';
let content = fs.readFileSync(filePath, 'utf8');

const target1 = `    final bool hasStepMother = widget.stepMotherData != null &&
        (widget.stepMotherData!['name']?.toString().trim().isNotEmpty ?? false);`;

const replacement1 = `    final bool hasStepMother = widget.stepMotherData != null &&
        (widget.stepMotherData!['name']?.toString().trim().isNotEmpty ?? false);
    final bool hasValidSpouse = widget.spouseData['name'] != null &&
        widget.spouseData['name'].toString().trim().isNotEmpty &&
        widget.spouseData['name'] != 'പങ്കാളി' &&
        widget.spouseData['name'] != 'ഇല്ല' &&
        widget.spouseData['is_placeholder'] != true;`;

content = content.replace(target1, replacement1);

const target2 = `          Text(
            widget.isWifePerspective
                ? 'ദമ്പതികൾ (ഞാൻ: ഭാര്യ & പങ്കാളി: ഭർത്താവ്)'
                : 'ദമ്പതികൾ (ഞാൻ: ഭർത്താവ് & പങ്കാളി: ഭാര്യ)',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.brown),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 10,
            children: [
              FamilyTreeNodeCard(
                userId: widget.uid,
                roleKey: 'self',
                roleLabel: 'ഞാൻ',
                memberData: widget.selfData,
                selfData: widget.selfData,
                isSelf: true,
                isWifePerspective: widget.isWifePerspective,
                onEdit: () {
                  widget.onOpenEditSheet(
                    context,
                    widget.uid,
                    widget.selfData,
                    roleKey: 'self',
                    roleLabel: 'ഞാൻ',
                    isWifePerspective: widget.isWifePerspective,
                    isCustodian: false,
                    connectedSiblings: widget.siblingsList,
                  );
                },
              ),
              FamilyTreeNodeCard(
                userId: widget.uid,
                roleKey: 'spouse',
                roleLabel: widget.isWifePerspective ? 'ഭർത്താവ്' : 'ഭാര്യ',
                memberData: widget.spouseData,
                selfData: widget.selfData,
                isSelf: false,
                isWifePerspective: widget.isWifePerspective,
              ),
            ],
          ),
          buildTreeLine(),
          _buildTwoWaySiblingSection(context),
          buildTreeLine(),
          _buildChildrenSection(context),`;

const replacement2 = `          Text(
            hasValidSpouse
                ? (widget.isWifePerspective
                    ? 'ദമ്പതികൾ (ഞാൻ: ഭാര്യ & പങ്കാളി: ഭർത്താവ്)'
                    : 'ദമ്പതികൾ (ഞാൻ: ഭർത്താവ് & പങ്കാളി: ഭാര്യ)')
                : 'ഞാൻ (Self)',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.brown),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 10,
            children: [
              FamilyTreeNodeCard(
                userId: widget.uid,
                roleKey: 'self',
                roleLabel: 'ഞാൻ',
                memberData: widget.selfData,
                selfData: widget.selfData,
                isSelf: true,
                isWifePerspective: widget.isWifePerspective,
                onEdit: () {
                  widget.onOpenEditSheet(
                    context,
                    widget.uid,
                    widget.selfData,
                    roleKey: 'self',
                    roleLabel: 'ഞാൻ',
                    isWifePerspective: widget.isWifePerspective,
                    isCustodian: false,
                    connectedSiblings: widget.siblingsList,
                  );
                },
              ),
              if (hasValidSpouse) ...[
                FamilyTreeNodeCard(
                  userId: widget.uid,
                  roleKey: 'spouse',
                  roleLabel: widget.isWifePerspective ? 'ഭർത്താവ്' : 'ഭാര്യ',
                  memberData: widget.spouseData,
                  selfData: widget.selfData,
                  isSelf: false,
                  isWifePerspective: widget.isWifePerspective,
                ),
              ] else ...[
                // Hide completely if no spouse exists (പങ്കാളി നിലവിലില്ലെങ്കിൽ ഒഴിവാക്കുക)
                const SizedBox.shrink(),
              ],
            ],
          ),
          buildTreeLine(),
          _buildTwoWaySiblingSection(context),
          if (hasValidSpouse || widget.childrenList.isNotEmpty) ...[
            buildTreeLine(),
            _buildChildrenSection(context),
          ] else ...[
            // Hide completely if no spouse/children exists
            const SizedBox.shrink(),
          ],`;

content = content.replace(target2, replacement2);

fs.writeFileSync(filePath, content, 'utf8');
console.log('Updated family_tree_content.dart');

