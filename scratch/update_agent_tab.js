const fs = require('fs');
let content = fs.readFileSync('lib/features/agent_dashboard/agent_dashboard_shell.dart', 'utf8');

const nl = '\r\n';

// Replace _buildAgentProfileTab
const oldTab = `  Widget _buildAgentProfileTab(dynamic agent) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 50,
              backgroundImage: NetworkImage(agent.photoUrl),
            ),
            const SizedBox(height: 16),
            Text(
              agent.name,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Agent Code: \${agent.agentCode}',
              style: const TextStyle(fontSize: 18, color: Colors.indigo),
            ),
            const SizedBox(height: 32),
            const Card(
              child: ListTile(
                leading: Icon(Icons.analytics),
                title: Text('Profiles Verified This Month'),
                trailing: Text(
                  '14',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
            ),`.replace(/\r?\n/g, nl);

const newTab = `  Widget _buildAgentProfileTab(dynamic agent) {
    final photoUrl = (agent?.photoUrl ?? '').toString().trim();
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 50,
              backgroundColor: Colors.grey.shade200,
              backgroundImage: photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
              child: photoUrl.isEmpty
                  ? const Icon(Icons.person, size: 50, color: Colors.grey)
                  : null,
            ),
            const SizedBox(height: 16),
            Text(
              agent.name ?? 'Agent',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Agent Code: \${agent.agentCode ?? "-"}',
              style: const TextStyle(fontSize: 18, color: Colors.indigo),
            ),
            const SizedBox(height: 24),
            FutureBuilder<QuerySnapshot>(
              future: FirebaseFirestore.instance
                  .collection('agent_clients')
                  .where('agent_id', isEqualTo: agent.id)
                  .get(),
              builder: (context, snapshot) {
                final count = snapshot.data?.docs.length ?? 0;
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.analytics),
                    title: const Text('Profiles Managed / Verified'),
                    trailing: Text(
                      '\$count',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                  ),
                );
              },
            ),`.replace(/\r?\n/g, nl);

if (!content.includes(oldTab)) {
  console.error('Old tab target not found');
  process.exit(1);
}

content = content.replace(oldTab, newTab);
fs.writeFileSync('lib/features/agent_dashboard/agent_dashboard_shell.dart', content, 'utf8');
console.log('Successfully enhanced _buildAgentProfileTab in agent_dashboard_shell.dart');

