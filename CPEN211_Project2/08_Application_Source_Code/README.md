# Odo Medical Centre – Hospital Management System (CPEN 211 Project 2)

A web application for the hospital database `hospital_db`. It runs in any browser and
works on phones too: open it on a phone and choose **Add to Home screen** to install it like an app.
All patient data is fictional.

## What it does

| Role (PostgreSQL login) | Can do in the app |
|---|---|
| Receptionist (`recep_ama`) | Register patients (duplicates are blocked), search patients, book / cancel appointments |
| Doctor (`dr_boateng`) | See own appointments, record consultations and prescriptions in one transaction, see only own patients' clinical records (row-level security) |
| Administrator (`admin_kwame`) | Everything above plus billing, payments through `process_payment()` (locks the bill, blocks duplicate references), and revenue reports |

Security is enforced **by PostgreSQL**, not just by the app: each user logs in with his or her
own database role from script `07_security.sql`, so the GRANTs, REVOKEs and row-level security policies apply directly.

## Run it (Windows)

1. Run the database scripts first, at least `01`, `02`, `03`, `06a` and `07`.
2. Install Python 3.10 or newer, then in this folder run:
   ```
   pip install -r requirements.txt
   python app.py
   ```
3. Open **http://localhost:5000** and log in, for example as `recep_ama` / `Recep@2026`.

If PostgreSQL is not on `localhost:5432`, set `HMS_DB_HOST`, `HMS_DB_PORT` or `HMS_DB_NAME` before running.

## Open it on a phone (mobile demo)

1. Connect the phone to the **same Wi-Fi** as the laptop.
2. On the laptop run `ipconfig` and note the **IPv4 Address**, for example 192.168.1.23.
3. On the phone open **http://192.168.1.23:5000**. Allow Python through the Windows Firewall if asked.
4. In Chrome, tap **⋮ → Add to Home screen** to install it.

## Files

```
app.py               all routes and database access (psycopg2, parameterised SQL)
templates/           pages (Bootstrap 5, responsive for phones)
static/              styles, icons, PWA manifest, service worker, local Bootstrap copy (works offline)
requirements.txt     Flask, psycopg2-binary
```
