-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       tests/12_phase6_tests.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Tests the weekday/holiday rule, the audit log and the SQL injection protection.
-- The rule depends on today's date, so the script sets TEST_DATE (RULE_SETTINGS) to a chosen day before each test:
--   2026-12-14 = Monday (weekday)   2026-12-20 = Sunday (weekend)
--   2026-12-26 = Saturday AND Boxing Day (holiday)   2026-12-25 = Friday AND Christmas Day (holiday)
-- At the end TEST_DATE is emptied again, so the real date is used. Every result is stored in PHASE6_TEST_RESULTS
-- with the EXPECTED and the ACTUAL value.
SET ECHO ON
SET SERVEROUTPUT ON
SET LINESIZE 220
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user, SYS_CONTEXT('USERENV','CON_NAME') AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time FROM dual;

BEGIN EXECUTE IMMEDIATE 'DROP TABLE phase6_test_results PURGE'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
CREATE TABLE phase6_test_results (
    test_no   NUMBER(4)      NOT NULL,
    area      VARCHAR2(20)   NOT NULL,
    test_case VARCHAR2(120)  NOT NULL,
    expected  VARCHAR2(40),
    actual    VARCHAR2(40),
    result    VARCHAR2(4)    NOT NULL
) TABLESPACE voltguard_data;

DECLARE
    v_no        PLS_INTEGER := 0;
    v_dist      district.district_id%TYPE;
    v_cat       customer_category.category_id%TYPE;
    v_cust      customer.customer_id%TYPE;
    v_customers0 PLS_INTEGER;
    v_start     rule_audit_log.log_id%TYPE;
    v_n         PLS_INTEGER;
    v_n2        PLS_INTEGER;
    v_msg       VARCHAR2(400);

    PROCEDURE t (p_area IN VARCHAR2, p_case IN VARCHAR2, p_expected IN VARCHAR2, p_actual IN VARCHAR2) IS
    BEGIN
        v_no := v_no + 1;
        INSERT INTO phase6_test_results VALUES (v_no, p_area, p_case, p_expected, p_actual,
               CASE WHEN p_expected = p_actual THEN 'PASS' ELSE 'FAIL' END);
        COMMIT;
    END t;

    PROCEDURE set_day (p_day IN VARCHAR2) IS
    BEGIN
        UPDATE rule_settings SET setting_value = p_day WHERE setting_name = 'TEST_DATE';
        COMMIT;
    END set_day;

    FUNCTION denied_count RETURN PLS_INTEGER IS
        v PLS_INTEGER;
    BEGIN
        SELECT COUNT(*) INTO v FROM rule_audit_log WHERE result = 'DENIED';
        RETURN v;
    END denied_count;
