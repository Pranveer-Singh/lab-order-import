-- Invented clients and tests. The limits are examples, not real lab rules.

INSERT OR IGNORE INTO clients (client_code, client_name) VALUES
    ('BIRCH', 'Birchwater Township'),
    ('CEDAR', 'Cedar Lane Campground'),
    ('ELMFD', 'Elmfield Foods'),
    ('FERNS', 'Fernside Farm Co-op'),
    ('MAPLE', 'Maple Ridge School Board'),
    ('OAKHL', 'Oak Hill Developers');

INSERT OR IGNORE INTO tests
    (test_code, test_name, matrix, turnaround_days, max_hold_days) VALUES
    ('W-ECOLI', 'E. coli in water',        'water', 3,  2),
    ('W-LEAD',  'Lead in water',           'water', 10, 28),
    ('W-NITR',  'Nitrate in water',        'water', 5,  5),
    ('S-METAL', 'Metals in soil',          'soil',  12, 60),
    ('S-PH',    'pH of soil',              'soil',  4,  14),
    ('F-MOIST', 'Moisture in food',        'food',  4,  7),
    ('F-SALM',  'Salmonella in food',      'food',  6,  3);
