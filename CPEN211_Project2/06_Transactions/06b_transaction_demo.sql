-- =====================================================================
-- CPEN 211: Database System Design - Project 2
-- Script 06b: Transaction demonstration (Task 4)
-- Run while connected to hospital_db, after script 06a.
--
-- Scenario: patient Yaw Amoah (OMC-000001) pays GHS 500 toward bill
-- BILL-2026-00077 (total GHS 1,250.00).
--
-- In pgAdmin run ONE PART AT A TIME: highlight the part, press F5.
-- =====================================================================


-- ---------------------------------------------------------------------
-- PART 0: reset the demo bill (makes the demo re-runnable)
-- ---------------------------------------------------------------------
DELETE FROM payment
WHERE  payment_reference LIKE 'DEMO-%';

UPDATE bill
SET    amount_paid = 0, status = 'Unpaid'
WHERE  bill_number = 'BILL-2026-00077';

SELECT bill_number, total_amount, amount_paid, balance, status
FROM   bill WHERE bill_number = 'BILL-2026-00077';
-- Expected: total 1250.00 | paid 0.00 | balance 1250.00 | Unpaid


-- ---------------------------------------------------------------------
-- PART 1: BEGIN ... COMMIT  - the GHS 500 payment succeeds
-- Record the payment AND update the balance in one transaction.
-- ---------------------------------------------------------------------
BEGIN;

    -- lock the bill so nobody else can change it until we finish
    SELECT bill_id, balance FROM bill
    WHERE  bill_number = 'BILL-2026-00077'
    FOR UPDATE;

    -- 1. record the payment
    INSERT INTO payment (bill_id, amount, payment_method, payment_reference)
    SELECT bill_id, 500.00, 'Mobile Money', 'DEMO-MOMO-0001'
    FROM   bill WHERE bill_number = 'BILL-2026-00077';

    -- 2. update the outstanding balance
    UPDATE bill
    SET    amount_paid = amount_paid + 500.00,
           status      = CASE WHEN amount_paid + 500.00 >= total_amount
                              THEN 'Paid' ELSE 'Partially Paid' END
    WHERE  bill_number = 'BILL-2026-00077';

COMMIT;

SELECT b.bill_number, b.total_amount, b.amount_paid, b.balance, b.status,
       (SELECT COUNT(*) FROM payment p WHERE p.bill_id = b.bill_id) AS payments_recorded
FROM   bill b WHERE b.bill_number = 'BILL-2026-00077';
-- Expected: paid 500.00 | balance 750.00 | Partially Paid | 1 payment


-- ---------------------------------------------------------------------
-- PART 2: BEGIN ... ROLLBACK  - a payment is cancelled before COMMIT
-- Inside the transaction the balance drops to 250; after ROLLBACK
-- both the payment row and the balance change are undone together.
-- ---------------------------------------------------------------------
BEGIN;

    INSERT INTO payment (bill_id, amount, payment_method, payment_reference)
    SELECT bill_id, 500.00, 'Cash', 'DEMO-CASH-0002'
    FROM   bill WHERE bill_number = 'BILL-2026-00077';

    UPDATE bill
    SET    amount_paid = amount_paid + 500.00, status = 'Partially Paid'
    WHERE  bill_number = 'BILL-2026-00077';

    -- seen INSIDE the transaction: balance 250.00
    SELECT bill_number, amount_paid, balance FROM bill
    WHERE  bill_number = 'BILL-2026-00077';

ROLLBACK;

SELECT b.bill_number, b.amount_paid, b.balance, b.status,
       (SELECT COUNT(*) FROM payment p WHERE p.bill_id = b.bill_id) AS payments_recorded
FROM   bill b WHERE b.bill_number = 'BILL-2026-00077';
-- Expected after ROLLBACK: still paid 500.00 | balance 750.00 | 1 payment


-- ---------------------------------------------------------------------
-- PART 3: Duplicate payment processing is prevented
-- The same Mobile Money reference as Part 1 is sent again (e.g. the
-- cashier clicked "Pay" twice). The function rejects it and nothing changes.
-- ---------------------------------------------------------------------
SELECT * FROM process_payment('BILL-2026-00077', 500.00, 'Mobile Money', 'DEMO-MOMO-0001');
-- Expected: ERROR: Duplicate payment rejected: reference DEMO-MOMO-0001 has already been processed


-- ---------------------------------------------------------------------
-- PART 4: All-or-nothing on failure (atomicity + consistency)
-- Paying GHS 2,000 would make amount_paid larger than the total.
-- The INSERT succeeds, but the UPDATE breaks the CHECK constraint
-- chk_not_overpaid, so the whole transaction fails.
-- Run the block; you will see the error. Then run the ROLLBACK and SELECT.
-- ---------------------------------------------------------------------
BEGIN;
    INSERT INTO payment (bill_id, amount, payment_method, payment_reference)
    SELECT bill_id, 2000.00, 'Card', 'DEMO-CARD-0003'
    FROM   bill WHERE bill_number = 'BILL-2026-00077';

    UPDATE bill
    SET    amount_paid = amount_paid + 2000.00
    WHERE  bill_number = 'BILL-2026-00077';
COMMIT;
-- Expected: ERROR: new row for relation "bill" violates check constraint "chk_not_overpaid"

ROLLBACK;

SELECT b.bill_number, b.amount_paid, b.balance,
       (SELECT COUNT(*) FROM payment p WHERE p.payment_reference = 'DEMO-CARD-0003') AS card_payment_rows
FROM   bill b WHERE b.bill_number = 'BILL-2026-00077';
-- Expected: still paid 500.00 | balance 750.00 | card_payment_rows = 0 (the INSERT was undone too)


-- ---------------------------------------------------------------------
-- PART 5: the safe way - one function call does it all
-- ---------------------------------------------------------------------
SELECT * FROM process_payment('BILL-2026-00077', 100.00, 'Cash', 'DEMO-CASH-0005');
-- Expected: paid 600.00 | balance 650.00 | Partially Paid
-- (Part 6 is in scripts 06c and 06d: two users at the same time.)
