-- ============================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:      05_verify.sql
-- Run as:      mihigo_admin, connected to the PDB tue_29652_mihigo_voltguard_db
-- ============================================================

SET ECHO ON
SET LINESIZE 220
SET PAGESIZE 100
COLUMN file_name FORMAT A70
COLUMN tablespace_name FORMAT A20
SPOOL 05_verify_output.txt

-- Who and where, with the date and time (shown on every screenshot).
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user,
       SYS_CONTEXT('USERENV','CON_NAME')     AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time
FROM   dual;

-- 1. The PDB exists and is open.
SELECT name, open_mode FROM v$pdbs;

-- 2. Default and temporary tablespaces of the admin user.
SELECT username, default_tablespace, temporary_tablespace
FROM   dba_users WHERE username = 'MIHIGO_ADMIN';

SELECT tablespace_name, DECODE(max_bytes, -1, 'UNLIMITED', max_bytes) AS quota
FROM   dba_ts_quotas WHERE username = 'MIHIGO_ADMIN';

-- 3. Each tablespace with size, autoextend setting and maximum size.
SELECT tablespace_name, file_name,
       bytes / 1024 / 1024 AS size_mb,
       autoextensible,
       increment_by * (SELECT TO_NUMBER(value) FROM v$parameter WHERE name = 'db_block_size') / 1024 / 1024 AS next_mb,
       maxbytes / 1024 / 1024 AS max_mb
FROM   dba_data_files
WHERE  tablespace_name LIKE 'VOLTGUARD%'
UNION ALL
SELECT tablespace_name, file_name,
       bytes / 1024 / 1024,
       autoextensible,
       increment_by * (SELECT TO_NUMBER(value) FROM v$parameter WHERE name = 'db_block_size') / 1024 / 1024,
       maxbytes / 1024 / 1024
FROM   dba_temp_files
WHERE  tablespace_name LIKE 'VOLTGUARD%'
ORDER  BY 1;

-- 4. Archive log mode of the database.
SELECT name, log_mode FROM v$database;

SPOOL OFF
