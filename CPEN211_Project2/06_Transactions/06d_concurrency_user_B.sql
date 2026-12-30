-- =====================================================================
-- CPEN 211: Database System Design - Project 2
-- Script 06d: Concurrency control - USER B (cashier 2)   (Task 4)
-- Run in a SECOND Query Tool tab, following the steps in 06c.
-- =====================================================================

-- STEP 3 (Tab 2, User B): try to update the SAME bill at the same time
BEGIN;

SELECT bill_number, amount_paid, balance, status
FROM   bill
WHERE  bill_number = 'BILL-2026-00077'
FOR UPDATE;
-- This WAITS (pgAdmin shows the query still running) because User A
-- holds the lock. Go back to Tab 1 and do STEPS 4 and 5.
-- After A commits, this returns immediately with A's NEW values:
-- amount_paid 1100.00 | balance 150.00  -> B never sees the old balance.

-- STEP 6 (Tab 2, User B): B pays GHS 150, working from the CORRECT balance
INSERT INTO payment (bill_id, amount, payment_method, payment_reference)
SELECT bill_id, 150.00, 'Cash', 'DEMO-USERB-0007'
FROM   bill WHERE bill_number = 'BILL-2026-00077';

UPDATE bill
SET    amount_paid = amount_paid + 150.00,
       status      = CASE WHEN amount_paid + 150.00 >= total_amount THEN 'Paid' ELSE 'Partially Paid' END
WHERE  bill_number = 'BILL-2026-00077';

COMMIT;

-- STEP 7 (Tab 2): final result - both payments counted, no lost update
SELECT b.bill_number, b.total_amount, b.amount_paid, b.balance, b.status
FROM   bill b WHERE b.bill_number = 'BILL-2026-00077';

SELECT payment_reference, amount, payment_method, paid_at
FROM   payment
WHERE  bill_id = (SELECT bill_id FROM bill WHERE bill_number = 'BILL-2026-00077')
ORDER BY paid_at, payment_id;
-- Expected: total 1250.00 | paid 1250.00 | balance 0.00 | Paid
-- Payments: DEMO-MOMO-0001 500, DEMO-CASH-0005 100, DEMO-USERA-0006 500, DEMO-USERB-0007 150
