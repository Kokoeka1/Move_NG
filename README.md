# MoveNG Data Platform: portfolio project brief

> **Read this first.** This project uses **synthetic data** that was generated for learning.
> The pipeline you build is the point, not the numbers. Never present the results as real
> findings about Lagos or about any real company. Say this clearly in your own README.

## 1. The business problem

MoveNG is a (fictional) ride-hailing company operating in Lagos. Every day the trip system
drops a CSV of that day's trips. Driver details come from a separate JSON export, and zone
details come from a reference list. The operations team has been building reports by hand in
spreadsheets, and the numbers keep disagreeing.

The Head of Operations wants one trusted place in Postgres, refreshed automatically every
morning, that can answer questions like:

- How many trips, how much revenue and what cancellation rate per day?
- Which pickup zones earn the most, and where do riders cancel the most?
- Which hours of the day have the highest cancellation rate?
- How do drivers compare (trips completed, revenue, average rating)?
- How does the payment mix (Cash, Card, Transfer, Wallet) look?
- Do rainy days look different from dry days? (This needs weather data.)

## 2. Data sources

| Source | Type | Location | Notes |
|---|---|---|---|
| Daily trips | CSV, one file per day | `data/incoming/trips_YYYY-MM-DD.csv` | 21 files, **8,113 rows in total**. Messy. Not every file looks the same |
| Drivers | JSON, nested | `data/drivers.json` | vehicle details are nested, some are missing, and a driver can appear more than once |
| Zones | CSV, reference | `data/reference/zones.csv` | 12 zones, coordinates are approximate |
| Weather | **API**, live | Open-Meteo historical archive | daily temperature and rainfall for Lagos |

**Weather API.** Read the official Open-Meteo documentation yourself (finding the right
parameters from the docs is part of the job). Base address of the archive endpoint:
`https://archive-api.open-meteo.com/v1/archive`. You need the coordinates of Lagos, a start
and end date matching your trip files, and the daily variables `temperature_2m_max` and
`precipitation_sum`. No key is needed. Open-Meteo data is licensed CC BY 4.0, so your README
must credit it, and the free tier is for non-commercial use, which covers a portfolio project.

## 3. Target architecture

```
 trips_*.csv ─┐
 drivers.json ─┼─►  Python: extract ─► validate / clean ─► load ─►  Postgres
 zones.csv ────┤                              │                      ├─ raw      (as received)
 weather API ──┘                              └─► rejected rows ──►  ├─ clean    (validated)
                                                                     ├─ rejected (with reasons)
                                         SQL scripts (run by Python) ─► gold (reporting tables)
```

Use separate Postgres schemas for the layers (for example `raw`, `clean`, `gold`). You choose
the table names. Write them down in your README.

## 4. Requirements

### A. Extract
1. Find and read **every** new trips file in `data/incoming/` without hard-coding names.
2. Read the drivers JSON, **flattening the nested vehicle fields**.
3. Read the zones file.
4. Call the weather API for the date range of the trips. Handle **timeouts, bad status
   codes and a failed call** sensibly, and retry a limited number of times. Decide what the
   pipeline does if the API is down and write that decision in your README.
5. Keep a copy of the data exactly as received (the `raw` layer) so you can reprocess later.
6. Stop with a clear error if a trips file is **missing a required column**.

### B. Validate and clean
Fixable problems must be **fixed**. Unfixable problems go to the rejected table with a
**reason**. Nothing is silently dropped. Duplicates are removed and **counted in the log**.

| Rule | Fix or reject |
|---|---|
| `trip_id` appears once (keep the first copy) | remove extra copies |
| text columns are consistent (status, payment method): trimmed, and standard spelling | fix |
| timestamps are valid. **Files do not all use the same format** | fix if parseable, else reject |
| `status` is one of: completed, cancelled_by_rider, cancelled_by_driver, no_driver_found | reject otherwise |
| `payment_method` is one of: Cash, Card, Transfer, Wallet | reject otherwise |
| pickup and dropoff zone exist in `zones.csv` | reject otherwise |
| `driver_id` exists in the drivers data. **It may be blank only when status is `no_driver_found`** | reject otherwise |
| for **completed** trips: fare greater than 0, distance greater than 0 and at most 150 km, dropoff after pickup | reject otherwise |
| cancelled trips are **not expected** to have a fare, distance, pickup or dropoff | blanks are valid |
| `rating`, if present, is 1 to 5 | reject otherwise |
| a driver appearing twice in the JSON | keep the most recent record (`updated_at`) |

