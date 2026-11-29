import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import 'services/admin_queue_service.dart';
import 'widgets/agent_client_card.dart';

/// Displays all existing and newly submitted member profiles merged across collections.
class AgentClientsTab extends StatefulWidget {
  final UserProfile? currentUser;
  const AgentClientsTab({super.key, this.currentUser});

  @override
  State<AgentClientsTab> createState() => _AgentClientsTabState();
}

class _AgentClientsTabState extends State<AgentClientsTab> {
  late Stream<List<UserProfile>> _clientsStream;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _clientsStream = _createStream();
  }

  Stream<List<UserProfile>> _createStream() =>
      AdminQueueService.watchForUser(user: widget.currentUser, forwardedOnly: false, includeAll: true);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<UserProfile>>(
      stream: _clientsStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = snapshot.data ?? [];
        final visible = switch (_filter) {
          'pending' => all.where((p) => !p.isApproved).toList(),
          'approved' => all.where((p) => p.isApproved).toList(),
          _ => all,
        };
        return Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  ChoiceChip(label: Text('എല്ലാം (${all.length})'), selected: _filter == 'all', onSelected: (_) => setState(() => _filter = 'all')),
                  const SizedBox(width: 8),
                  ChoiceChip(label: const Text('പെൻഡിംഗ്'), selected: _filter == 'pending', onSelected: (_) => setState(() => _filter = 'pending')),
                  const SizedBox(width: 8),
                  ChoiceChip(label: const Text('അംഗീകരിച്ചവ'), selected: _filter == 'approved', onSelected: (_) => setState(() => _filter = 'approved')),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => setState(() => _clientsStream = _createStream()),
                child: visible.isEmpty
                    ? ListView(children: const [
                        SizedBox(height: 120),
                        Center(child: Text('നിലവിൽ വിവരങ്ങൾ ലഭ്യമല്ല', style: TextStyle(fontSize: 16, color: Colors.grey))),
                      ])
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: visible.length,
                        itemBuilder: (_, i) => AgentClientCard(profile: visible[i]),
                      ),
              ),
            ),
          ],
        );
      },
    );
  }
}
