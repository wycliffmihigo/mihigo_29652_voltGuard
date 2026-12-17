# VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor

> An Oracle PL/SQL database that bills every meter reading with the tariff valid on its date, rejects and logs suspicious readings, and enforces a weekday/holiday rule with a full audit log.

![Oracle](https://img.shields.io/badge/Oracle-21c%20PL%2FSQL-F80000)
![UI](https://img.shields.io/badge/UI-Python%20web%20app-blue)
![Data licence](https://img.shields.io/badge/data%20licence-CC%20BY%204.0-green)
![Status](https://img.shields.io/badge/status-all%20phases%20complete-green)

| | |
|---|---|
| **Student** | Mihigo Wycliff (ID 29652) |
| **Group** | Tuesday |
| **Course** | INSY 8311, Database Development with PL/SQL |
| **Instructor** | Eric Maniraguha |
| **Domain** | Energy and Utilities |
| **PDB name** | `tue_29652_mihigo_voltguard_db` (schema `MIHIGO_ADMIN`) |
| **Repository** | https://github.com/wycliffmihigo/mihigo_29652_voltGuard |

## Contents
1. [Problem and objectives](#problem-statement)
2. [Data source](#data-source)
3. [Business process](#business-process-phase-i)
4. [Database design](#database-design-phase-ii-and-iv)
5. [How to run](#how-to-run)
6. [PL/SQL, triggers and security](#plsql-triggers-and-security)
7. [Innovation](#innovation)
8. [Data pipeline, challenges and future work](#data-pipeline)
9. [Repository structure](#repository-structure)
10. [Project progress](#project-progress)
11. [References](#references)

## Problem statement
A utility must apply the correct tariff to every meter reading, and tariffs change: the Rwanda Utilities Regulatory Authority
(RURA) revised the electricity end-user tariff with effect from 1 October 2025. Faulty or manipulated readings and billing errors are a
recognised source of lost revenue, called non-technical losses (Glauner et al., 2016). Without rules inside the
database, a reading lower than the previous one, or a bill calculated with an outdated tariff, can pass unnoticed.
Public information shows how customers buy prepaid electricity, but not how readings are validated and audited.
VoltGuard models that part: reading validation, tariff-accurate billing and an audit trail.

## Objectives
**Main objective:** build an Oracle PL/SQL database that bills meter readings with the correct versioned tariff and
rejects and logs suspicious readings.

**Specific objectives**
1. Normalise real consumption data and the RURA tariff documents into 3NF tables.
2. Store tariffs by effective date and bill each reading with the tariff version valid on that date.
3. Reject any reading lower than the previous one and log the attempt.
4. Audit every change attempt and restrict when and by whom data can be changed (weekday/holiday rule, roles).
5. Give staff an easy app to enter readings and generate bills, with the rules still enforced by the database.

## Data source
| Data | Type | Source |
|---|---|---|
| Household consumption | Real | UCI Machine Learning Repository, *Individual Household Electric Power Consumption* (Hebrail & Berard, 2012): 2,075,259 measurements, 9 attributes, December 2006 to November 2010, one household in Sceaux, France, about 1.25% missing values. [Dataset page](https://archive.ics.uci.edu/dataset/235/individual+household+electric+power+consumption) · [DOI](https://doi.org/10.24432/C58K54) |
| Tariffs (current) | Real | RURA public notice of 17 September 2025, effective 1 October 2025. [PDF](https://www.rura.rw/fileadmin/user_upload/RURA/Documents/Tariffs/Public_Notice_on_Electricity_End_User_Tariff__October_2025_.pdf) |
| Tariffs (previous) | Real | RURA Board Decision N°01/BD/ER-EWS/RURA/2020, effective 21 January 2020. [PDF](https://www.rura.rw/fileadmin/user_upload/RURA/Documents/Tariffs/Board_Decision_on_Electricity_End_User_Tariffs_in_Rwanda.pdf) |
| Customers, meters, districts | Simulated, labelled as such | 30 real district names; 20 simulated customers ("Simulated customer 01" to "20") and 20 meters |

- **Licence:** CC BY 4.0, confirmed on the UCI page. It allows sharing and adaptation for any purpose with credit.
- **Size:** zip 20,640,916 bytes (about 19.7 MiB), extracted file about 127 MiB, 2,075,259 rows. The unedited zip is in `data/raw/`.
- **Dataset card:** [`data/dataset_card.md`](data/dataset_card.md) (format, quality counts, columns). Notes on real versus simulated data: [`data/DATA_NOTES.md`](data/DATA_NOTES.md).
- **No personal data:** one household, only electrical measurements.
- The French household gives a real consumption *pattern*, not Rwandan usage (limitation). Values are used as in the UCI file.

## Business process (Phase I)
- **Process:** meter reading and billing: record the reading, validate it against history (regressive values or possible tampering), apply the versioned RURA tariff, calculate the energy charge and generate the bill.
- **Modeling tool:** draw.io (diagrams.net). **Published diagram:** [open the diagram](https://viewer.diagrams.net/?tags=%7B%7D&lightbox=1&highlight=0000ff&edit=_blank&layers=1&nav=1&dark=auto#G19tTn0oAWQrUKiVlDk6lFtFjBSTm7gpMA)
- Files: [`docs/business_process/business_process_diagram.pdf`](docs/business_process/business_process_diagram.pdf) and the [explanation](docs/business_process/business_process_explanation.pdf).

## Database design (Phase II and IV)
[Open ERD](https://github.com/wycliffmihigo/mihigo_29652_voltguard/blob/main/docs/design/erd.png)

![ERD](docs/design/erd.png)

- Data dictionary: [`docs/design/data_dictionary.md`](docs/design/data_dictionary.md). Normalisation UNF to 3NF: [`docs/design/normalization.md`](docs/design/normalization.md).
- **13 tables:** `DISTRICT`, `CUSTOMER_CATEGORY`, `CUSTOMER`, `METER`, `METER_READING`, `TARIFF_VERSION`, `TARIFF_BAND`, `BILL`, `TAMPER_EVENT`, `AUDIT_LOG`, `POWER_READING`, `CIRCUIT`, `CIRCUIT_READING`; Phase VI adds `HOLIDAYS`, `RULE_AUDIT_LOG`, `RULE_SETTINGS`.
- Named constraints (`pk_`, `fk_`, `uq_`, `ck_`, `nn_`), identity keys, separate tablespaces `voltguard_data`, `voltguard_idx`, `voltguard_temp`.

## How to run
Run the scripts in this order. The "Run as" line in each script header says which user and container to use.

| Step | Script | Run as |
|---|---|---|
| 1 | `database/setup/01_create_pdb.sql` | SYS AS SYSDBA, CDB root |
| 2 | `database/setup/02_create_user.sql` | SYS AS SYSDBA |
| 3 | `database/setup/03_tablespaces.sql` | `mihigo_admin` in the PDB |
| 4 | `database/setup/04_archive_log.sql` (on your own computer only) | SYS AS SYSDBA, CDB root |
| 5 | `database/setup/05_verify.sql`, `06_em_express.sql` | `mihigo_admin` / SYS |
| 6 | `database/ddl/01_create_tables.sql` to `04_views.sql` | `mihigo_admin` |
| 7 | `database/dml/05_staging_load.sql`, `06_clean.sql`, `07_load_tables.sql` | `mihigo_admin` |
| 8 | `database/tests/08_constraint_tests.sql`, `09_cascade_tests.sql`, `10_validation.sql` | `mihigo_admin` |
| 9 | `plsql/install_all.sql` (all Phase V functions, procedures, package) | `mihigo_admin` |
| 10 | `tests/11_phase5_tests.sql` (**run on a weekend date, see note**) | `mihigo_admin` |
| 11 | `plsql/triggers/install_phase6.sql` (tables, holidays, triggers) | `mihigo_admin` |
| 12 | `plsql/security/01_func_count_customers.sql`, `database/security/01_roles_and_users.sql` | `mihigo_admin` |
| 13 | `tests/12_phase6_tests.sql`, then `13`, `14`, `15` as `VG_CLERK` / `VG_GUEST`, `queries/audit_queries.sql` | see headers |
| 14 | `plsql/security/02_sql_injection_demo.sql` | `mihigo_admin` |
| 15 | `trace/01` to `04` and TKPROF (see `trace/README.md`) | `mihigo_admin` |
| 16 | Innovation app (see [`innovation/README.md`](innovation/README.md)) | Python |

**Note:** since Phase VI the database refuses INSERT, UPDATE and DELETE on `CUSTOMER`, `METER_READING` and `BILL` from Monday to Friday and on holidays. To run tests or the app on a weekday, the owner sets a test date: `UPDATE rule_settings SET setting_value = '<a Sunday as YYYY-MM-DD>' WHERE setting_name = 'TEST_DATE'; COMMIT;` and resets it to `NULL` afterwards.

## PL/SQL, triggers and security
| Area | Objects | What they do |
|---|---|---|
| Functions | `func_get_tariff_version`, `func_calc_bill_amount`, `func_is_valid_reading`, `func_is_meter_active` | Find the tariff valid on a date, price consumption by progressive bands, validate readings and meter status |
| Procedures | `proc_register_customer`, `proc_onboard_customer`, `proc_record_meter_reading`, `proc_generate_bill`, `proc_log_tamper_event` | Business tasks with checks, savepoints, user-defined and `RAISE_APPLICATION_ERROR` exceptions; a reading lower than the previous one is rejected and logged by an autonomous transaction |
| Package | `pkg_voltguard_billing` | Bulk billing with a cursor, `BULK COLLECT LIMIT` and `FORALL`; `func_unpaid_total` |
| Analytics | 4 window-function queries in `plsql/analytics/` | District revenue rank, consumption versus previous reading, running total, usage quartiles |
| Triggers | `trg_customer_rule`, `trg_meter_reading_rule` (simple), `trg_bill_rule` (compound) | Deny INSERT/UPDATE/DELETE on weekdays and public holidays with a clear message (ORA-20401, ORA-20402) |
| Audit log | `RULE_AUDIT_LOG`, `proc_log_rule_attempt` (autonomous) | Every attempt, allowed or denied, with user, date and time, table, operation and result; denied attempts survive the rollback |
| Security | Roles `VG_EMPLOYEE`, `VG_AUDITOR`; users `VG_CLERK`, `VG_AUDITOR_USER`, `VG_GUEST` | Least privilege: employees can only read and EXECUTE procedures; the guest can only log in |
| SQL injection | `func_count_customers` (bind variable) and a demo with an unsafe copy | The injection attempt returns 0 rows on the safe version |
| Tracing | `trace/`, [`docs/phase6_report.pdf`](docs/phase6_report.pdf) | SQL Trace and TKPROF compare 100 single inserts with one set-based insert |

Evidence (with the PDB name visible) is in [`screenshots/`](screenshots/).

## Innovation
**Option:** user interface. **Tool:** a small Python web app (standard library web server and `python-oracledb`) that connects to the real PDB as the low-privilege user `VG_CLERK`.
It shows bill KPIs and the latest bills, records a meter reading by calling `proc_record_meter_reading`, generates a bill by calling `proc_generate_bill`, and offers a read-only JSON page. The business rules stay in PL/SQL: on a weekday the Phase VI trigger refuses the insert and the app shows the database's message.
**Why not Oracle APEX (Phase 0 plan):** APEX is not part of the database installation on my computer and installing it was not possible in the time available, so I built the same user interface with Python, which the brief also lists.
Folder with source, instructions and screenshots: [`innovation/`](innovation/README.md).

## Data pipeline
[Open data pipeline diagram](https://github.com/wycliffmihigo/mihigo_29652_voltguard/blob/main/docs/pipeline/data_pipeline.png)
![Data pipeline](docs/pipeline/data_pipeline.png)

### Challenges and how I solved them
- **Data size:** the raw UCI file (127 MiB) is above GitHub's upload limit, so the unedited zip is stored in `data/raw/` and a small sample is committed.
- **Data quality:** 25,979 rows (1.25%) had missing values written as `?`; they were counted in the dataset card and handled in the cleaning script.
- **Design:** the raw file is one flat table; normalising it to 3NF gave 13 tables, and tariffs needed versions and bands because the first band changed from 15 kWh (2020) to 20 kWh (2025).
- **Errors during build:** re-running scripts gave `ORA-00955` (object exists), and some tests failed on column sizes (`ORA-12899`, `ORA-01438`); I made scripts re-runnable and corrected the columns and test values.
- **Testing a weekday rule on a weekday:** I added a `TEST_DATE` setting that only the owner can change, so weekend and holiday behaviour can be tested at any time.
- **Regional settings:** my computer uses French settings, so the weekday test uses the ISO week instead of day names.
- **Tools:** GitHub web upload truncated a long file once, and Python packages could not be installed without internet, so the app was written to need only `oracledb`.

### Future work
- Load moveable holidays (Easter, Eid) automatically each year, because the administrator now adds them by hand.
- Replace the demo passwords with a proper secret store and use connection pooling in the app.
- Move the interface to Oracle APEX with an ORDS REST endpoint so customers can look up their own bill.
- Use real Rwandan smart-meter data and add anomaly detection to find tampering earlier.
- Add the VAT and the regulatory fee to the bill, which the RURA prices exclude.

## Repository structure
```
mihigo_29652_voltGuard/
├── README.md
├── data/                 raw/ · dataset_card.md · DATA_NOTES.md · samples
├── docs/
│   ├── research/         research_log.md
│   ├── proposal/         proposal.pdf
│   ├── business_process/ diagram and explanation
│   ├── design/           normalization.md · erd.png · data_dictionary.md
│   ├── pipeline/         data_pipeline.png
│   ├── presentation/     final presentation (.pptx)
│   └── phase6_report.pdf
├── database/             setup/ · ddl/ · dml/ · security/ · tests/
├── plsql/                procedures/ · functions/ · packages/ · analytics/ · triggers/ · security/
├── queries/              test_queries.sql · audit_queries.sql
├── tests/                11 to 15 test scripts
├── trace/                SQL Trace scripts and TKPROF output
├── innovation/           README.md · app.py · screenshots/
└── screenshots/          evidence showing the PDB name
```

## Project progress
| Phase | Topic | Status |
|---|---|---|
| 0 | Research, proposal, presentation and repository | Done |
| I | Business process modelling | Done |
| II | Data sourcing and normalization | Done |
| III | PDB creation | Done |
| IV | Tables, constraints, indexes, views, data loading and validation | Done |
| V | PL/SQL: functions, procedures, package, window-function analytics | Done |
| VI | Weekday/holiday rule, triggers, audit log, security, SQL injection, tracing | Done |
| VII | Documentation, innovation and final presentation | Done |

## References
- Glauner, P., Meira, J. A., Valtchev, P., State, R., & Bettinger, F. (2016). The challenge of non-technical loss detection using artificial intelligence: A survey. *arXiv*. https://arxiv.org/abs/1606.00626
- Hebrail, G., & Berard, A. (2012). *Individual household electric power consumption* [Data set]. UCI Machine Learning Repository. https://doi.org/10.24432/C58K54
- Oracle. (n.d.). *Autonomous transactions*. In *Database PL/SQL language reference*. Oracle Help Center. https://docs.oracle.com/en/database/oracle/oracle-database/23/lnpls/autonomous-transactions.html
- Rwanda Utilities Regulatory Authority. (2020). *Decision N°01/BD/ER-EWS/RURA/2020 of 17/01/2020 reviewing the end user electricity tariffs in Rwanda* [Board decision]. https://www.rura.rw/fileadmin/user_upload/RURA/Documents/Tariffs/Board_Decision_on_Electricity_End_User_Tariffs_in_Rwanda.pdf
- Rwanda Utilities Regulatory Authority. (2025). *Electricity end-user tariff* [Public notice]. https://www.rura.rw/fileadmin/user_upload/RURA/Documents/Tariffs/Public_Notice_on_Electricity_End_User_Tariff__October_2025_.pdf

More sources are in [`docs/research/research_log.md`](docs/research/research_log.md).

