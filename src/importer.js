import { createHash } from 'node:crypto';
import { parseCsv } from './csv.js';
import { readSql } from './database.js';

const COLUMNS = [
  'order_ref', 'client_code', 'sample_ref', 'matrix',
  'collected_date', 'received_date', 'test_code',
];

// Imports one file. Everything happens in one transaction, so a file is
// either fully processed or leaves no trace.
export function importFile(db, fileName, text) {
  const hash = createHash('sha256').update(text).digest('hex');
  if (db.prepare('SELECT 1 FROM import_files WHERE file_hash = ?').get(hash)) {
    return { fileName, status: 'skipped', reason: 'already imported' };
  }

  let rows;
  try {
    rows = parseCsv(text);
  } catch (error) {
    return { fileName, status: 'refused', reason: error.message };
  }

  const header = rows.shift()?.values.map((name) => name.trim().toLowerCase()) ?? [];
  if (header.join() !== COLUMNS.join()) {
    return { fileName, status: 'refused', reason: `expected columns: ${COLUMNS.join(', ')}` };
  }

  db.exec('BEGIN');
  try {
    const fileId = db
      .prepare('INSERT INTO import_files (file_name, file_hash, imported_at, row_count) VALUES (?, ?, ?, ?)')
      .run(fileName, hash, new Date().toISOString(), rows.length).lastInsertRowid;

    stageRows(db, fileId, rows);
    db.exec(readSql('validate.sql'));
    db.exec(readSql('load.sql'));

    const { rejected } = db
      .prepare('SELECT COUNT(DISTINCT line_no) AS rejected FROM import_errors WHERE file_id = ?')
      .get(fileId);
    const accepted = rows.length - rejected;
    db.prepare('UPDATE import_files SET accepted_rows = ?, rejected_rows = ? WHERE file_id = ?')
      .run(accepted, rejected, fileId);

    db.exec('COMMIT');
    return { fileName, status: 'imported', total: rows.length, accepted, rejected };
  } catch (error) {
    db.exec('ROLLBACK');
    throw error;
  }
}

function stageRows(db, fileId, rows) {
  db.exec('DELETE FROM staging_orders');
  const insertRow = db.prepare(
    `INSERT INTO staging_orders (file_id, line_no, ${COLUMNS.join(', ')})
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  );
  const insertError = db.prepare(
    `INSERT INTO import_errors (file_id, line_no, rule, detail)
     VALUES (?, ?, 'wrong_column_count', ?)`,
  );

  for (const { lineNo, values } of rows) {
    if (values.length === COLUMNS.length) {
      insertRow.run(fileId, lineNo, ...values);
    } else {
      insertError.run(fileId, lineNo, `Expected ${COLUMNS.length} values, found ${values.length}`);
    }
  }
}
