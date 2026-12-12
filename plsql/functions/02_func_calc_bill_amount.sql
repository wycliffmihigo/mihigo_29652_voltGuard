-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       functions/02_func_calc_bill_amount.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Purpose: CALCULATION. Prices a consumption in kWh with the step-by-step bands of one tariff version and one
--          customer category. Each band charges only the kWh that fall inside it (0-20 at one rate, 20-50 at the next...).
-- Called by: proc_generate_bill and pkg_voltguard_billing.proc_bill_all_unbilled.
-- Errors:  -20111 consumption missing or negative, -20112 no bands for that version and category.
CREATE OR REPLACE FUNCTION func_calc_bill_amount (
    p_kwh               IN NUMBER,
    p_tariff_version_id IN tariff_band.tariff_version_id%TYPE,
    p_category_id       IN tariff_band.category_id%TYPE
) RETURN bill.total_amount%TYPE IS
    v_band_count PLS_INTEGER;
    v_total      NUMBER;
BEGIN
    IF p_kwh IS NULL OR p_kwh < 0 THEN
        RAISE_APPLICATION_ERROR(-20111, 'Consumption must be zero or more kWh.');
    END IF;

    SELECT COUNT(*)
    INTO   v_band_count
    FROM   tariff_band
    WHERE  tariff_version_id = p_tariff_version_id
    AND    category_id       = p_category_id;

    IF v_band_count = 0 THEN
        RAISE_APPLICATION_ERROR(-20112, 'No tariff bands exist for this tariff version and customer category.');
    END IF;

    -- kWh inside a band = the smaller of (consumption, band top) minus the band bottom, never below zero.
    -- A band with no top (band_max_kwh is NULL) is open-ended, so its top is the consumption itself.
    SELECT NVL(SUM(GREATEST(LEAST(p_kwh, NVL(band_max_kwh, p_kwh)) - band_min_kwh, 0) * rate_per_kwh), 0)
    INTO   v_total
    FROM   tariff_band
    WHERE  tariff_version_id = p_tariff_version_id
    AND    category_id       = p_category_id;

    RETURN ROUND(v_total, 2);
END func_calc_bill_amount;
/
SHOW ERRORS
