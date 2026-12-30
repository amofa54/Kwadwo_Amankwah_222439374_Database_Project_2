-- =====================================================================
-- CPEN 211: Database System Design - Project 2
-- Script 07: Database security (Task 5)
-- Run while connected to hospital_db as the postgres superuser.
--
-- PART A (setup) can be run as a whole. PARTS B-F are demonstrations:
-- run each one ON ITS OWN (highlight, F5) and screenshot the result.
--
-- Roles
--   hospital_admin     (group)  database administration
--   doctor_role        (group)  authorised clinical records only
--   receptionist_role  (group)  patient registration and appointments
--   Login users: admin_kwame | dr_boateng, dr_mensah, dr_ofori | recep_ama, recep_kojo
--   Demo passwords are for the class demo only.
-- =====================================================================


-- =====================================================================
-- PART A: SETUP
-- =====================================================================

-- A1-A3. Create the group roles and login users.
-- Written so the script can be run again safely: a role that already
-- exists is kept (roles belong to the whole server, not one database)
-- and its permissions are reset below.
DO $$
BEGIN
    -- group roles (cannot log in; they only hold permissions)
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'hospital_admin')    THEN CREATE ROLE hospital_admin    NOLOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'doctor_role')       THEN CREATE ROLE doctor_role       NOLOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'receptionist_role') THEN CREATE ROLE receptionist_role NOLOGIN; END IF;

    -- login roles (users)
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'admin_kwame') THEN CREATE ROLE admin_kwame LOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'dr_boateng')  THEN CREATE ROLE dr_boateng  LOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'dr_mensah')   THEN CREATE ROLE dr_mensah   LOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'dr_ofori')    THEN CREATE ROLE dr_ofori    LOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'recep_ama')   THEN CREATE ROLE recep_ama   LOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'recep_kojo')  THEN CREATE ROLE recep_kojo  LOGIN; END IF;
END $$;

ALTER ROLE admin_kwame LOGIN CREATEROLE PASSWORD 'Admin@2026';
ALTER ROLE dr_boateng  LOGIN PASSWORD 'Doctor@2026';
ALTER ROLE dr_mensah   LOGIN PASSWORD 'Doctor@2026';
ALTER ROLE dr_ofori    LOGIN PASSWORD 'Doctor@2026';
ALTER ROLE recep_ama   LOGIN PASSWORD 'Recep@2026';
ALTER ROLE recep_kojo  LOGIN PASSWORD 'Recep@2026';

-- put each user in his/her group
GRANT hospital_admin    TO admin_kwame;
GRANT doctor_role       TO dr_boateng, dr_mensah, dr_ofori;
GRANT receptionist_role TO recep_ama, recep_kojo;

-- start from zero permissions on this database's tables
REVOKE ALL ON ALL TABLES    IN SCHEMA public FROM hospital_admin, doctor_role, receptionist_role;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM hospital_admin, doctor_role, receptionist_role;

-- A4. Restricted access: nobody connects unless given CONNECT explicitly
REVOKE ALL     ON DATABASE hospital_db FROM PUBLIC;
REVOKE CREATE  ON SCHEMA public FROM PUBLIC;
GRANT  CONNECT ON DATABASE hospital_db TO hospital_admin, doctor_role, receptionist_role;
GRANT  USAGE   ON SCHEMA public        TO hospital_admin, doctor_role, receptionist_role;

-- A5. ADMINISTRATOR: full database administration
GRANT ALL PRIVILEGES ON DATABASE hospital_db                TO hospital_admin;
GRANT ALL PRIVILEGES ON ALL TABLES    IN SCHEMA public      TO hospital_admin;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public      TO hospital_admin;
GRANT EXECUTE        ON ALL FUNCTIONS IN SCHEMA public      TO hospital_admin;
GRANT CREATE         ON SCHEMA public                       TO hospital_admin;

-- A6. DOCTOR: authorised clinical records
GRANT SELECT ON department, doctor, patient, medication, appointment TO doctor_role;
GRANT UPDATE (status) ON appointment                                 TO doctor_role;
GRANT SELECT, INSERT, UPDATE ON consultation, prescription          TO doctor_role;
GRANT USAGE ON SEQUENCE consultation_consultation_id_seq,
                        prescription_prescription_id_seq            TO doctor_role;
-- (no access at all to bill or payment)

-- A7. RECEPTIONIST: patient registration and appointments only
GRANT SELECT, INSERT, UPDATE ON patient, appointment                TO receptionist_role;
GRANT SELECT ON department, doctor                                  TO receptionist_role;
GRANT USAGE ON SEQUENCE patient_patient_id_seq,
                        appointment_appointment_id_seq              TO receptionist_role;
-- (no access to consultation, prescription, bill or payment)

