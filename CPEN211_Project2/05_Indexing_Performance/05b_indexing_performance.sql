-- =====================================================================
-- CPEN 211: Database System Design - Project 2
-- Script 05b: Indexing and query performance (Task 3)
-- Run while connected to hospital_db, AFTER script 05a (bulk data).
--
-- Three frequently executed queries at the hospital:
--   PQ1  Reception looks a patient up by phone number
--   PQ2  A doctor opens a patient's appointment history
--   PQ3  Accounts runs the revenue total for one month
--
-- For each one: EXPLAIN ANALYZE before indexing  ->  create index  ->
-- EXPLAIN ANALYZE again. Run each EXPLAIN ANALYZE ON ITS OWN in pgAdmin
-- and screenshot the "Execution Time" line at the bottom of the plan.
-- =====================================================================

-- Start clean (makes the script re-runnable)
DROP INDEX IF EXISTS idx_patient_phone;
DROP INDEX IF EXISTS idx_appointment_patient_time;
DROP INDEX IF EXISTS idx_payment_paid_at;
ANALYZE patient; ANALYZE appointment; ANALYZE payment;


-- =====================================================================
-- STEP 1: BEFORE INDEXING
-- =====================================================================

-- PQ1 (before): find a patient by phone number
EXPLAIN ANALYZE
SELECT patient_id, hospital_number, first_name, last_name, phone
FROM   patient
WHERE  phone = '020-0054321';

-- PQ2 (before): one patient's appointment history
EXPLAIN ANALYZE
SELECT a.appointment_id, a.appointment_time, a.status, a.doctor_id
FROM   patient p
JOIN   appointment a ON a.patient_id = p.patient_id
WHERE  p.hospital_number = 'OMC-154321'
ORDER BY a.appointment_time;

-- PQ3 (before): revenue collected in one month
EXPLAIN ANALYZE
SELECT COUNT(*) AS payments, SUM(amount) AS revenue_ghs
FROM   payment
WHERE  paid_at >= TIMESTAMP '2021-03-01'
AND    paid_at <  TIMESTAMP '2021-04-01';


-- =====================================================================
-- STEP 2: CREATE THE INDEXES
-- =====================================================================

-- PQ1: B-tree index on the phone column (equality search)
CREATE INDEX idx_patient_phone
    ON patient (phone);

-- PQ2: composite index - finds the patient's rows AND returns them
--      already sorted by time, so no separate sort is needed
CREATE INDEX idx_appointment_patient_time
    ON appointment (patient_id, appointment_time);

-- PQ3: B-tree index on the payment date (range search)
CREATE INDEX idx_payment_paid_at
    ON payment (paid_at);

ANALYZE patient; ANALYZE appointment; ANALYZE payment;

-- list the new indexes (screenshot this)
SELECT tablename, indexname, indexdef
FROM   pg_indexes
WHERE  indexname IN ('idx_patient_phone', 'idx_appointment_patient_time', 'idx_payment_paid_at')
ORDER BY tablename;


-- =====================================================================
-- STEP 3: AFTER INDEXING - the same three queries again
-- =====================================================================

-- PQ1 (after)
EXPLAIN ANALYZE
SELECT patient_id, hospital_number, first_name, last_name, phone
FROM   patient
WHERE  phone = '020-0054321';

-- PQ2 (after)
EXPLAIN ANALYZE
SELECT a.appointment_id, a.appointment_time, a.status, a.doctor_id
FROM   patient p
JOIN   appointment a ON a.patient_id = p.patient_id
WHERE  p.hospital_number = 'OMC-154321'
ORDER BY a.appointment_time;

-- PQ3 (after)
EXPLAIN ANALYZE
SELECT COUNT(*) AS payments, SUM(amount) AS revenue_ghs
FROM   payment
WHERE  paid_at >= TIMESTAMP '2021-03-01'
AND    paid_at <  TIMESTAMP '2021-04-01';
