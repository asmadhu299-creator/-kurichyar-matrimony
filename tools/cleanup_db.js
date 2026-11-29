/**
 * Neon PostgreSQL cleanup helper for Realtime Leads, Abandoned Signups & Test Profiles.
 * Usage:
 *   node tools/cleanup_db.js --dry-run
 *   node tools/cleanup_db.js --confirm
 */
const fs = require('fs');
const path = require('path');
const { Client } = require('pg');

function resolveDbUrl() {
  if (process.env.DATABASE_URL) return process.env.DATABASE_URL;
  for (const name of ['.env.production', '.env.vercel', '.env']) {
    const file = path.join(__dirname, '..', name);
    if (!fs.existsSync(file)) continue;
    for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
      const m = line.match(/^(?:DATABASE_URL|POSTGRES_URL)\s*=\s*"?([^"\r\n]+)"?/);
      if (m) return m[1].trim();
    }
  }
  return '';
}

async function main() {
  const dryRun = !process.argv.includes('--confirm');
  const connectionString = resolveDbUrl();
  if (!connectionString) {
    console.error('Missing DATABASE_URL or POSTGRES_URL in env files.');
    process.exit(1);
  }
  const client = new Client({ connectionString, ssl: { rejectUnauthorized: false } });
  await client.connect();
  try {
    const tables = ['admin_live_leads_tracker', 'incomplete_registrations', 'kurichiyar_profiles', 'payments', 'support_messages'];
    for (const tbl of tables) {
      const { rows } = await client.query(`SELECT COUNT(*)::int AS c FROM public."${tbl}"`).catch(() => ({ rows: [{ c: 0 }] }));
      console.log(`BEFORE public.${tbl}: ${rows[0].c} row(s)`);
    }
    if (dryRun) {
      console.log('[DRY RUN] No rows deleted. Re-run with --confirm to execute cleanup SQL.');
      return;
    }
    const sqlPath = path.join(__dirname, 'reset_neon_postgres_leads_and_test_data.sql');
    await client.query(fs.readFileSync(sqlPath, 'utf8'));
    console.log('Neon PostgreSQL cleanup committed successfully (Admin & config preserved).');
  } finally {
    await client.end();
  }
}

main().catch((err) => {
  console.error('Database cleanup failed:', err.message || err);
  process.exit(1);
});