### C. Load
1. **Safe to rerun.** Running the pipeline twice, or receiving a file that repeats earlier
   trips, must not create duplicates. Show that you tested this.
2. Loads happen inside **transactions**: all of a load succeeds, or none of it does.
3. Reject rows from a reprocessed file are replaced, not duplicated.
4. Processed files move to `data/archive/` **only after** a successful load.

### D. SQL layer (this is the "SQL" half of the project)
Write the reporting tables as **`.sql` files in `sql/`**, run in order by Python, and
re-runnable. Build at least these gold tables or views:

1. daily summary: trips, completed trips, revenue, cancellation rate
2. zone performance: pickup zone, trips, revenue, cancellation rate
3. hourly cancellation rate
4. driver performance: completed trips, revenue, average rating
5. payment mix by day or week
6. weather vs demand: daily trips and revenue joined to daily rainfall and temperature

Use joins, aggregations and at least one window function (for example ranking zones per day,
or a 7-day moving average).

### E. Operations
1. Logging to the console **and** a file: files found, rows read, duplicates removed, rows
   loaded, rows rejected by reason, and how long the run took.
2. A **reconciliation line** in the log: rows read = rows clean + rows rejected + duplicates
   removed. If it doesn't add up, the run should fail loudly.
3. All settings and secrets in `.env`. Provide `.env.example` and keep `.env` out of Git.
4. Scheduled to run automatically every day (Windows Task Scheduler or cron). Document it.

### F. Stretch goals (do these after the rest works)
- Tests for your validation rules (for example with `pytest`)
- A `pipeline_runs` table that records each run's counts and status
- Data-quality summary view: rejected rows by reason and by day
- A simple chart of your gold results in the README

## 5. Suggested build stages

| Stage | Goal | You're done when |
|---|---|---|
| 1 | Explore all sources in a notebook | you can list every kind of problem, per source, in your own words |
| 2 | Extract all three sources | you can load trips, drivers and weather into DataFrames from one script |
| 3 | Validate and clean | clean and rejected tables with reasons, counts reconcile |
| 4 | Load to Postgres, safely | a rerun changes nothing, a failed load leaves nothing half-written |
| 5 | SQL gold layer | six reporting tables, run by Python |
| 6 | Operate and publish | logging, scheduling, README, clean repository on GitHub |

## 6. Definition of done

- [ ] `python src/pipeline.py` runs end to end on a fresh database
- [ ] A second run changes nothing (and you can show it)
- [ ] Rejected rows are in a table with a reason, and every reason is explained in your README
- [ ] Reconciliation passes
- [ ] Gold tables exist, and the SQL is in `sql/`
- [ ] API failure is handled and documented
- [ ] The scheduled run is configured and documented
- [ ] No passwords anywhere in the repository or its history

## 7. What your own README must contain

An employer will probably read only this file. Include:

1. What the project does, in three sentences
2. The architecture diagram
3. How to run it (copy-paste commands, from a fresh clone)
4. A data dictionary for your main tables
5. **Design decisions and trade-offs** (for example: why duplicates are removed rather than
   rejected, what happens if the API is down, why some rows are fixed and others rejected)
6. Data-quality results: what was found, with counts
7. Example queries and their results
8. Limitations (synthetic data, no causal claims about weather) and what you'd do next
9. Credit for Open-Meteo data (CC BY 4.0)

## 8. Rules for working on it

- **Write the code yourself.** Asking for hints and reviews is good practice, because this is
  how real teams work. Pasting finished solutions in will leave you unable to explain your own
  project in an interview, so don't.
- Commit small and often, with clear messages.
- Never commit passwords, `.env`, `venv/` or log files.
- Keep a short log of decisions in `docs/DECISIONS.md`. A template is provided.
