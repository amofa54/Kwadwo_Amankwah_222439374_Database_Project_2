-- =====================================================================
-- CPEN 211: Database System Design - Project 2
-- Script 03b: Record counts after loading the sample data (screenshot this)
-- =====================================================================
SELECT table_name, records FROM (
    SELECT 1 AS n, 'department'   AS table_name, COUNT(*) AS records FROM department   UNION ALL
    SELECT 2,      'doctor',                     COUNT(*)            FROM doctor       UNION ALL
    SELECT 3,      'patient',                    COUNT(*)            FROM patient      UNION ALL
    SELECT 4,      'appointment',                COUNT(*)            FROM appointment  UNION ALL
    SELECT 5,      'consultation',               COUNT(*)            FROM consultation UNION ALL
    SELECT 6,      'medication',                 COUNT(*)            FROM medication   UNION ALL
    SELECT 7,      'prescription',               COUNT(*)            FROM prescription UNION ALL
    SELECT 8,      'bill',                       COUNT(*)            FROM bill         UNION ALL
    SELECT 9,      'payment',                    COUNT(*)            FROM payment
) t ORDER BY n;
