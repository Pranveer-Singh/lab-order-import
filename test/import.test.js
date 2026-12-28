import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseCsv } from '../src/csv.js';
import { openDatabase, readSql } from '../src/database.js';
import { importFile } from '../src/importer.js';

const HEADER = 'order_ref,client_code,sample_ref,matrix,collected_date,received_date,test_code';
const GOOD = 'A1,BIRCH,S1,water,2026-10-01,2026-10-02,W-LEAD';

function run(db, ...lines) {
  return importFile(db, 'test.csv', [HEADER, ...lines].join('\n'));
}
const rules = (db) =>
  db.prepare('SELECT line_no, rule FROM import_errors ORDER BY line_no, rule').all()
    .map((e) => `${e.line_no}:${e.rule}`);
const count = (db, table) => db.prepare(`SELECT COUNT(*) AS n FROM ${table}`).get().n;

test('CSV: quotes, commas, line breaks and blank lines', () => {
  const rows = parseCsv('\uFEFFa,"b,1"\r\n\r\n"say ""hi""","x\ny"\r\nlast,row');
  assert.deepEqual(rows, [
    { lineNo: 1, values: ['a', 'b,1'] },
    { lineNo: 3, values: ['say "hi"', 'x\ny'] },
    { lineNo: 5, values: ['last', 'row'] },
  ]);
});

test('a good row is loaded with its due date', () => {
  const db = openDatabase(':memory:');
  assert.equal(run(db, GOOD).accepted, 1);
  assert.equal(db.prepare('SELECT due_date FROM sample_tests').get().due_date, '2026-10-12');
});

test('spaces and letter case are fixed, not rejected', () => {
  const db = openDatabase(':memory:');
  run(db, ' a1 , birch,s1,WATER,2026-10-01,2026-10-02, w-lead');
  assert.deepEqual(rules(db), []);
  assert.equal(count(db, 'sample_tests'), 1);
});

const badRows = {
  missing_value: 'A1,BIRCH,,water,2026-10-01,2026-10-02,W-LEAD',
  unknown_client: 'A1,NOBODY,S1,water,2026-10-01,2026-10-02,W-LEAD',
  unknown_test: 'A1,BIRCH,S1,water,2026-10-01,2026-10-02,W-GOLD',
  wrong_matrix: 'A1,BIRCH,S1,soil,2026-10-01,2026-10-02,W-LEAD',
  bad_date: 'A1,BIRCH,S1,water,2026-02-30,2026-10-02,W-LEAD',
  received_before_collected: 'A1,BIRCH,S1,water,2026-10-03,2026-10-02,W-LEAD',
  received_in_future: 'A1,BIRCH,S1,water,2026-10-01,2999-10-02,W-LEAD',
  wrong_column_count: 'A1,BIRCH,S1,water',
};
for (const [rule, row] of Object.entries(badRows)) {
  test(`rejects ${rule} and nothing else`, () => {
    const db = openDatabase(':memory:');
    run(db, row);
    assert.deepEqual(rules(db), [`2:${rule}`]);
    assert.equal(count(db, 'orders'), 0);
  });
}

test('other date styles are rejected', () => {
  const db = openDatabase(':memory:');
  run(db, 'A1,BIRCH,S1,water,01/10/2026,2026-10-02,W-LEAD', 'A1,BIRCH,S2,water,now,2026-10-02,W-LEAD');
  assert.deepEqual(rules(db), ['2:bad_date', '3:bad_date']);
});

test('one row can report several problems', () => {
  const db = openDatabase(':memory:');
  const result = run(db, 'A1,NOBODY,S1,water,2026-13-01,2026-10-02,W-GOLD');
  assert.deepEqual(rules(db), ['2:bad_date', '2:unknown_client', '2:unknown_test']);
  assert.equal(result.rejected, 1);
});

test('duplicates: the first row wins, in one file and across files', () => {
  const db = openDatabase(':memory:');
  run(db, GOOD, GOOD);
  assert.deepEqual(rules(db), ['3:duplicate']);
  const second = run(db, GOOD, GOOD.replace('W-LEAD', 'W-NITR'));
  assert.deepEqual([second.accepted, second.rejected], [1, 1]);
  assert.equal(count(db, 'samples'), 1);
  assert.equal(count(db, 'sample_tests'), 2);
});

test('a bad row does not block a later good one', () => {
  const db = openDatabase(':memory:');
  run(db, GOOD.replace('2026-10-01', 'soon'), GOOD);
  assert.deepEqual(rules(db), ['2:bad_date']);
  assert.equal(count(db, 'sample_tests'), 1);
});

test('conflicting sample details are rejected, in one file and across files', () => {
  const db = openDatabase(':memory:');
  const conflict = 'A1,BIRCH,S1,water,2026-09-30,2026-10-02,W-NITR';
  run(db, GOOD, conflict);
  assert.deepEqual(rules(db), ['3:sample_conflict']);
  assert.equal(run(db, conflict).rejected, 1);
  assert.equal(count(db, 'samples'), 1);
});

test('two clients can use the same order number', () => {
  const db = openDatabase(':memory:');
  assert.equal(run(db, GOOD, GOOD.replace('BIRCH', 'CEDAR')).accepted, 2);
  assert.equal(count(db, 'orders'), 2);
});

test('the same file is never imported twice', () => {
  const db = openDatabase(':memory:');
  run(db, GOOD);
  assert.equal(run(db, GOOD).status, 'skipped');
  assert.equal(count(db, 'import_files'), 1);
});

test('files with the wrong header or a broken quote are refused', () => {
  const db = openDatabase(':memory:');
  assert.equal(importFile(db, 'x.csv', 'a,b\n1,2').status, 'refused');
  assert.equal(importFile(db, 'y.csv', '').status, 'refused');
  assert.equal(run(db, 'A1,"BIRCH').status, 'refused');
  assert.equal(count(db, 'import_files'), 0);
});

test('an unexpected failure leaves nothing half-loaded', () => {
  const db = openDatabase(':memory:');
  db.exec(`CREATE TRIGGER fail BEFORE INSERT ON sample_tests
           BEGIN SELECT RAISE(ABORT, 'disk problem'); END`);
  assert.throws(() => run(db, GOOD), /disk problem/);
  assert.equal(count(db, 'orders'), 0);
  assert.equal(count(db, 'import_files'), 0);
});

test('the weekly report groups due dates by Monday', () => {
  const db = openDatabase(':memory:');
  // Due Monday the 12th, Sunday the 18th and Monday the 19th of October 2026.
  run(db, GOOD, 'A2,BIRCH,S1,water,2026-10-08,2026-10-08,W-LEAD', 'A3,BIRCH,S1,water,2026-10-09,2026-10-09,W-LEAD');
  const rows = db.prepare(readSql('reports/7-tests-due-per-week.sql')).all();
  assert.deepEqual(rows.map((r) => [r.week_starting, r.tests_due]), [['2026-10-12', 2], ['2026-10-19', 1]]);
});
