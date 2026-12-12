# VoltGuard Rwanda: data dictionary (Phase IV, final design)

Database: Oracle 21c, pluggable database `tue_29652_mihigo_voltguard_db`, schema `MIHIGO_ADMIN`. Tables are in tablespace `voltguard_data`; indexes are in `voltguard_idx`.

**Key:** PK primary key, FK foreign key, UQ unique, CK check, NN not null, DF default. Every constraint has a name (`pk_`, `fk_`, `uq_`, `ck_`; NOT NULL constraints are `nn_<table>_<column>`). All are ENABLED and VALIDATED.

**Data source of each table:** *real* = taken from the UCI file or an official document; *simulated* = generated in `07_load_tables.sql` and labelled as such; *system* = produced by the billing process.

## 1. Tables

Every table is in Third Normal Form (3NF): each column depends on the key, the whole key, and nothing but the key. All primary keys are surrogate (an identity number made by Oracle) except `circuit` and `circuit_reading`, explained below.

### DISTRICT (real: the 30 districts of Rwanda)
**Purpose:** a district where customers live. **3NF:** the district name depends on the district only; it was moved out of CUSTOMER because it is a transitive dependency (meter, then customer, then district). **Keys:** surrogate `district_id`; `district_name` is unique so the same district cannot be entered twice.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| district_id | NUMBER(3) | No | PK (identity) | Numbers 1 to 30 are enough, and a number is a short, stable key |
| district_name | VARCHAR2(50) | No | NN, UQ | A district without a name is meaningless; two rows with one name would split the customers |

### CUSTOMER_CATEGORY (real)
**Purpose:** a customer category (for example Residential) that decides which tariff bands apply. **3NF:** the category name depends on the category only. **Keys:** surrogate `category_id`; unique name. Only Residential is loaded, because it is the only category whose prices were taken from the RURA documents.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| category_id | NUMBER(3) | No | PK (identity) | Short stable key used by CUSTOMER and TARIFF_BAND |
| category_name | VARCHAR2(40) | No | NN, UQ | Each category exists once |

### CUSTOMER (simulated: 20 rows)
**Purpose:** a person or organisation that is billed. Names are invented ("Simulated customer 01"), so no real person is stored. **3NF:** district and category depend on the customer, so they sit here and not on METER. **Keys:** surrogate `customer_id`; names are not unique because two customers can share a name.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| customer_id | NUMBER(10) | No | PK (identity) | Room for millions of customers |
| customer_name | VARCHAR2(100) | No | NN | A bill needs a name to be addressed to |
| district_id | NUMBER(3) | No | NN, FK to DISTRICT | Every customer lives in a district |
| category_id | NUMBER(3) | No | NN, FK to CUSTOMER_CATEGORY | The category decides which tariff applies |
| created_date | DATE | No | NN, DF SYSDATE | The date the customer was registered is filled in automatically |

### METER (simulated: 20 rows; VG-0001 receives the real UCI readings)
**Purpose:** an electricity meter installed for one customer. **3NF:** all columns describe the meter. **Keys:** surrogate `meter_id`; the number printed on the meter, `meter_number`, is unique. `customer_id` is **optional**: when a customer leaves, the meter stays in the system.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| meter_id | NUMBER(10) | No | PK (identity) | Stable key used by readings and tamper events |
| meter_number | VARCHAR2(20) | No | NN, UQ | The physical identifier; two meters cannot have the same number |
| customer_id | NUMBER(10) | Yes | FK to CUSTOMER (ON DELETE SET NULL) | Nullable so a meter can exist without a customer (removed customer, stock) |
| installed_date | DATE | Yes | none | Not always known |
| status | VARCHAR2(10) | No | NN, DF 'ACTIVE', CK IN ('ACTIVE','INACTIVE','TAMPERED') | Only valid states are allowed; a new meter is active by default |

### POWER_READING (real: UCI file, one row per minute)
**Purpose:** one-minute electrical measurement of a meter. **3NF:** the whole-house values (power, voltage, current) depend on the minute, and the three sub-metering values were moved out to CIRCUIT_READING because they repeat (repeating group) and would break 1NF. **Keys:** surrogate `power_reading_id`, because the raw file has no ID; the pair (`meter_id`, `reading_ts`) is unique so a meter has one row per minute. The measurements are nullable because 25,979 raw rows have missing values; they are kept as NULL and nothing is invented.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| power_reading_id | NUMBER(12) | No | PK (identity) | The raw file has about 2 million rows, so a 12-digit key |
| meter_id | NUMBER(10) | No | NN, FK to METER, UQ with reading_ts | Every measurement belongs to a meter |
| reading_ts | DATE | No | NN, UQ with meter_id | Raw Date and Time combined; a meter cannot have two readings in the same minute |
| active_power_kw | NUMBER(6,3) | Yes | CK >= 0 | Raw Global_active_power; power cannot be negative |
| reactive_power_kvar | NUMBER(6,3) | Yes | CK >= 0 | Raw Global_reactive_power |
| voltage_v | NUMBER(6,2) | Yes | CK > 0 | Raw Voltage; a live supply has a positive voltage |
| intensity_a | NUMBER(6,2) | Yes | CK >= 0 | Raw Global_intensity (current in amperes) |

