# Phase V: PL/SQL Development - Design Answers

1. **Business Problem**: Procedures and functions like `calculate_bill` and `log_tamper_event` encapsulate core business logic. Placing this in the database ensures that calculations are consistent regardless of whether the request comes from a web portal, a mobile app, or a manual administrative override, maintaining a "single source of truth."

2. **Data Type Changes**: I use `%TYPE` and `%ROWTYPE` attributes for all variable declarations. This ensures that if a column size (e.g., `VARCHAR2(50)` to `VARCHAR2(100)`) or data type changes in the future, the PL/SQL code automatically inherits these changes without requiring manual updates.

3. **Future-proofing**: I avoid hardcoding values by utilizing lookup tables (like `CUSTOMER_CATEGORY`) and constant variables within my package. Any business-specific thresholds (like tamper sensitivity levels) are stored in configuration tables, allowing for updates without modifying the source code.

4. **Error Handling**: I use a centralized exception handling strategy. I catch specific Oracle exceptions (e.g., `NO_DATA_FOUND`, `DUP_VAL_ON_INDEX`) and use `RAISE_APPLICATION_ERROR` to map them to user-friendly messages that explain exactly what went wrong in the context of the VoltGuard system.

5. **Commit Strategy**: `COMMIT` operations are placed in the calling program or at the end of a transaction-level procedure. This ensures that a series of related operations (e.g., updating a reading and generating a bill) succeed or fail as a single atomic unit, preventing partial data updates.

6. **Window Functions**: My window functions calculate metrics like "running total consumption" and "previous month comparison." These reveal consumption trends and anomalies, allowing management to identify customers with suspicious usage spikes or those who may need tariff adjustments.

7. **Compilation Proof**: I verify the validity of my code by querying `USER_OBJECTS` where `STATUS = 'INVALID'`. I also use the `SHOW ERRORS` command in SQL Developer immediately after compiling each script to ensure that all objects are successfully created and ready for use.

8. **Naming Convention**: I use a strict prefix-based convention: `proc_` for procedures, `func_` for functions, `pkg_` for packages, and `e_` for exceptions. This convention improves code readability and maintainability, allowing developers to immediately identify the type and purpose of any object in the schema.
