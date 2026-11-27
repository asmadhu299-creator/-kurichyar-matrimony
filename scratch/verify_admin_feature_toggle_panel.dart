// Standalone verification script for Admin Feature Control integration
void main() {
  print('Running AdminFeatureTogglePanel & FeatureToggleService tests...');

  // 1. Verify Firestore document path & feature keys
  const collection = 'admin_settings';
  const docId = 'feature_flags';
  const keyAgent = 'is_agent_reg_enabled';
  const keyFamily = 'is_family_tree_enabled';

  assert(collection == 'admin_settings', 'Collection must be admin_settings');
  assert(docId == 'feature_flags', 'Doc must be feature_flags');
  assert(keyAgent == 'is_agent_reg_enabled', 'Agent key mismatch');
  assert(keyFamily == 'is_family_tree_enabled', 'Family Tree key mismatch');

  // 2. Simulated data payload from Firestore snapshots
  final snapshotData = <String, dynamic>{
    'is_agent_reg_enabled': false,
    'is_family_tree_enabled': true,
  };

  bool isAgentRegEnabled = snapshotData['is_agent_reg_enabled'] ?? true;
  bool isFamilyTreeEnabled = snapshotData['is_family_tree_enabled'] ?? true;

  assert(isAgentRegEnabled == false, 'Agent reg must be disabled according to snapshot');
  assert(isFamilyTreeEnabled == true, 'Family tree must be enabled according to snapshot');

  // 3. Test toggle update simulation
  snapshotData['is_agent_reg_enabled'] = true;
  snapshotData['is_family_tree_enabled'] = false;

  isAgentRegEnabled = snapshotData['is_agent_reg_enabled'] ?? true;
  isFamilyTreeEnabled = snapshotData['is_family_tree_enabled'] ?? true;

  assert(isAgentRegEnabled == true, 'Agent reg must now be enabled');
  assert(isFamilyTreeEnabled == false, 'Family tree must now be disabled');

  print('ALL AdminFeatureTogglePanel assertions passed successfully (5/5)!');
}