### CIRCUIT (real: from the dataset description)
**Purpose:** a sub-metered part of the household (1 kitchen, 2 laundry, 3 water heater and air conditioner). **3NF:** the circuit name and appliances depend on the circuit number, not on the reading (a transitive dependency removed from the raw file). **Keys:** `circuit_id` is not an identity: it is set to 1, 2 or 3 to match the raw columns Sub_metering_1 to 3; the name is unique.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| circuit_id | NUMBER(3) | No | PK, CK > 0 | Equals the Sub_metering column number |
| circuit_name | VARCHAR2(60) | No | NN, UQ | Names the circuit |
| appliances | VARCHAR2(150) | Yes | none | Description only |

### CIRCUIT_READING (real: junction table)
**Purpose:** the energy of one circuit during one measurement minute. It **resolves the many-to-many** relationship between POWER_READING and CIRCUIT (a reading has three circuit values, and a circuit appears in many readings), and it removes the repeating group Sub_metering_1 to 3. **Keys:** composite primary key (`power_reading_id`, `circuit_id`); no extra surrogate is needed because the pair is already unique.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| power_reading_id | NUMBER(12) | No | PK, FK to POWER_READING (ON DELETE CASCADE) | A circuit value cannot exist without its measurement |
| circuit_id | NUMBER(3) | No | PK, FK to CIRCUIT | Which circuit was measured |
| energy_wh | NUMBER(6,3) | Yes | CK >= 0 | Raw Sub_metering value in watt-hours; NULL when missing |

### METER_READING (real for VG-0001, derived; simulated for the other meters)
**Purpose:** a cumulative reading of a meter used for billing. For VG-0001 it is the running total of kWh (sum of kW / 60) at the last minute of each hour. **3NF:** one reading depends on the meter and the moment. **Keys:** surrogate `meter_reading_id`; (`meter_id`, `reading_date`) is unique.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| meter_reading_id | NUMBER(12) | No | PK (identity) | Referenced by BILL |
| meter_id | NUMBER(10) | No | NN, FK to METER, UQ with reading_date | The meter that was read |
| reading_date | DATE | No | NN, UQ with meter_id | When it was read; one reading per meter per moment |
| kwh_value | NUMBER(12,3) | No | NN, CK >= 0 | The cumulative value; a meter can only count up |

### TARIFF_VERSION (real: RURA documents)
**Purpose:** one official version of the tariff, valid from a date. Prices change over time, so each version is kept. **Keys:** surrogate key; `effective_from` is unique so two versions cannot start the same day.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| tariff_version_id | NUMBER(3) | No | PK (identity) | Few versions exist |
| effective_from | DATE | No | NN, UQ | First day the version applies |
| effective_to | DATE | Yes | CK is NULL or after effective_from | NULL while the version is current |
| source_document | VARCHAR2(150) | No | NN | Which RURA document set it, so the prices can be checked |

### TARIFF_BAND (real: RURA documents; junction table)
**Purpose:** the price of one kWh band for one category in one tariff version. It **resolves the many-to-many** relationship between TARIFF_VERSION and CUSTOMER_CATEGORY. **3NF:** the rate depends on version, category and band, so it is not stored on the bill. **Keys:** surrogate key; (`tariff_version_id`, `category_id`, `band_min_kwh`) is unique so a band is not defined twice.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| tariff_band_id | NUMBER(5) | No | PK (identity) | Key for the band |
| tariff_version_id | NUMBER(3) | No | NN, FK to TARIFF_VERSION (ON DELETE CASCADE), UQ | A band cannot exist without its version |
| category_id | NUMBER(3) | No | NN, FK to CUSTOMER_CATEGORY, UQ | Which category the price is for |
| band_min_kwh | NUMBER(8,2) | No | NN, CK >= 0, UQ | Lower limit of the band |
| band_max_kwh | NUMBER(8,2) | Yes | CK is NULL or above band_min_kwh | NULL for the last band, which has no upper limit |
| rate_per_kwh | NUMBER(8,2) | No | NN, CK > 0 | Price in RWF, VAT excluded; a price must be positive |

