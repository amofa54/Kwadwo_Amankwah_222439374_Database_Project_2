-- =====================================================================
-- CPEN 211: Database System Design - Project 2
-- Script 02: Create all tables, keys and constraints (Task 1)
-- Run while connected to hospital_db.
--
-- Tables (dependency order):
--   department, doctor, patient, appointment, consultation,
--   medication, prescription, bill, payment
-- All patient data used with this schema is fictional/synthetic.
-- =====================================================================

DROP TABLE IF EXISTS payment       CASCADE;
DROP TABLE IF EXISTS bill          CASCADE;
DROP TABLE IF EXISTS prescription  CASCADE;
DROP TABLE IF EXISTS medication    CASCADE;
DROP TABLE IF EXISTS consultation  CASCADE;
DROP TABLE IF EXISTS appointment   CASCADE;
DROP TABLE IF EXISTS patient       CASCADE;
DROP TABLE IF EXISTS doctor        CASCADE;
DROP TABLE IF EXISTS department    CASCADE;

-- ---------------------------------------------------------------------
-- 1. DEPARTMENT  (medical departments)
-- ---------------------------------------------------------------------
CREATE TABLE department (
    department_id    SERIAL        PRIMARY KEY,
    dept_code        VARCHAR(10)   NOT NULL UNIQUE,
    dept_name        VARCHAR(80)   NOT NULL UNIQUE,
    location         VARCHAR(80)   NOT NULL,
    phone            VARCHAR(20)
);

