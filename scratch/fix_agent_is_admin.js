const fs = require('fs');
let content = fs.readFileSync('lib/features/agent_dashboard/agent_dashboard_shell.dart', 'utf8');

const isCRLF = content.includes('\r\n');
const nl = isCRLF ? '\r\n' : '\n';

content = content.replace(
  `_buildAgentProfileTab(agent),`,
  `_buildAgentProfileTab(agent, isAdmin: isAdmin),`
);

content = content.replace(
  `Widget _buildAgentProfileTab(dynamic agent) {`,
  `Widget _buildAgentProfileTab(dynamic agent, {bool isAdmin = false}) {`
);

fs.writeFileSync('lib/features/agent_dashboard/agent_dashboard_shell.dart', content, 'utf8');
console.log('Fixed isAdmin in agent_dashboard_shell.dart');