### BILL (system)
**Purpose:** the bill produced from one meter reading. **3NF:** the amount is calculated from the consumption and the tariff version; the customer and meter are reached through the reading and are not repeated. **Keys:** surrogate key; `meter_reading_id` is unique, so one reading is billed once.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| bill_id | NUMBER(12) | No | PK (identity) | Key for the bill |
| meter_reading_id | NUMBER(12) | No | NN, FK to METER_READING, UQ | The reading the bill is based on; billed only once |
| tariff_version_id | NUMBER(3) | No | NN, FK to TARIFF_VERSION | Which prices were used |
| consumption_kwh | NUMBER(12,3) | No | NN, CK >= 0 | This reading minus the previous one |
| total_amount | NUMBER(12,2) | No | NN, CK >= 0 | Amount in RWF before VAT and the regulatory fee |
| issue_date | DATE | No | NN | When the bill was issued |
| status | VARCHAR2(10) | No | NN, DF 'UNPAID', CK IN ('UNPAID','PAID','OVERDUE') | A new bill starts unpaid; only valid states are allowed |

### TAMPER_EVENT (system; empty until the billing procedure exists)
**Purpose:** a rejected reading that was lower than the previous one. **Keys:** surrogate key.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| tamper_id | NUMBER(10) | No | PK (identity) | Key for the event |
| meter_id | NUMBER(10) | No | NN, FK to METER | The meter the attempt was for |
| attempted_value | NUMBER(12,3) | No | NN, CK lower than previous_value | The rejected reading; by the rule it must be lower |
| previous_value | NUMBER(12,3) | No | NN | The last accepted reading |
| event_time | DATE | No | NN | When it happened |

### AUDIT_LOG (system; empty until the triggers exist)
**Purpose:** a record of every change to readings, bills and tariffs. It has no foreign key on purpose, because it logs changes to all tables and must survive their deletion.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| audit_id | NUMBER(12) | No | PK (identity) | Key for the log entry |
| table_name | VARCHAR2(30) | No | NN | Table that was changed |
| action | VARCHAR2(10) | No | NN, CK IN ('INSERT','UPDATE','DELETE') | Only valid actions |
| changed_by | VARCHAR2(30) | No | NN, DF USER | The database user is filled in automatically |
| changed_at | DATE | No | NN, DF SYSDATE | The time is filled in automatically |
| details | VARCHAR2(400) | Yes | none | Short description of the change |

### Support tables (not part of the design)
`STG_POWER` (staging: 9 text columns, the raw file as loaded) and `CLEAN_LOG` (the cleaning record). They are kept as proof of Phase IV tasks 7 and 8.

## 2. Referential actions: what each rule means

| Rule | Oracle support | What happens to the child rows when the parent changes | When and why to apply it |
|---|---|---|---|
| ON DELETE CASCADE | Supported | The child rows are deleted together with the parent. | When the child has no meaning without the parent, such as a circuit value without its measurement. It keeps the data tidy but deletes silently, so it must be used with care. |
| ON DELETE SET NULL | Supported (the FK column must allow NULL) | The child rows stay and their FK column becomes NULL. | When the child should survive but the link may end, such as a meter whose customer leaves. |
| NO ACTION / RESTRICT | NO ACTION is the Oracle default (no clause written). RESTRICT does not exist in Oracle. | The delete or update of the parent is rejected while child rows exist (ORA-02292). | For records that must never be lost, such as bills and readings. |
| ON UPDATE CASCADE | Not supported in Oracle | Not available: changing a parent key that has children is rejected. | See section 4. |

## 3. Foreign-key decision table (all 12)

| Foreign key | Child table | Parent table | Rule chosen | Why this rule |
|---|---|---|---|---|
| fk_customer_district | CUSTOMER | DISTRICT | NO ACTION | A district with customers must not be deleted |
| fk_customer_customer_category | CUSTOMER | CUSTOMER_CATEGORY | NO ACTION | A category in use cannot disappear |
| fk_meter_customer | METER | CUSTOMER | ON DELETE SET NULL | The meter stays on record when the customer leaves |
| fk_power_reading_meter | POWER_READING | METER | NO ACTION | Measurement history must never be lost |
| fk_circuit_reading_power_reading | CIRCUIT_READING | POWER_READING | ON DELETE CASCADE | A circuit value cannot exist without its measurement |
| fk_circuit_reading_circuit | CIRCUIT_READING | CIRCUIT | NO ACTION | A circuit that has readings must not be deleted |
| fk_meter_reading_meter | METER_READING | METER | NO ACTION | Billing readings must be kept |
| fk_tariff_band_tariff_version | TARIFF_BAND | TARIFF_VERSION | ON DELETE CASCADE | A price band has no meaning without its tariff version |
| fk_tariff_band_customer_category | TARIFF_BAND | CUSTOMER_CATEGORY | NO ACTION | A category with prices cannot disappear |
| fk_bill_meter_reading | BILL | METER_READING | NO ACTION | A reading that was billed must be kept |
| fk_bill_tariff_version | BILL | TARIFF_VERSION | NO ACTION | Old bills must always show which prices were used |
| fk_tamper_event_meter | TAMPER_EVENT | METER | NO ACTION | Tamper history is evidence and must not be lost |

