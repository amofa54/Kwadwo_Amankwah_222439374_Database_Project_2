-- =====================================================================
-- CPEN 211: Database System Design - Project 2
-- Script 05c: Remove the synthetic performance-test records (optional)
-- Run AFTER you have taken the Task 3 screenshots. This keeps the web
-- application, the transaction demo and the backup small and realistic.
-- The indexes created in 05b stay in place.
-- =====================================================================
BEGIN;

DELETE FROM payment
WHERE  bill_id IN (SELECT bill_id FROM bill WHERE issued_at < TIMESTAMP '2024-01-01');

DELETE FROM bill
WHERE  issued_at < TIMESTAMP '2024-01-01';

DELETE FROM consultation
WHERE  symptoms = 'Synthetic symptoms';

DELETE FROM appointment
WHERE  reason = 'Synthetic visit';

DELETE FROM patient
WHERE  hospital_number >= 'OMC-100001';

COMMIT;

ANALYZE;

SELECT table_name, records FROM (
    SELECT 1 AS n, 'patient'      AS table_name, COUNT(*) AS records FROM patient      UNION ALL
    SELECT 2,      'appointment',                COUNT(*)            FROM appointment  UNION ALL
    SELECT 3,      'consultation',               COUNT(*)            FROM consultation UNION ALL
    SELECT 4,      'bill',                       COUNT(*)            FROM bill         UNION ALL
    SELECT 5,      'payment',                    COUNT(*)            FROM payment
) t ORDER BY n;
-- Expected: back to 45 patients, 106 appointments, 79 consultations, 79 bills, 69 payments
