-- ============================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:      02_constraints.sql
-- Run as:      mihigo_admin, connected to the PDB tue_29652_mihigo_voltguard_db
-- ============================================================

SET ECHO ON
SET LINESIZE 200
-- Who, where and when (shown on every screenshot).
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user,
       SYS_CONTEXT('USERENV','CON_NAME')     AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time
FROM   dual;

-- Task 3 and 4: add named constraints. Tables are empty, so every constraint is created ENABLED and VALIDATED.
-- Primary keys and unique constraints create an index: USING INDEX TABLESPACE keeps those indexes in voltguard_idx.

-- ---------- PRIMARY KEYS ----------
ALTER TABLE district          ADD CONSTRAINT pk_district          PRIMARY KEY (district_id)      USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE customer_category ADD CONSTRAINT pk_customer_category PRIMARY KEY (category_id)      USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE customer          ADD CONSTRAINT pk_customer          PRIMARY KEY (customer_id)      USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE meter             ADD CONSTRAINT pk_meter             PRIMARY KEY (meter_id)         USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE power_reading     ADD CONSTRAINT pk_power_reading     PRIMARY KEY (power_reading_id) USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE circuit           ADD CONSTRAINT pk_circuit           PRIMARY KEY (circuit_id)       USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE circuit_reading   ADD CONSTRAINT pk_circuit_reading   PRIMARY KEY (power_reading_id, circuit_id) USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE meter_reading     ADD CONSTRAINT pk_meter_reading     PRIMARY KEY (meter_reading_id) USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE tariff_version    ADD CONSTRAINT pk_tariff_version    PRIMARY KEY (tariff_version_id) USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE tariff_band       ADD CONSTRAINT pk_tariff_band       PRIMARY KEY (tariff_band_id)   USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE bill              ADD CONSTRAINT pk_bill              PRIMARY KEY (bill_id)          USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE tamper_event      ADD CONSTRAINT pk_tamper_event      PRIMARY KEY (tamper_id)        USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE audit_log         ADD CONSTRAINT pk_audit_log         PRIMARY KEY (audit_id)         USING INDEX TABLESPACE voltguard_idx;

-- ---------- UNIQUE ----------
ALTER TABLE district          ADD CONSTRAINT uq_district_district_name   UNIQUE (district_name)  USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE customer_category ADD CONSTRAINT uq_customer_category_category_name UNIQUE (category_name) USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE meter             ADD CONSTRAINT uq_meter_meter_number       UNIQUE (meter_number)  USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE power_reading     ADD CONSTRAINT uq_power_reading_meter_ts   UNIQUE (meter_id, reading_ts) USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE circuit           ADD CONSTRAINT uq_circuit_circuit_name     UNIQUE (circuit_name)  USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE meter_reading     ADD CONSTRAINT uq_meter_reading_meter_date UNIQUE (meter_id, reading_date) USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE tariff_version    ADD CONSTRAINT uq_tariff_version_effective_from UNIQUE (effective_from) USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE tariff_band       ADD CONSTRAINT uq_tariff_band_version_cat_min UNIQUE (tariff_version_id, category_id, band_min_kwh) USING INDEX TABLESPACE voltguard_idx;
ALTER TABLE bill              ADD CONSTRAINT uq_bill_meter_reading_id    UNIQUE (meter_reading_id) USING INDEX TABLESPACE voltguard_idx;

