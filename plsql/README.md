# Phase V: PL/SQL development (VoltGuard Rwanda)

Student: Mihigo Wycliff, ID 29652, Tuesday group. Schema `MIHIGO_ADMIN` in `tue_29652_mihigo_voltguard_db`.

## What is in this folder

| Folder | Content |
|---|---|
| `functions/` | 4 functions: `func_get_tariff_version` (lookup), `func_calc_bill_amount` (calculation), `func_is_valid_reading` (validation), `func_is_meter_active` (validation / lookup) |
| `procedures/` | 5 procedures: `proc_register_customer`, `proc_onboard_customer`, `proc_log_tamper_event`, `proc_record_meter_reading`, `proc_generate_bill` |
| `packages/` | `pkg_voltguard_billing`: bulk billing procedure with an explicit cursor, BULK COLLECT and FORALL; one function; one private procedure |
| `analytics/` | 4 window-function queries, each with its business question |
| `install_all.sql` | all objects in the right order, to run once |
| `00_compile_check.sql` | proof that every object is VALID |
| `../tests/11_phase5_tests.sql` | all tests; results are stored in the table `TEST_RESULTS` |

Run order: `functions/01-04`, `procedures/01-05`, `packages/01-02` (or `install_all.sql`), then `00_compile_check.sql`, then the tests.

## Design answers

**1. Which business problem does each subprogram solve, and why in the database?**

| Subprogram | Problem it solves |
|---|---|
| `func_get_tariff_version` | Finds which RURA tariff is valid on a date, so a bill never uses the wrong price list. |
| `func_calc_bill_amount` | Prices a consumption step by step with the bands (for example 0-20, 20-50, 50+ kWh). |
| `func_is_valid_reading` | Tells if a new reading is acceptable (not lower than the previous one). |
| `func_is_meter_active` | Tells if a meter may receive readings (not INACTIVE or TAMPERED). |
| `proc_register_customer` | Adds a customer with a valid district and category. |
| `proc_onboard_customer` | Adds a customer and the first meter as one unit. |
| `proc_record_meter_reading` | Stores a cumulative reading and applies the tamper rule. |
| `proc_log_tamper_event` | Keeps the evidence of a tamper attempt and marks the meter TAMPERED. |
| `proc_generate_bill` | Creates one bill from two consecutive readings. |
| `pkg_voltguard_billing.proc_bill_all_unbilled` | Bills every reading that still has no bill, in bulk. |
| `pkg_voltguard_billing.func_unpaid_total` | Shows how much a customer still owes. |

The rules live in the database because every user of the system (a billing clerk, a mobile app, a report) must get
the same price and the same tamper decision. If the price rule were written in each application, two applications could
bill the same reading differently. In the database there is one copy, next to the data, and a rejected reading
never reaches the tables.

**2. How does the code keep working if a column type or size changes?**
Every variable and parameter that holds a column value is declared with `%TYPE` (for example
`customer.customer_name%TYPE`, `bill.total_amount%TYPE`), and the cursor rows use `%ROWTYPE`. If a column grows from
`VARCHAR2(100)` to `VARCHAR2(200)`, the code follows it without a change. The only fixed-size items are loop counters
and the audit message text, which is cut with `SUBSTR(..., 1, 400)` to the size of `AUDIT_LOG.DETAILS`.

**3. Which values may change, and how are they kept out of the code?**
- Prices and band limits are not in the code at all: they are rows of `TARIFF_BAND`, and the valid version comes from
  `TARIFF_VERSION` by date. A new RURA tariff is a data insert, not a code change.
- The bill status `UNPAID` and the batch size `100` are constants in the package specification
  (`c_status_unpaid`, `c_batch_size`), written once.
- Two literals remain in the code on purpose: the meter statuses `ACTIVE` and `TAMPERED`, because they are also fixed by
  the check constraint `ck_meter_status`.

**4. Which Oracle errors can each subprogram raise, and what does the user see?**
Oracle errors are caught by name or with `PRAGMA EXCEPTION_INIT`, and turned into `RAISE_APPLICATION_ERROR` messages
with a fixed number.

