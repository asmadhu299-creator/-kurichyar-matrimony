import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../core/models/user_profile.dart';
import 'tharavadu_group_access.dart';
import 'tharavadu_group_chat_screen.dart';
import 'tharavadu_group_repository.dart';

class TharavaduGroupCard extends StatefulWidget {
  const TharavaduGroupCard({super.key, required this.profile, this.currentUser});
  final UserProfile profile;
  final UserProfile? currentUser;

  @override
  State<TharavaduGroupCard> createState() => _TharavaduGroupCardState();
}

class _TharavaduGroupCardState extends State<TharavaduGroupCard> {
  late final String _name = TharavaduGroupAccess.nameOf(widget.profile);
  late final String _slug = TharavaduGroupAccess.slug(_name);
  late final TharavaduGroupRepository _repo = TharavaduGroupRepository(_slug);
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _groupStream =
      _repo.watchGroup();

  @override
  void initState() {
    super.initState();
    if (_name.isNotEmpty && TharavaduGroupAccess.canOpen(widget.currentUser, widget.profile)) {
      _repo.ensureGroup(_name, TharavaduGroupAccess.groupType(widget.profile), tharavaduId: widget.profile.tharavaduId);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_name.isEmpty) return const SizedBox.shrink();
    final canOpen = TharavaduGroupAccess.canOpen(widget.currentUser, widget.profile);
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.account_tree_outlined, color: Color(0xFF12336B)),
            const SizedBox(width: 10),
            Expanded(child: Text(_name, style: const TextStyle(color: Color(0xFF172033), fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
            Chip(label: Text(TharavaduGroupAccess.groupType(widget.profile), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), backgroundColor: const Color(0xFF155E75)),
          ]),
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: _groupStream,
            builder: (context, snapshot) => Text(
              'അംഗങ്ങൾ: ${snapshot.data?.data()?['member_count'] ?? 0}',
              style: const TextStyle(color: Color(0xFF334155)),
            ),
          ),
          if (canOpen) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => TharavaduGroupChatScreen(
                  profile: widget.profile,
                  currentUser: widget.currentUser!,
                ),
              )),
              icon: const Icon(Icons.forum_outlined),
              label: const Text('ഗ്രൂപ്പ് ചാറ്റ് തുറക്കുക'),
            ),
          ],
        ]),
      ),
    );
  }
}