-- ---------- CHECK ----------
ALTER TABLE meter           ADD CONSTRAINT ck_meter_status               CHECK (status IN ('ACTIVE','INACTIVE','TAMPERED'));
ALTER TABLE power_reading   ADD CONSTRAINT ck_power_reading_active_power_kw    CHECK (active_power_kw >= 0);
ALTER TABLE power_reading   ADD CONSTRAINT ck_power_reading_reactive_power_kvar CHECK (reactive_power_kvar >= 0);
ALTER TABLE power_reading   ADD CONSTRAINT ck_power_reading_voltage_v    CHECK (voltage_v > 0);
ALTER TABLE power_reading   ADD CONSTRAINT ck_power_reading_intensity_a  CHECK (intensity_a >= 0);
ALTER TABLE circuit         ADD CONSTRAINT ck_circuit_circuit_id         CHECK (circuit_id > 0);
ALTER TABLE circuit_reading ADD CONSTRAINT ck_circuit_reading_energy_wh  CHECK (energy_wh >= 0);
ALTER TABLE meter_reading   ADD CONSTRAINT ck_meter_reading_kwh_value    CHECK (kwh_value >= 0);
ALTER TABLE tariff_version  ADD CONSTRAINT ck_tariff_version_effective_to CHECK (effective_to IS NULL OR effective_to > effective_from);
ALTER TABLE tariff_band     ADD CONSTRAINT ck_tariff_band_band_min_kwh   CHECK (band_min_kwh >= 0);
ALTER TABLE tariff_band     ADD CONSTRAINT ck_tariff_band_band_max_kwh   CHECK (band_max_kwh IS NULL OR band_max_kwh > band_min_kwh);
ALTER TABLE tariff_band     ADD CONSTRAINT ck_tariff_band_rate_per_kwh   CHECK (rate_per_kwh > 0);
ALTER TABLE bill            ADD CONSTRAINT ck_bill_consumption_kwh       CHECK (consumption_kwh >= 0);
ALTER TABLE bill            ADD CONSTRAINT ck_bill_total_amount          CHECK (total_amount >= 0);
ALTER TABLE bill            ADD CONSTRAINT ck_bill_status                CHECK (status IN ('UNPAID','PAID','OVERDUE'));
ALTER TABLE tamper_event    ADD CONSTRAINT ck_tamper_event_attempted_value CHECK (attempted_value < previous_value);
ALTER TABLE audit_log       ADD CONSTRAINT ck_audit_log_action           CHECK (action IN ('INSERT','UPDATE','DELETE'));

-- ---------- FOREIGN KEYS (rule chosen for each is in the foreign-key decision table of the data dictionary) ----------
-- NO ACTION is Oracle's default: no clause is written, and deleting a parent that still has children is rejected.
ALTER TABLE customer        ADD CONSTRAINT fk_customer_district          FOREIGN KEY (district_id) REFERENCES district (district_id);
ALTER TABLE customer        ADD CONSTRAINT fk_customer_customer_category FOREIGN KEY (category_id) REFERENCES customer_category (category_id);
ALTER TABLE meter           ADD CONSTRAINT fk_meter_customer             FOREIGN KEY (customer_id) REFERENCES customer (customer_id) ON DELETE SET NULL;
ALTER TABLE power_reading   ADD CONSTRAINT fk_power_reading_meter        FOREIGN KEY (meter_id) REFERENCES meter (meter_id);
ALTER TABLE circuit_reading ADD CONSTRAINT fk_circuit_reading_power_reading FOREIGN KEY (power_reading_id) REFERENCES power_reading (power_reading_id) ON DELETE CASCADE;
ALTER TABLE circuit_reading ADD CONSTRAINT fk_circuit_reading_circuit    FOREIGN KEY (circuit_id) REFERENCES circuit (circuit_id);
ALTER TABLE meter_reading   ADD CONSTRAINT fk_meter_reading_meter        FOREIGN KEY (meter_id) REFERENCES meter (meter_id);
ALTER TABLE tariff_band     ADD CONSTRAINT fk_tariff_band_tariff_version FOREIGN KEY (tariff_version_id) REFERENCES tariff_version (tariff_version_id) ON DELETE CASCADE;
ALTER TABLE tariff_band     ADD CONSTRAINT fk_tariff_band_customer_category FOREIGN KEY (category_id) REFERENCES customer_category (category_id);
ALTER TABLE bill            ADD CONSTRAINT fk_bill_meter_reading         FOREIGN KEY (meter_reading_id) REFERENCES meter_reading (meter_reading_id);
ALTER TABLE bill            ADD CONSTRAINT fk_bill_tariff_version        FOREIGN KEY (tariff_version_id) REFERENCES tariff_version (tariff_version_id);
ALTER TABLE tamper_event    ADD CONSTRAINT fk_tamper_event_meter         FOREIGN KEY (meter_id) REFERENCES meter (meter_id);

-- Check: all constraints with their status (all must be ENABLED and VALIDATED).
COLUMN constraint_name FORMAT A38
COLUMN table_name      FORMAT A18
SELECT constraint_name,
       DECODE(constraint_type,'P','PRIMARY KEY','R','FOREIGN KEY','U','UNIQUE','C','CHECK/NOT NULL') AS type,
       table_name, status, validated
FROM   user_constraints
ORDER  BY table_name, constraint_type, constraint_name;

-- Check: no constraint has a system-generated name (expected: no rows).
SELECT constraint_name FROM user_constraints WHERE constraint_name LIKE 'SYS\_C%' ESCAPE '\';
