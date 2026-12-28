# Lab order import

Clients send a laboratory their test orders as CSV files, and the files are never perfect. This project checks each file, loads the good rows into a SQL database, and records why every other row was rejected, so the client can be told exactly what to fix.

I worked on laboratory systems, where getting client data in cleanly was a big part of the job. This is a small example of that kind of problem, written from scratch. **The laboratory, clients, tests, limits and orders are all invented, and nothing here comes from a past employer.** I built it with AI assistance.

## Run it

You need [Node.js](https://nodejs.org) 22.13 or newer. There is nothing else to install.

```
npm run import
npm run report
npm test
```

To start again, delete `lab.db`.

## What you will see

The sample files have mistakes planted in them:

```
orders-2026-09.csv: 51 accepted, 5 rejected
orders-2026-10.csv: 38 accepted, 4 rejected
orders-2026-11.csv: 45 accepted, 6 rejected
orders-2026-12.csv: 43 accepted, 4 rejected
orders-wrong-layout.csv: refused (expected columns: order_ref, ...)
```

One of the seven reports, showing which clients need help with their files:

| Client | Accepted | Rejected | Rejected % |
| --- | --- | --- | --- |
| Oak Hill Developers | 24 | 5 | 17.2 |
| Cedar Lane Campground | 23 | 3 | 11.5 |
| Fernside Farm Co-op | 20 | 2 | 9.1 |
| Maple Ridge School Board | 23 | 2 | 8.0 |
| Elmfield Foods | 49 | 4 | 7.5 |
| Birchwater Township | 38 | 1 | 2.6 |

## How it works

1. **Read.** JavaScript reads the CSV and copies it into a staging table as plain text.
2. **Check.** [`sql/validate.sql`](sql/validate.sql) runs nine rules, such as unknown client, impossible date or duplicate test. Each broken rule is saved with its line number and a plain explanation.
3. **Load.** [`sql/load.sql`](sql/load.sql) copies the remaining rows into orders, samples and tests, and works out each due date.
4. **Report.** [`sql/reports`](sql/reports) has seven queries, covering rejected rows, monthly volume, results due each week, samples that arrived too old to test, and more.

## Design choices

- **Good rows load even when others fail.** One typing mistake should not hold up a whole order file.
- **Fix only what is harmless.** Extra spaces and letter case are corrected. A date like 03/04/2026 is rejected, because guessing the month could be wrong.
- **Report every problem at once,** so the client does not fix one error only to hit the next.
- **A file is processed fully or not at all.** Each file is one database transaction.
- **The same file cannot load twice,** even if it is renamed, because its contents are fingerprinted.

## What I would add for real use

- SQL Server instead of SQLite, which is used here so anyone can run the project in a minute. The date functions would need rewriting.
- A schedule, and an email to the client listing rejected rows.
- A screen for staff to correct and resubmit a rejected row.
