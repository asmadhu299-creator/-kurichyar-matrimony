const fs = require('fs');
let content = fs.readFileSync('lib/features/dashboard/home_tab.dart', 'utf8');

const target = `  Widget _buildEventsSheet(BuildContext context) {
    // Mock events list since no DB table is available yet
    final events = [
      {'title': 'Annual Clan Gathering', 'date': '15 Aug 2026', 'location': 'Main Tharavadu'},
      {'title': 'Matrimony Meetup', 'date': '20 Sep 2026', 'location': 'Community Hall'},
    ];
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 4,
            width: 40,
            margin: const EdgeInsets.only(bottom: 16, left: 150, right: 150),
            decoration: BoxDecoration(color: Colors.grey.shade600, borderRadius: BorderRadius.circular(2)),
          ),
          const Text(
            'Upcoming Events',
            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          if (events.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text('No upcoming events currently.', style: TextStyle(color: Colors.white70), textAlign: TextAlign.center),
            )
          else
            ...events.map((e) => Card(
              color: const Color(0xFF2C2C2C),
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.event, color: Colors.redAccent),
                title: Text(e['title']!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                subtitle: Text('\${e[\x27date\x27]} • \${e[\x27location\x27]}', style: const TextStyle(color: Colors.white70)),
              ),
            )),
          const SizedBox(height: 16),
        ],
      ),
    );
  }`.replace(/\r?\n/g, '\r\n');

const replacement = `  Widget _buildEventsSheet(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 4,
            width: 40,
            margin: const EdgeInsets.only(bottom: 16, left: 150, right: 150),
            decoration: BoxDecoration(color: Colors.grey.shade600, borderRadius: BorderRadius.circular(2)),
          ),
          const Text(
            'വരാനിരിക്കുന്ന പരിപാടികൾ (Upcoming Events)',
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('community_events').snapshots(),
            builder: (context, snapshot) {
              final docs = snapshot.data?.docs ?? [];
              if (docs.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24.0, horizontal: 16.0),
                  child: Text(
                    'നിലവിൽ പരിപാടികൾ ഒന്നും നിശ്ചയിച്ചിട്ടില്ല.\\n(No upcoming events currently)',
                    style: TextStyle(color: Colors.white70, height: 1.4),
                    textAlign: TextAlign.center,
                  ),
                );
              }
              return Column(
                children: docs.map((d) {
                  final data = d.data() as Map<String, dynamic>;
                  final title = (data['title'] ?? data['name'] ?? 'പരിപാടി').toString();
                  final date = (data['date'] ?? data['date_str'] ?? '').toString();
                  final location = (data['location'] ?? data['venue'] ?? '').toString();
                  return Card(
                    color: const Color(0xFF2C2C2C),
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Icon(Icons.event, color: Colors.redAccent),
                      title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        [if (date.isNotEmpty) date, if (location.isNotEmpty) location].join(' • '),
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }`.replace(/\r?\n/g, '\r\n');

if (!content.includes(target)) {
  console.error('Target not found!');
  process.exit(1);
}

content = content.replace(target, replacement);
fs.writeFileSync('lib/features/dashboard/home_tab.dart', content, 'utf8');
console.log('Successfully replaced _buildEventsSheet in home_tab.dart');

