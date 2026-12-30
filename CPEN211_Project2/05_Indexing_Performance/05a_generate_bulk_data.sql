-- =====================================================================
-- CPEN 211: Database System Design - Project 2
-- Script 05a: Generate synthetic records for performance testing (Task 3)
-- Run while connected to hospital_db, AFTER script 04 (queries).
--
-- Adds 100,000 patients, 300,000 appointments and matching consultations,
-- bills and payments (dated 2018-2023 so they never clash with the real
-- 2026 sample data). All of it is synthetic. Takes about 30-90 seconds.
-- =====================================================================

SELECT setseed(0.211);   -- makes the random values repeatable

-- ---------- 100,000 synthetic patients ----------
INSERT INTO patient (hospital_number, first_name, last_name, gender, date_of_birth,
                     phone, address, blood_group, registered_at)
SELECT  'OMC-' || LPAD((100000 + g)::TEXT, 6, '0'),
        (ARRAY['Kwame','Ama','Kofi','Akua','Yaw','Abena','Kojo','Efua','Kwesi','Esi',
               'Nii','Naa','Edem','Dzifa','Fiifi','Araba'])[1 + (g % 16)],
        (ARRAY['Mensah','Owusu','Asante','Boateng','Osei','Addo','Tetteh','Appiah',
               'Quaye','Darko','Ansah','Agyeman','Amoah','Badu','Frimpong','Sackey',
               'Lamptey','Nyarko','Yeboah','Opoku'])[1 + (g % 20)] || '-' || (g % 997),
        CASE WHEN g % 2 = 0 THEN 'M' ELSE 'F' END,
        DATE '1950-01-01' + (g * 7919 % 25000),
        '020-' || LPAD(g::TEXT, 7, '0'),                       -- unique synthetic phone
        'Synthetic address ' || g,
        (ARRAY['O+','A+','B+','AB+','O-','A-','B-','AB-'])[1 + (g % 8)],
        TIMESTAMP '2017-06-01' + (g % 2000) * INTERVAL '1 day'
FROM    generate_series(1, 100000) AS g;

-- ---------- 300,000 synthetic appointments (2018 - 2023) ----------
-- Each doctor gets consecutive 30-minute slots from 08:00 to 15:30,
-- so the "no double booking" rule is never broken.
INSERT INTO appointment (patient_id, doctor_id, appointment_time, reason, status, created_at)
SELECT  p.min_id + ((g::BIGINT * 7919) % 100000)::INT,
        1 + ((g - 1) % 12),
        TIMESTAMP '2018-01-01 08:00'
            + (((g - 1) / 12) / 16) * INTERVAL '1 day'
            + (((g - 1) / 12) % 16) * INTERVAL '30 minutes',
        'Synthetic visit',
        CASE WHEN g % 10 < 8 THEN 'Completed'
             WHEN g % 10 = 8 THEN 'Cancelled' ELSE 'No-Show' END,
        TIMESTAMP '2018-01-01'
FROM    generate_series(1, 300000) AS g,
        (SELECT MIN(patient_id) AS min_id FROM patient WHERE hospital_number >= 'OMC-100001') p;

-- ---------- consultations for every synthetic completed appointment ----------
INSERT INTO consultation (appointment_id, symptoms, diagnosis, temperature_c, blood_pressure, consulted_at)
SELECT  a.appointment_id, 'Synthetic symptoms', 'Synthetic diagnosis', 36.8, '120/80',
        a.appointment_time + INTERVAL '10 minutes'
FROM    appointment a
WHERE   a.reason = 'Synthetic visit' AND a.status = 'Completed';

-- ---------- one bill per synthetic consultation ----------
INSERT INTO bill (bill_number, consultation_id, issued_at, consultation_charge,
                  medication_charge, other_charges, amount_paid, status)
SELECT  'BILL-' || EXTRACT(YEAR FROM c.consulted_at) || '-' || (100000 + c.consultation_id),
        c.consultation_id,
        c.consulted_at + INTERVAL '30 minutes',
        dep_fee.fee,
        (c.consultation_id % 50),
        0,
        CASE WHEN c.consultation_id % 4 = 0 THEN 0 ELSE dep_fee.fee + (c.consultation_id % 50) END,
        CASE WHEN c.consultation_id % 4 = 0 THEN 'Unpaid' ELSE 'Paid' END
FROM    consultation c
JOIN    appointment a ON a.appointment_id = c.appointment_id
JOIN    LATERAL (SELECT d.consultation_fee AS fee FROM doctor d WHERE d.doctor_id = a.doctor_id) dep_fee ON TRUE
WHERE   c.symptoms = 'Synthetic symptoms';

-- ---------- payments for the paid synthetic bills ----------
INSERT INTO payment (bill_id, amount, payment_method, payment_reference, paid_at, received_by)
SELECT  b.bill_id, b.amount_paid,
        (ARRAY['Cash','Mobile Money','Card','NHIS'])[1 + (b.bill_id % 4)],
        'SYN-' || b.bill_id,
        b.issued_at + INTERVAL '15 minutes',
        'admin_kwame'
FROM    bill b
WHERE   b.issued_at < TIMESTAMP '2024-01-01' AND b.amount_paid > 0;

-- refresh planner statistics after the bulk load
ANALYZE;

-- ---------- check the table sizes (screenshot this) ----------
SELECT table_name, records FROM (
    SELECT 1 AS n, 'patient'      AS table_name, COUNT(*) AS records FROM patient      UNION ALL
    SELECT 2,      'appointment',                COUNT(*)            FROM appointment  UNION ALL
    SELECT 3,      'consultation',               COUNT(*)            FROM consultation UNION ALL
    SELECT 4,      'bill',                       COUNT(*)            FROM bill         UNION ALL
    SELECT 5,      'payment',                    COUNT(*)            FROM payment
) t ORDER BY n;
