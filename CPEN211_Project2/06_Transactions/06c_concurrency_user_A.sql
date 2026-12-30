-- =====================================================================
-- CPEN 211: Database System Design - Project 2
-- Script 06c: Concurrency control - USER A (cashier 1)   (Task 4)
--
-- Open TWO Query Tool tabs on hospital_db:
--   Tab 1 -> this file (User A)     Tab 2 -> 06d (User B)
-- Follow the step numbers in BOTH files, switching tabs as told.
-- Before you start, the bill balance is GHS 650.00 (after script 06b).
-- =====================================================================

-- STEP 1 (Tab 1, User A): start a transaction and lock the bill
BEGIN;

SELECT bill_number, amount_paid, balance, status
FROM   bill
WHERE  bill_number = 'BILL-2026-00077'
FOR UPDATE;
-- A now holds the row lock. Balance shown: 650.00

-- STEP 2 (Tab 1, User A): record GHS 500 and update the balance - DO NOT COMMIT YET
INSERT INTO payment (bill_id, amount, payment_method, payment_reference)
SELECT bill_id, 500.00, 'Mobile Money', 'DEMO-USERA-0006'
FROM   bill WHERE bill_number = 'BILL-2026-00077';

UPDATE bill
SET    amount_paid = amount_paid + 500.00,
       status      = CASE WHEN amount_paid + 500.00 >= total_amount THEN 'Paid' ELSE 'Partially Paid' END
WHERE  bill_number = 'BILL-2026-00077';

-- >>> now go to Tab 2 and run STEP 3 (User B). It will WAIT. <<<

-- STEP 4 (Tab 1, User A): while B is waiting, look at the lock queue
SELECT pid, usename, state, wait_event_type, wait_event, LEFT(query, 60) AS query
FROM   pg_stat_activity
WHERE  datname = 'hospital_db' AND state <> 'idle' AND pid <> pg_backend_pid();
-- Expected: User B's session with wait_event_type = 'Lock', wait_event = 'transactionid'

-- STEP 5 (Tab 1, User A): finish - this releases the lock
COMMIT;

-- >>> now go back to Tab 2: User B's query has finished. Run STEP 6 there. <<<
