-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       functions/01_func_get_tariff_version.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Purpose: LOOKUP. Returns the tariff version that is valid on a given date.
-- Called by: proc_generate_bill and pkg_voltguard_billing.proc_bill_all_unbilled.
-- Errors:  -20101 date missing, -20102 no version valid on that date, -20103 more than one valid.
CREATE OR REPLACE FUNCTION func_get_tariff_version (
    p_date IN DATE
) RETURN tariff_version.tariff_version_id%TYPE IS
    v_version_id tariff_version.tariff_version_id%TYPE;
BEGIN
    IF p_date IS NULL THEN
        RAISE_APPLICATION_ERROR(-20101, 'A date is required to find the tariff version.');
    END IF;

    SELECT tariff_version_id
    INTO   v_version_id
    FROM   tariff_version
    WHERE  p_date >= effective_from
    AND    (effective_to IS NULL OR p_date <= effective_to);

    RETURN v_version_id;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20102, 'No tariff version is valid on ' || TO_CHAR(p_date, 'YYYY-MM-DD') || '.');
    WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20103, 'More than one tariff version is valid on ' || TO_CHAR(p_date, 'YYYY-MM-DD') || '. Check the tariff dates.');
END func_get_tariff_version;
/
SHOW ERRORS
