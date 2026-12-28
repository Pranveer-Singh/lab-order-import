import { DatabaseSync } from 'node:sqlite';
import { readFileSync } from 'node:fs';

export const readSql = (name) =>
  readFileSync(new URL(`../sql/${name}`, import.meta.url), 'utf8');

export function openDatabase(path) {
  const db = new DatabaseSync(path);
  db.exec('PRAGMA foreign_keys = ON');
  db.exec(readSql('schema.sql'));
  db.exec(readSql('seed.sql'));
  return db;
}
