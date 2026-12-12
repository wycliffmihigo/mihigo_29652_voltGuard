-- ============================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:      01_create_pdb.sql
-- Run as:      SYS AS SYSDBA, connected to the container database (CDB$ROOT)
-- ============================================================

SET ECHO ON
SET LINESIZE 200
SHOW CON_NAME

-- Find the folder of the seed database files and build the folder for the new PDB next to it.
COLUMN seed_dir NEW_VALUE seed_dir NOPRINT
COLUMN pdb_dir  NEW_VALUE pdb_dir  NOPRINT
SELECT REGEXP_SUBSTR(name, '^.*[\/]') AS seed_dir,
       REGEXP_REPLACE(REGEXP_SUBSTR(name, '^.*[\/]'), '[^\/]+[\/]$', '')
         || 'tue_29652_mihigo_voltguard_db'
         || SUBSTR(REGEXP_SUBSTR(name, '^.*[\/]'), -1) AS pdb_dir
FROM   v$datafile
WHERE  con_id = 2
AND    ROWNUM = 1;

-- Task 1: create the pluggable database. The ADMIN USER is the technical administrator
-- that Oracle requires; the project admin user is created in 02_create_user.sql.
CREATE PLUGGABLE DATABASE tue_29652_mihigo_voltguard_db
  ADMIN USER pdb_setup_admin IDENTIFIED BY Tue29652_setup
  FILE_NAME_CONVERT = ('&seed_dir', '&pdb_dir');

-- Open it and save its state so it opens automatically after a restart.
ALTER PLUGGABLE DATABASE tue_29652_mihigo_voltguard_db OPEN;
ALTER PLUGGABLE DATABASE tue_29652_mihigo_voltguard_db SAVE STATE;

-- Check
SELECT con_id, name, open_mode FROM v$pdbs;
SELECT con_name, state FROM dba_pdb_saved_states WHERE con_name = UPPER('tue_29652_mihigo_voltguard_db');
