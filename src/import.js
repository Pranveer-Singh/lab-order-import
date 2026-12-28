// Usage: npm run import
import { readdirSync, readFileSync } from 'node:fs';
import { openDatabase } from './database.js';
import { importFile } from './importer.js';

const folder = new URL('../data/incoming/', import.meta.url);
const db = openDatabase('lab.db');

for (const name of readdirSync(folder).filter((n) => n.endsWith('.csv')).sort()) {
  const result = importFile(db, name, readFileSync(new URL(name, folder), 'utf8'));
  console.log(
    result.status === 'imported'
      ? `${name}: ${result.accepted} accepted, ${result.rejected} rejected`
      : `${name}: ${result.status} (${result.reason})`,
  );
}
db.close();