-- A8. Row-level security: a doctor sees ONLY the consultations and
--     prescriptions of his/her own patients (doctor.db_username = login name)
ALTER TABLE consultation ENABLE ROW LEVEL SECURITY;
ALTER TABLE prescription ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS doctor_own_consultations ON consultation;
CREATE POLICY doctor_own_consultations ON consultation
    FOR ALL TO doctor_role
    USING (EXISTS (SELECT 1
                   FROM   appointment a
                   JOIN   doctor d ON d.doctor_id = a.doctor_id
                   WHERE  a.appointment_id = consultation.appointment_id
                   AND    d.db_username    = CURRENT_USER));

DROP POLICY IF EXISTS doctor_own_prescriptions ON prescription;
CREATE POLICY doctor_own_prescriptions ON prescription
    FOR ALL TO doctor_role
    USING (EXISTS (SELECT 1 FROM consultation c
                   WHERE  c.consultation_id = prescription.consultation_id));

DROP POLICY IF EXISTS admin_all_consultations ON consultation;
CREATE POLICY admin_all_consultations ON consultation FOR ALL TO hospital_admin USING (TRUE) WITH CHECK (TRUE);
DROP POLICY IF EXISTS admin_all_prescriptions ON prescription;
CREATE POLICY admin_all_prescriptions ON prescription FOR ALL TO hospital_admin USING (TRUE) WITH CHECK (TRUE);


-- =====================================================================
-- PART B: ROLE CREATION - show the roles and who belongs to which group
-- =====================================================================
SELECT  u.rolname                       AS login_user,
        g.rolname                       AS member_of_group,
        u.rolcanlogin                   AS can_login,
        u.rolcreaterole                 AS can_create_roles
FROM    pg_roles u
JOIN    pg_auth_members m ON m.member = u.oid
JOIN    pg_roles g        ON g.oid    = m.roleid
WHERE   g.rolname IN ('hospital_admin', 'doctor_role', 'receptionist_role')
ORDER BY g.rolname, u.rolname;


-- =====================================================================
-- PART C: GRANTING PERMISSIONS - what each group may do on each table
-- =====================================================================
SELECT  grantee                                           AS role,
        table_name,
        STRING_AGG(privilege_type, ', ' ORDER BY privilege_type) AS privileges
FROM    information_schema.role_table_grants
WHERE   grantee IN ('hospital_admin', 'doctor_role', 'receptionist_role')
GROUP BY grantee, table_name
ORDER BY grantee, table_name;


-- =====================================================================
-- PART D: RESTRICTED DATABASE ACCESS
-- Run D1, D2, D3 and D4 one at a time.
-- =====================================================================

-- D1. A receptionist CAN read patients and appointments
SET ROLE recep_ama;
SELECT hospital_number, first_name, last_name, phone FROM patient ORDER BY patient_id LIMIT 5;

-- D2. ...but a receptionist can NOT read clinical records
SET ROLE recep_ama;
SELECT * FROM consultation LIMIT 5;
-- Expected: ERROR: permission denied for table consultation

-- D3. A doctor can NOT see billing information
SET ROLE dr_boateng;
SELECT * FROM bill LIMIT 5;
-- Expected: ERROR: permission denied for table bill

-- D4. Row-level security: Dr. Boateng sees ONLY his own patients' consultations
SET ROLE dr_boateng;
SELECT  CURRENT_USER AS logged_in_as,
        COUNT(*)     AS consultations_visible
FROM    consultation;
RESET ROLE;
SELECT  'postgres (superuser)' AS logged_in_as, COUNT(*) AS consultations_visible
FROM    consultation;
-- Expected: dr_boateng sees only his own; the superuser sees all of them

RESET ROLE;


-- =====================================================================
-- PART E: REVOKING PERMISSIONS
-- Run E1, E2 and E3 one at a time.
-- =====================================================================

-- E1. Before revoking: the receptionist can update an appointment
RESET ROLE;
SET ROLE recep_ama;
UPDATE appointment SET reason = reason WHERE appointment_id = 1;
-- Expected: UPDATE 1

-- E2. Revoke UPDATE on appointments from receptionists, then try again
RESET ROLE;
REVOKE UPDATE ON appointment FROM receptionist_role;
SET ROLE recep_ama;
UPDATE appointment SET reason = reason WHERE appointment_id = 1;
-- Expected: ERROR: permission denied for table appointment

-- E3. Give the permission back (so the application keeps working)
RESET ROLE;
GRANT UPDATE ON appointment TO receptionist_role;
SELECT grantee, privilege_type FROM information_schema.role_table_grants
WHERE  table_name = 'appointment' AND grantee = 'receptionist_role'
ORDER BY privilege_type;


-- =====================================================================
-- PART F: BACKUP AND RESTORATION
-- Done from the Windows Command Prompt with 08_backup_restore.bat
-- (or pgAdmin: right-click hospital_db > Backup... / Restore...).
-- After restoring, connect to hospital_db_restored and run
-- 08_verify_restore.sql to prove the copy is complete.
-- =====================================================================
RESET ROLE;