BEGIN
    SELECT COUNT(*) INTO v_customers0 FROM customer;
    SELECT NVL(MAX(log_id), 0) INTO v_start FROM rule_audit_log;
    SELECT MIN(district_id) INTO v_dist FROM district;
    SELECT category_id INTO v_cat FROM customer_category WHERE category_name = 'Residential';

    -- ===== the function: weekday / holiday / allowed, including month and year ends =====
    t('FUNCTION', 'Monday 2026-12-14',                 'WEEKDAY', func_dml_check(DATE '2026-12-14'));
    t('FUNCTION', 'Sunday 2026-12-20',                 'ALLOWED', func_dml_check(DATE '2026-12-20'));
    t('FUNCTION', 'Saturday 2026-12-26 (Boxing Day)',  'HOLIDAY', func_dml_check(DATE '2026-12-26'));
    t('FUNCTION', 'Friday 2026-12-25 (holiday and weekday)', 'HOLIDAY', func_dml_check(DATE '2026-12-25'));
    t('FUNCTION', 'Thursday 2026-12-31 (year end)',    'WEEKDAY', func_dml_check(DATE '2026-12-31'));
    t('FUNCTION', 'Saturday 2027-01-02 (holiday, next year)', 'HOLIDAY', func_dml_check(DATE '2027-01-02'));
    t('FUNCTION', 'Saturday 2027-01-09 (normal weekend)', 'ALLOWED', func_dml_check(DATE '2027-01-09'));

    -- ===== weekday: INSERT, UPDATE and DELETE are denied =====
    set_day('2026-12-14');
    v_n := denied_count;
    BEGIN
        INSERT INTO customer (customer_name, district_id, category_id) VALUES ('TEST p6 weekday', v_dist, v_cat);
        t('WEEKDAY', 'INSERT on a Monday', '-20401', 'no error');
    EXCEPTION WHEN OTHERS THEN v_msg := SQLERRM; ROLLBACK; t('WEEKDAY', 'INSERT on a Monday', '-20401', TO_CHAR(SQLCODE)); END;
    BEGIN
        UPDATE customer SET customer_name = customer_name WHERE customer_id = (SELECT MIN(customer_id) FROM customer);
        t('WEEKDAY', 'UPDATE on a Monday', '-20401', 'no error');
    EXCEPTION WHEN OTHERS THEN ROLLBACK; t('WEEKDAY', 'UPDATE on a Monday', '-20401', TO_CHAR(SQLCODE)); END;
    BEGIN
        DELETE FROM customer WHERE customer_id = -1;
        t('WEEKDAY', 'DELETE on a Monday', '-20401', 'no error');
    EXCEPTION WHEN OTHERS THEN ROLLBACK; t('WEEKDAY', 'DELETE on a Monday', '-20401', TO_CHAR(SQLCODE)); END;
    t('WEEKDAY', 'the error message is clear (names the rule and the day)', 'Y',
      CASE WHEN v_msg LIKE '%not allowed on weekdays%' AND v_msg LIKE '%Monday%' THEN 'Y' ELSE 'N' END);
    DBMS_OUTPUT.PUT_LINE('Message shown to the user: ' || v_msg);
    BEGIN
        INSERT INTO meter_reading (meter_id, reading_date, kwh_value) VALUES (-1, SYSDATE, 0);
        t('WEEKDAY', 'INSERT into METER_READING on a Monday', '-20401', 'no error');
    EXCEPTION WHEN OTHERS THEN ROLLBACK; t('WEEKDAY', 'INSERT into METER_READING on a Monday', '-20401', TO_CHAR(SQLCODE)); END;
    BEGIN
        INSERT INTO bill (meter_reading_id, tariff_version_id, consumption_kwh, total_amount, issue_date)
        VALUES (-1, -1, 0, 0, SYSDATE);
        t('WEEKDAY', 'INSERT into BILL on a Monday (compound trigger)', '-20401', 'no error');
    EXCEPTION WHEN OTHERS THEN ROLLBACK; t('WEEKDAY', 'INSERT into BILL on a Monday (compound trigger)', '-20401', TO_CHAR(SQLCODE)); END;
    SELECT COUNT(*) INTO v_n2 FROM rule_audit_log WHERE result = 'DENIED';
    t('AUDIT', 'five denied attempts were saved although the statements were cancelled', TO_CHAR(v_n + 5), TO_CHAR(v_n2));

    -- ===== weekend: allowed =====
    set_day('2026-12-20');
    BEGIN
        INSERT INTO customer (customer_name, district_id, category_id) VALUES ('TEST p6 weekend', v_dist, v_cat)
        RETURNING customer_id INTO v_cust;
        COMMIT;
        t('WEEKEND', 'INSERT on a Sunday', 'inserted', 'inserted');
    EXCEPTION WHEN OTHERS THEN ROLLBACK; t('WEEKEND', 'INSERT on a Sunday', 'inserted', TO_CHAR(SQLCODE)); END;

    -- compound trigger counts the rows of one statement: 5 bills touched, ONE audit line with rows_affected = 5
    UPDATE bill SET status = status WHERE ROWNUM <= 5;
    ROLLBACK;
    SELECT COUNT(*) INTO v_n FROM rule_audit_log
     WHERE table_name = 'BILL' AND operation = 'UPDATE' AND result = 'ALLOWED' AND rows_affected = 5 AND log_id > v_start;
    t('COMPOUND', 'one audit line with rows_affected = 5 for a 5-row UPDATE on BILL', '1', TO_CHAR(v_n));

    -- ===== holiday: denied =====
    set_day('2026-12-26');
    BEGIN
        INSERT INTO customer (customer_name, district_id, category_id) VALUES ('TEST p6 holiday', v_dist, v_cat);
        t('HOLIDAY', 'INSERT on Saturday 2026-12-26 (Boxing Day)', '-20402', 'no error');
    EXCEPTION WHEN OTHERS THEN v_msg := SQLERRM; ROLLBACK; t('HOLIDAY', 'INSERT on Saturday 2026-12-26 (Boxing Day)', '-20402', TO_CHAR(SQLCODE)); END;
    t('HOLIDAY', 'the error message names the holiday', 'Y', CASE WHEN v_msg LIKE '%Boxing Day%' THEN 'Y' ELSE 'N' END);
    DBMS_OUTPUT.PUT_LINE('Message shown to the user: ' || v_msg);

    -- ===== audit log has the user's name =====
    SELECT COUNT(*) INTO v_n FROM rule_audit_log WHERE log_id > v_start AND username = SYS_CONTEXT('USERENV','SESSION_USER');
    SELECT COUNT(*) INTO v_n2 FROM rule_audit_log WHERE log_id > v_start;
    t('AUDIT', 'every attempt of this run is logged with the user name', TO_CHAR(v_n2), TO_CHAR(v_n));

    -- ===== SQL injection =====
    t('INJECTION', 'safe function: attack text is searched as a name (0 matches)', '0', TO_CHAR(func_count_customers('nobody'' OR ''1''=''1')));
    t('INJECTION', 'safe function: a normal name still works (1 match)', '1', TO_CHAR(func_count_customers('TEST p6 weekend')));

    -- ===== cleanup (weekend date), then back to the real date =====
    set_day('2026-12-20');
    DELETE FROM customer WHERE customer_name LIKE 'TEST p6%';
    COMMIT;
    set_day(NULL);
    SELECT COUNT(*) INTO v_n FROM customer;
    t('CLEANUP', 'customers back to the starting count', TO_CHAR(v_customers0), TO_CHAR(v_n));
    t('CLEANUP', 'the rule uses the real date again', TO_CHAR(TRUNC(SYSDATE), 'YYYY-MM-DD'), TO_CHAR(func_effective_date, 'YYYY-MM-DD'));
END;
/

-- RESULT FOR THE SCREENSHOT
COLUMN area      FORMAT A10
COLUMN test_case FORMAT A75
COLUMN expected  FORMAT A10
COLUMN actual    FORMAT A10
SELECT test_no, area, test_case, expected, actual, result FROM phase6_test_results ORDER BY test_no;

SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, COUNT(*) AS tests,
       SUM(CASE WHEN result = 'PASS' THEN 1 ELSE 0 END) AS passed,
       SUM(CASE WHEN result = 'FAIL' THEN 1 ELSE 0 END) AS failed
FROM   phase6_test_results;
