-- Reference data ------------------------------------------------------------

CREATE TABLE IF NOT EXISTS clients (
    client_code TEXT PRIMARY KEY,
    client_name TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS tests (
    test_code       TEXT PRIMARY KEY,
    test_name       TEXT NOT NULL,
    matrix          TEXT NOT NULL,      -- the sample type this test is for
    turnaround_days INTEGER NOT NULL,   -- promised days from receipt to result
    max_hold_days   INTEGER NOT NULL    -- oldest a sample may be on arrival
);

-- Import tracking -----------------------------------------------------------

CREATE TABLE IF NOT EXISTS import_files (
    file_id       INTEGER PRIMARY KEY,
    file_name     TEXT NOT NULL,
    file_hash     TEXT NOT NULL UNIQUE,  -- stops the same file loading twice
    imported_at   TEXT NOT NULL,
    row_count     INTEGER NOT NULL DEFAULT 0,
    accepted_rows INTEGER NOT NULL DEFAULT 0,
    rejected_rows INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS import_errors (
    file_id     INTEGER NOT NULL REFERENCES import_files (file_id),
    line_no     INTEGER NOT NULL,
    client_code TEXT,
    rule        TEXT NOT NULL,
    detail      TEXT NOT NULL,
    PRIMARY KEY (file_id, line_no, rule)
);

-- Staging: one file at a time, every column as text, nothing rejected yet ----

CREATE TABLE IF NOT EXISTS staging_orders (
    file_id        INTEGER NOT NULL,
    line_no        INTEGER NOT NULL,
    order_ref      TEXT,
    client_code    TEXT,
    sample_ref     TEXT,
    matrix         TEXT,
    collected_date TEXT,
    received_date  TEXT,
    test_code      TEXT,
    PRIMARY KEY (file_id, line_no)
);

-- Harmless differences (spaces, upper or lower case) are fixed here.
CREATE VIEW IF NOT EXISTS clean_orders AS
SELECT file_id,
       line_no,
       UPPER(TRIM(order_ref))   AS order_ref,
       UPPER(TRIM(client_code)) AS client_code,
       UPPER(TRIM(sample_ref))  AS sample_ref,
       LOWER(TRIM(matrix))      AS matrix,
       TRIM(collected_date)     AS collected_date,
       TRIM(received_date)      AS received_date,
       UPPER(TRIM(test_code))   AS test_code
FROM staging_orders;

-- Rows with no error against them so far.
CREATE VIEW IF NOT EXISTS valid_orders AS
SELECT c.*
FROM clean_orders c
WHERE NOT EXISTS (
    SELECT 1
    FROM import_errors e
    WHERE e.file_id = c.file_id
      AND e.line_no = c.line_no
);

-- Final tables --------------------------------------------------------------

CREATE TABLE IF NOT EXISTS orders (
    order_id    INTEGER PRIMARY KEY,
    client_code TEXT NOT NULL REFERENCES clients (client_code),
    order_ref   TEXT NOT NULL,
    file_id     INTEGER NOT NULL REFERENCES import_files (file_id),
    UNIQUE (client_code, order_ref)
);

CREATE TABLE IF NOT EXISTS samples (
    sample_id      INTEGER PRIMARY KEY,
    order_id       INTEGER NOT NULL REFERENCES orders (order_id),
    sample_ref     TEXT NOT NULL,
    matrix         TEXT NOT NULL,
    collected_date TEXT NOT NULL,
    received_date  TEXT NOT NULL,
    UNIQUE (order_id, sample_ref)
);

CREATE TABLE IF NOT EXISTS sample_tests (
    sample_id INTEGER NOT NULL REFERENCES samples (sample_id),
    test_code TEXT NOT NULL REFERENCES tests (test_code),
    due_date  TEXT NOT NULL,
    PRIMARY KEY (sample_id, test_code)
);
