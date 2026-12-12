CREATE OR REPLACE PROCEDURE proc_process_monthly_bill (
    p_meter_id IN NUMBER,
    p_bill_date IN DATE
) IS
    v_consumption NUMBER;
    v_tariff_rate NUMBER;
    v_bill_amount NUMBER;
BEGIN
    -- Calculate consumption
    SELECT MAX(cumulative_kwh) - MIN(cumulative_kwh) INTO v_consumption
    FROM METER_READING
    WHERE meter_id = p_meter_id AND reading_date BETWEEN ADD_MONTHS(p_bill_date, -1) AND p_bill_date;

    -- Get the applicable tariff rate
    SELECT tariff_rate INTO v_tariff_rate
    FROM TARIFF_BAND
    WHERE :v_consumption BETWEEN min_consumption AND max_consumption;

    -- Calculate the bill amount
    v_bill_amount := v_consumption * v_tariff_rate;

    -- Insert the bill into the BILL table
    INSERT INTO BILL (meter_id, bill_date, amount)
    VALUES (p_meter_id, p_bill_date, v_bill_amount);

    COMMIT;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20004, 'No applicable tariff found or no readings available.');
    WHEN OTHERS THEN
        ROLLBACK; 
        RAISE_APPLICATION_ERROR(-20002, 'An unexpected error occurred: ' || SQLERRM);
END;
/
