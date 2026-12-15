# Innovation: VoltGuard clerk app (user interface option)

**Name:** Mihigo Wycliff | **Student ID:** 29652 | **Group:** Tuesday | **PDB:** `tue_29652_mihigo_voltguard_db`

## What it does
A small web app for the billing clerk, connected to the real Oracle database:
- shows KPIs (number of bills, total billed, amount not yet paid) and the latest 15 bills;
- **Record a meter reading** calls the PL/SQL procedure `proc_record_meter_reading`;
- **Generate a bill** calls the PL/SQL procedure `proc_generate_bill`;
- shows whether data entry is allowed today (answer of `func_dml_check`, the Phase VI function);
- a read-only JSON page `/api/bills?meter=VG-0001` returns the bills of one meter (bind variable, no SQL injection);
- a "security test" button tries a direct INSERT, which the database must refuse.

The app contains **no business rule**. Procedures (Phase V) and triggers (Phase VI) decide. On a weekday the app
shows the database's own message, for example `ORA-20401: Action denied: INSERT on METER_READING is not allowed on weekdays...`

## Tool and versions
Python 3.15 (standard library web server, no web framework), python-oracledb 26.2 (thin mode, no Oracle client needed), Oracle Database 21c.

## Connect to the PDB and run
1. Check that the database listener is running and that `VG_CLERK` exists (script `database/security/01_roles_and_users.sql`).
2. In a Command Prompt, in this folder:
```
python -m pip install oracledb
set VG_CLERK_PASSWORD=<your_password>
python app.py
```
3. Open http://127.0.0.1:5000 in the browser.

Optional settings: `VG_DSN` (default `localhost:1521/tue_29652_mihigo_voltguard_db`) and `VG_USER` (default `VG_CLERK`).

## Security
- The app logs in as **VG_CLERK** (role `VG_EMPLOYEE`): SELECT and EXECUTE only. It has no INSERT, UPDATE or DELETE
  right, so it cannot bypass the procedures; the "direct INSERT" button proves it (ORA-01031).
- The weekday/holiday triggers still fire when the procedures insert, so the app cannot bypass the Phase VI rule.
- The password is read from an environment variable. No password or secret is stored in the repository.
- Every value goes to the database as a bind variable.

## How to show it live (about 3 minutes)
1. Open the app: the pill says `DENIED: WEEKDAY` (it is a weekday).
2. Record a reading: the database refuses with ORA-20401. Show the new `DENIED` line in `RULE_AUDIT_LOG` (SQL Developer).
3. In SQL Developer as MIHIGO_ADMIN: `UPDATE rule_settings SET setting_value='<next Sunday as YYYY-MM-DD>' WHERE setting_name='TEST_DATE'; COMMIT;`
4. Refresh the app: `ALLOWED`. Record a reading, then generate its bill.
5. Press the "direct INSERT" button: refused, no privilege.
6. Reset: `UPDATE rule_settings SET setting_value=NULL WHERE setting_name='TEST_DATE'; COMMIT;`

## Screenshots (save in `screenshots/`)
`app_home_denied.png`, `app_record_denied.png`, `app_allowed_record_ok.png`, `app_bill_created.png`, `app_direct_insert_refused.png`, `app_api_json.png`. The browser address bar and the PDB name shown in the app header must be visible.
