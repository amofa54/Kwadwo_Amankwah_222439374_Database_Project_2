-- =====================================================================
-- CPEN 211: Database System Design - Project 2
-- Script 06a: Safe payment processing function (Task 4)
-- Run the whole file once while connected to hospital_db.
--
-- process_payment() does the whole payment as ONE unit of work:
--   1. locks the bill row (SELECT ... FOR UPDATE) so no one else can
--      change it at the same time            -> concurrency control
--   2. rejects a reference that was already used -> no duplicate payments
--   3. rejects amounts above the balance         -> consistency
--   4. records the payment                       -> requirement 1
--   5. updates amount_paid / balance / status    -> requirement 2
-- If any step fails, PostgreSQL rolls back every step   -> atomicity.
-- The web application calls this function for every payment.
-- =====================================================================

CREATE OR REPLACE FUNCTION process_payment(
    p_bill_number  VARCHAR,
    p_amount       NUMERIC,
    p_method       VARCHAR,
    p_reference    VARCHAR
)
RETURNS TABLE (
    r_payment_id   INT,
    r_bill_number  VARCHAR,
    r_total        NUMERIC,
    r_amount_paid  NUMERIC,
    r_balance      NUMERIC,
    r_status       VARCHAR
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_bill  bill%ROWTYPE;
    v_pid   INT;
BEGIN
    -- 1. lock the bill row until this transaction ends
    SELECT * INTO v_bill
    FROM   bill b
    WHERE  b.bill_number = p_bill_number
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Bill % does not exist', p_bill_number;
    END IF;

    -- 2. duplicate payment check (the UNIQUE constraint is a second guard)
    IF EXISTS (SELECT 1 FROM payment py WHERE py.payment_reference = p_reference) THEN
        RAISE EXCEPTION 'Duplicate payment rejected: reference % has already been processed', p_reference
              USING ERRCODE = 'unique_violation';
    END IF;

    -- 3. amount checks
    IF p_amount <= 0 THEN
        RAISE EXCEPTION 'Payment amount must be greater than zero';
    END IF;
    IF p_amount > v_bill.balance THEN
        RAISE EXCEPTION 'Payment of GHS % exceeds the outstanding balance of GHS %', p_amount, v_bill.balance;
    END IF;

    -- 4. record the payment
    INSERT INTO payment (bill_id, amount, payment_method, payment_reference)
    VALUES (v_bill.bill_id, p_amount, p_method, p_reference)
    RETURNING payment_id INTO v_pid;

    -- 5. update the outstanding balance and status
    UPDATE bill b
    SET    amount_paid = b.amount_paid + p_amount,
           status      = CASE WHEN b.amount_paid + p_amount >= b.total_amount
                              THEN 'Paid' ELSE 'Partially Paid' END
    WHERE  b.bill_id = v_bill.bill_id;

    RETURN QUERY
    SELECT v_pid, b.bill_number, b.total_amount, b.amount_paid, b.balance, b.status
    FROM   bill b
    WHERE  b.bill_id = v_bill.bill_id;
END;
$$;