| Subprogram | Oracle error | User sees |
|---|---|---|
| `func_get_tariff_version` | NO_DATA_FOUND, TOO_MANY_ROWS | -20102 no tariff valid on that date; -20103 more than one |
| `func_calc_bill_amount` | (checked before the query) | -20111 negative kWh; -20112 no bands for that category |
| `func_is_meter_active` | NO_DATA_FOUND | -20131 meter does not exist |
| `proc_register_customer` | ORA-02291, ORA-01400, ORA-12899 | -20202 district or category not found; -20203 missing; -20204 name too long; -20201 blank name |
| `proc_onboard_customer` | ORA-00001 | -20211 meter number already exists, nothing saved; -20212 meter number missing |
| `proc_log_tamper_event` | any | -20241 tamper event could not be logged |
| `proc_record_meter_reading` | NO_DATA_FOUND, ORA-00001, user-defined `e_meter_not_active` | -20223 meter not found; -20226 reading already exists; -20224 meter not ACTIVE; -20225 tamper suspected; -20221 / -20222 bad value or date |
| `proc_generate_bill` | NO_DATA_FOUND, ORA-00001 | -20231 reading not found; -20232 first reading or no customer; -20233 already billed |
| `proc_bill_all_unbilled` | any | -20301 batch failed and was undone |
| `func_unpaid_total` | (checked before the query) | -20302 customer not found |

**5. Where does each COMMIT happen?**
The procedures do not commit. The program that calls them commits (my test script commits after each step). A procedure
does not know if it is one step of a larger job, so if it committed by itself, a later failure could not undo it.
`proc_onboard_customer`, `proc_generate_bill` and `proc_bill_all_unbilled` set a `SAVEPOINT` at the start and roll back to it
on failure, so each of them is all-or-nothing. The one deliberate exception is `proc_log_tamper_event`: it is an
`AUTONOMOUS_TRANSACTION` and commits alone, because the rejected reading is rolled back but the proof that someone tried to
turn the meter back must stay.

**6. What does each window function tell the business?**

| Query | What it shows | Decision |
|---|---|---|
| `01_district_revenue_rank` (RANK, RATIO_TO_REPORT) | Districts by total billed and their share | Where to put collection staff; which district bills little |
| `02_consumption_vs_previous` (LAG) | Change in kWh against the previous bill of the same meter | A jump or a drop is inspected for leaks, illegal use or a faulty meter |
| `03_running_total_billed` (SUM OVER, running) | Total billed to each meter so far | Who gets payment reminders first |
| `04_usage_quartiles` (NTILE) | Meters split into four usage groups | Inspect the top group; check the lowest group for bypassed meters |

**7. How do I prove everything compiled?**
Each script ends with `SHOW ERRORS`. `00_compile_check.sql` lists every function, procedure, package and package body
from `USER_OBJECTS` with its status, then counts the rows that are not `VALID` and the rows in `USER_ERRORS`. Both counts
must be 0. A screenshot of that output is in `screenshots/`.

**8. Naming convention and why it matters.**
`proc_` procedures, `func_` functions, `pkg_` packages, `cur_` cursors, `e_` exceptions, `p_` parameters, `v_` variables,
`c_` constants, `t_` collection types, `l_` collections, `sp_` savepoints. Script names start with a number for the run order.
With the prefix, a reader knows from the name alone what kind of object it is and where a value comes from (a parameter,
a local variable or a column), which prevents mistakes such as a variable with the same name as a column.

## How the transaction is proven

`tests/11_phase5_tests.sql` runs `proc_onboard_customer` with a meter number that already exists. The customer is inserted first and
the meter insert fails; the procedure rolls back to its savepoint, and the test shows the customer count did not change.
Another test shows that a caller `ROLLBACK` discards an uncommitted insert, and the last tests show the bills, readings,
meters and customers return to their starting counts after the test data is removed.

## Known limitation

The test script cleans up after itself, so the real data is unchanged, but the rows written to `AUDIT_LOG` by the
tamper test and the batch test stay, because an audit log is not deleted.