Demonstrated in `database/tests/09_cascade_tests.sql`: 2 CASCADE, 1 SET NULL, 9 NO ACTION.

## 4. Key updates without ON UPDATE CASCADE
Oracle has no ON UPDATE CASCADE. Surrogate keys (the identity numbers) are never updated, because they carry no meaning, so they never need to change. A business value such as a meter number or a district name is an ordinary column, so a normal UPDATE is enough. If a primary key ever had to change, the safe order is: insert the new parent row, update the child rows to point to it, then delete the old parent row, all in one transaction. A direct change of a parent key that still has children is rejected (ORA-02292), which protects the data.

## 5. Indexes (stored in `voltguard_idx`)
Primary keys and unique constraints create their own index. Other indexes:

| Index | Table (columns) | Why |
|---|---|---|
| idx_customer_district_id | CUSTOMER (district_id) | Foreign key: joins and deletes of a district |
| idx_customer_category_id | CUSTOMER (category_id) | Foreign key |
| idx_meter_customer_id | METER (customer_id) | Foreign key: find a customer's meters; speeds ON DELETE SET NULL |
| idx_circuit_reading_circuit_id | CIRCUIT_READING (circuit_id) | Foreign key: join to CIRCUIT |
| idx_tariff_band_category_id | TARIFF_BAND (category_id) | Foreign key |
| idx_bill_tariff_version_id | BILL (tariff_version_id) | Foreign key |
| idx_tamper_event_meter_id | TAMPER_EVENT (meter_id) | Foreign key |
| idx_bill_status_issue_date | BILL (status, issue_date) | Composite: bill lists are filtered by status and sorted by date |
| idx_customer_upper_name | CUSTOMER (UPPER(customer_name)) | Function-based: case-insensitive search by name |
| idx_meter_reading_reading_date | METER_READING (reading_date) | Searches by date |
| idx_power_reading_voltage_v | POWER_READING (voltage_v) | Finds high-voltage minutes without reading the whole table |

Execution plan for `SELECT * FROM power_reading WHERE voltage_v >= 245.5`: before the index, a full table scan; after it, an index range scan with a cost of 206. The table statistics were set to the size of the complete UCI file (2,075,259 rows), because with only 500 rows Oracle always prefers a full scan.

## 6. Views
| View | Purpose |
|---|---|
| vw_meter_billing | Reporting: one readable line per bill (meter, customer, district, category, amount) |
| vw_daily_consumption | Summary (GROUP BY): energy, peak power and average voltage per meter per day |
| vw_circuit_energy_daily | Summary (GROUP BY): energy per circuit per day |
| vw_customer_directory | Protected, WITH READ ONLY: staff can read the customer list but never change it |
| vw_active_meters | Protected, WITH CHECK OPTION: only active meters; a change that would make a meter non-active is rejected |

## 7. Summary in my own words
### 2. Table Purposes
DISTRICT: Stores the geographical areas where customers are located.
CUSTOMER_CATEGORY: Defines the classification levels for billing purposes.
CUSTOMER: Maintains the personal details and location of each electricity user.
METER: Tracks the unique hardware units assigned to each customer.
POWER_READING: Records the raw electricity consumption data captured from meters.
CIRCUIT: Identifies the specific electrical circuits being monitored.
CIRCUIT_READING: Links individual power readings to specific circuit measurements.
METER_READING: Stores the cumulative kWh value shown by a meter on a given date. Consumption is the difference between two consecutive readings.
TARIFF_VERSION: Manages the historical timeline of electricity pricing versions.
TARIFF_BAND: Stores the price per kWh for each consumption range (for example 0 to 20 kWh), for one customer category and one tariff version.
BILL: Stores the amount charged for one meter reading, using the tariff version that was valid on that date.
TAMPER_EVENT: Logs any suspicious activity or unauthorized interference with a meter.
AUDIT_LOG: Keeps a chronological record of database changes for security and tracking.
### 3. Delete Rules (Confirmed)
CASCADE: Deleting a POWER_READING automatically removes its associated CIRCUIT_READING records, and deleting a TARIFF_VERSION removes all related TARIFF_BAND entries.
SET NULL: If a CUSTOMER is removed, the customer_id in the METER table is set to NULL to preserve the meter history.
NO ACTION: For all other table relationships, deletions are restricted to prevent the removal of parent records that are currently referenced by child records.
