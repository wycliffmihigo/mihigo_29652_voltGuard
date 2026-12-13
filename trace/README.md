# Trace files (Phase VI)

Two transactions were traced with SQL Trace and formatted with TKPROF:

| File | Transaction |
|---|---|
| `tx1_row_by_row.txt` | 100 meter readings inserted one by one (100 INSERT statements, the trigger fires 100 times) |
| `tx2_set_based.txt`  | the same 100 readings inserted by one `INSERT ... SELECT` (the trigger fires once) |

Commands used (run in a terminal on the database server, in the folder that holds the raw `.trc` files):

    tkprof <raw_trace_tx1>.trc tx1_row_by_row.txt sys=no sort=exeela
    tkprof <raw_trace_tx2>.trc tx2_set_based.txt   sys=no sort=exeela

`sys=no` hides Oracle's own internal SQL; `sort=exeela` shows the statements that took the longest to execute first.
The scripts that produced the trace are `01_trace_setup.sql`, `02_trace_tx1_row_by_row.sql`,
`03_trace_tx2_set_based.sql` and `04_trace_cleanup.sql`.