-- ---------------------------------------------------------------------
-- 2. DOCTOR  (doctor registration)
--    db_username links a doctor to his/her PostgreSQL login role, used by
--    the row-level security policy in script 07 (Task 5).
-- ---------------------------------------------------------------------
CREATE TABLE doctor (
    doctor_id        SERIAL        PRIMARY KEY,
    staff_number     VARCHAR(12)   NOT NULL UNIQUE,
    first_name       VARCHAR(50)   NOT NULL,
    last_name        VARCHAR(50)   NOT NULL,
    specialization   VARCHAR(80)   NOT NULL,
    license_number   VARCHAR(20)   NOT NULL UNIQUE,         -- Medical & Dental Council licence
    phone            VARCHAR(20)   NOT NULL,
    email            VARCHAR(100)  NOT NULL UNIQUE CHECK (email LIKE '%_@_%._%'),
    consultation_fee NUMERIC(10,2) NOT NULL CHECK (consultation_fee > 0),
    hire_date        DATE          NOT NULL,
    is_active        BOOLEAN       NOT NULL DEFAULT TRUE,
    db_username      VARCHAR(63)   UNIQUE,
    department_id    INT           NOT NULL
                     REFERENCES department (department_id)
                     ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------
-- 3. PATIENT  (patient registration)
--    Duplicate registrations are blocked by the UNIQUE index below
--    (same name + date of birth + phone = same person) and by the
--    unique hospital number and NHIS number.
-- ---------------------------------------------------------------------
CREATE TABLE patient (
    patient_id        SERIAL        PRIMARY KEY,
    hospital_number   VARCHAR(12)   NOT NULL UNIQUE
                      CHECK (hospital_number ~ '^OMC-[0-9]{6}$'),     -- e.g. OMC-000123
    first_name        VARCHAR(50)   NOT NULL,
    last_name         VARCHAR(50)   NOT NULL,
    gender            CHAR(1)       NOT NULL CHECK (gender IN ('M', 'F')),
    date_of_birth     DATE          NOT NULL CHECK (date_of_birth <= CURRENT_DATE),
    phone             VARCHAR(20)   NOT NULL,
    email             VARCHAR(100)  CHECK (email LIKE '%_@_%._%'),
    address           VARCHAR(150),
    nhis_number       VARCHAR(12)   UNIQUE,                            -- NULL if uninsured
    blood_group       VARCHAR(3)    CHECK (blood_group IN ('A+','A-','B+','B-','AB+','AB-','O+','O-')),
    emergency_contact_name  VARCHAR(100),
    emergency_contact_phone VARCHAR(20),
    registered_at     TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE UNIQUE INDEX uq_patient_identity
    ON patient (LOWER(first_name), LOWER(last_name), date_of_birth, phone);

-- ---------------------------------------------------------------------
-- 4. APPOINTMENT  (appointment scheduling)
--    A doctor cannot be booked twice for the same time slot
--    (cancelled appointments free the slot) -> consistent appointments.
-- ---------------------------------------------------------------------
CREATE TABLE appointment (
    appointment_id   SERIAL        PRIMARY KEY,
    patient_id       INT           NOT NULL
                     REFERENCES patient (patient_id)
                     ON UPDATE CASCADE ON DELETE RESTRICT,
    doctor_id        INT           NOT NULL
                     REFERENCES doctor (doctor_id)
                     ON UPDATE CASCADE ON DELETE RESTRICT,
    appointment_time TIMESTAMP     NOT NULL,
    reason           VARCHAR(200)  NOT NULL,
    status           VARCHAR(10)   NOT NULL DEFAULT 'Scheduled'
                     CHECK (status IN ('Scheduled', 'Completed', 'Cancelled', 'No-Show')),
    created_at       TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_appt_hours CHECK (EXTRACT(HOUR FROM appointment_time) BETWEEN 7 AND 19)
);

CREATE UNIQUE INDEX uq_doctor_timeslot
    ON appointment (doctor_id, appointment_time)
    WHERE status <> 'Cancelled';

-- ---------------------------------------------------------------------
-- 5. CONSULTATION  (patient consultations) - 1:1 with a completed appointment
-- ---------------------------------------------------------------------
CREATE TABLE consultation (
    consultation_id   SERIAL        PRIMARY KEY,
    appointment_id    INT           NOT NULL UNIQUE
                      REFERENCES appointment (appointment_id)
                      ON UPDATE CASCADE ON DELETE RESTRICT,
    symptoms          TEXT          NOT NULL,
    diagnosis         VARCHAR(200)  NOT NULL,
    notes             TEXT,
    temperature_c     NUMERIC(4,1)  CHECK (temperature_c BETWEEN 30 AND 45),
    blood_pressure    VARCHAR(7)    CHECK (blood_pressure ~ '^[0-9]{2,3}/[0-9]{2,3}$'),
    consulted_at      TIMESTAMP     NOT NULL
);

-- ---------------------------------------------------------------------
-- 6. MEDICATION  (drug catalogue)
-- ---------------------------------------------------------------------
CREATE TABLE medication (
    medication_id    SERIAL        PRIMARY KEY,
    drug_name        VARCHAR(80)   NOT NULL,
    form             VARCHAR(20)   NOT NULL
                     CHECK (form IN ('Tablet', 'Capsule', 'Syrup', 'Injection', 'Cream', 'Inhaler', 'Drops')),
    strength         VARCHAR(20)   NOT NULL,
    unit_price       NUMERIC(10,2) NOT NULL CHECK (unit_price >= 0),
    CONSTRAINT uq_medication UNIQUE (drug_name, form, strength)
);

-- ---------------------------------------------------------------------
-- 7. PRESCRIPTION  (associative entity: CONSULTATION M:N MEDICATION)
-- ---------------------------------------------------------------------
CREATE TABLE prescription (
    prescription_id  SERIAL        PRIMARY KEY,
    consultation_id  INT           NOT NULL
                     REFERENCES consultation (consultation_id)
                     ON UPDATE CASCADE ON DELETE CASCADE,
    medication_id    INT           NOT NULL
                     REFERENCES medication (medication_id)
                     ON UPDATE CASCADE ON DELETE RESTRICT,
    dosage           VARCHAR(50)   NOT NULL,          -- e.g. '1 tablet'
    frequency        VARCHAR(50)   NOT NULL,          -- e.g. 'Twice daily'
    duration_days    SMALLINT      NOT NULL CHECK (duration_days BETWEEN 1 AND 365),
    quantity         SMALLINT      NOT NULL CHECK (quantity > 0),
    CONSTRAINT uq_prescription UNIQUE (consultation_id, medication_id)
);

-- ---------------------------------------------------------------------
-- 8. BILL  (medical billing) - one bill per consultation
--    The charges are a snapshot taken when the bill is issued, because
--    fees and drug prices change later. total_amount and balance are
--    GENERATED columns, so they can never be inconsistent.
-- ---------------------------------------------------------------------
CREATE TABLE bill (
    bill_id             SERIAL        PRIMARY KEY,
    bill_number         VARCHAR(16)   NOT NULL UNIQUE
                        CHECK (bill_number ~ '^BILL-[0-9]{4}-[0-9]{5,6}$'),
    consultation_id     INT           NOT NULL UNIQUE
                        REFERENCES consultation (consultation_id)
                        ON UPDATE CASCADE ON DELETE RESTRICT,
    issued_at           TIMESTAMP     NOT NULL,
    consultation_charge NUMERIC(10,2) NOT NULL CHECK (consultation_charge >= 0),
    medication_charge   NUMERIC(10,2) NOT NULL DEFAULT 0 CHECK (medication_charge >= 0),
    other_charges       NUMERIC(10,2) NOT NULL DEFAULT 0 CHECK (other_charges >= 0),
    total_amount        NUMERIC(10,2) GENERATED ALWAYS AS
                        (consultation_charge + medication_charge + other_charges) STORED,
    amount_paid         NUMERIC(10,2) NOT NULL DEFAULT 0 CHECK (amount_paid >= 0),
    balance             NUMERIC(10,2) GENERATED ALWAYS AS
                        (consultation_charge + medication_charge + other_charges - amount_paid) STORED,
    status              VARCHAR(15)   NOT NULL DEFAULT 'Unpaid'
                        CHECK (status IN ('Unpaid', 'Partially Paid', 'Paid')),
    CONSTRAINT chk_not_overpaid
        CHECK (amount_paid <= consultation_charge + medication_charge + other_charges)
);

-- ---------------------------------------------------------------------
-- 9. PAYMENT  (payment processing)
--    payment_reference is UNIQUE: the same receipt/MoMo transaction
--    reference can never be processed twice (prevents duplicate payments).
-- ---------------------------------------------------------------------
CREATE TABLE payment (
    payment_id        SERIAL        PRIMARY KEY,
    bill_id           INT           NOT NULL
                      REFERENCES bill (bill_id)
                      ON UPDATE CASCADE ON DELETE RESTRICT,
    amount            NUMERIC(10,2) NOT NULL CHECK (amount > 0),
    payment_method    VARCHAR(15)   NOT NULL
                      CHECK (payment_method IN ('Cash', 'Mobile Money', 'Card', 'NHIS', 'Bank Transfer')),
    payment_reference VARCHAR(30)   NOT NULL UNIQUE,
    paid_at           TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    received_by       VARCHAR(63)   NOT NULL DEFAULT CURRENT_USER
);

-- ---------------------------------------------------------------------
-- Foreign-key indexes used by joins everywhere.
-- (Indexes for the specific slow queries are added in script 05, Task 3,
--  so that the before/after comparison can be shown.)
-- ---------------------------------------------------------------------
CREATE INDEX idx_doctor_department      ON doctor (department_id);
CREATE INDEX idx_appointment_doctor     ON appointment (doctor_id);
CREATE INDEX idx_prescription_consult   ON prescription (consultation_id);
CREATE INDEX idx_payment_bill           ON payment (bill_id);
