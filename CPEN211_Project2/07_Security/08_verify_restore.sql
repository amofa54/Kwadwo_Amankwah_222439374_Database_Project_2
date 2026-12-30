-- =====================================================================
-- CPEN 211: Database System Design - Project 2
-- Script 08b: Verify the restored database (Task 5)
-- Run while connected to hospital_db_restored (refresh Databases first).
-- The counts must match the same query run on hospital_db.
-- =====================================================================

SELECT CURRENT_DATABASE() AS database, table_name, records FROM (
    SELECT 1 AS n, 'department'   AS table_name, COUNT(*) AS records FROM department   UNION ALL
    SELECT 2,      'doctor',                     COUNT(*)            FROM doctor       UNION ALL
    SELECT 3,      'patient',                    COUNT(*)            FROM patient      UNION ALL
    SELECT 4,      'appointment',                COUNT(*)            FROM appointment  UNION ALL
    SELECT 5,      'consultation',               COUNT(*)            FROM consultation UNION ALL
    SELECT 6,      'prescription',               COUNT(*)            FROM prescription UNION ALL
    SELECT 7,      'bill',                       COUNT(*)            FROM bill         UNION ALL
    SELECT 8,      'payment',                    COUNT(*)            FROM payment
) t ORDER BY n;

-- the demo bill came back exactly as it was
SELECT bill_number, total_amount, amount_paid, balance, status
FROM   bill WHERE bill_number = 'BILL-2026-00077';
