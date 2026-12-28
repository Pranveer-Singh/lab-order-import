// Usage: npm run report
import { readdirSync } from 'node:fs';
import { openDatabase, readSql } from './database.js';

const db = openDatabase('lab.db');

for (const name of readdirSync(new URL('../sql/reports/', import.meta.url)).sort()) {
  const sql = readSql(`reports/${name}`);
  console.log(`\n${name}\n${sql.split('\n')[0].replace('-- ', '')}`);
  const rows = db.prepare(sql).all();
  if (rows.length) console.table(rows);
  else console.log('Nothing to show. Run "npm run import" first.');
}
db.close();
