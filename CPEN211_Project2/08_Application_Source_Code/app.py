"""
Odo Medical Centre - Hospital Management and Patient Record System
CPEN 211 Project 2 - web application (works on desktop and mobile browsers)

Security design: there is no separate "app password table". Each user logs in
with his/her own PostgreSQL login role (admin_kwame, dr_boateng, recep_ama ...).
The app connects to PostgreSQL AS THAT USER, so every permission, REVOKE and
row-level security policy from script 07 is enforced by the database itself.

Run:   pip install -r requirements.txt
       python app.py            ->  http://localhost:5000
Phone: connect the phone to the same Wi-Fi and open http://<laptop-IP>:5000
"""
import os
import secrets
import datetime as dt
from functools import wraps

import psycopg2
import psycopg2.extras
from psycopg2 import errors
from flask import (Flask, render_template, request, redirect, url_for,
                   session, flash, g, abort)

DB_HOST = os.environ.get("HMS_DB_HOST", "localhost")
DB_PORT = int(os.environ.get("HMS_DB_PORT", "5432"))
DB_NAME = os.environ.get("HMS_DB_NAME", "hospital_db")

app = Flask(__name__)
app.secret_key = os.environ.get("HMS_SECRET_KEY", secrets.token_hex(32))
app.config["SESSION_COOKIE_HTTPONLY"] = True
app.config["SESSION_COOKIE_SAMESITE"] = "Lax"
app.config["PERMANENT_SESSION_LIFETIME"] = dt.timedelta(hours=8)

# Server-side login store: the browser only ever holds a random token,
# never the database password.
LOGINS = {}

ROLE_LABELS = {"admin": "Administrator", "doctor": "Doctor", "receptionist": "Receptionist"}


# ----------------------------------------------------------------- database
def connect(user, password):
    return psycopg2.connect(host=DB_HOST, port=DB_PORT, dbname=DB_NAME,
                            user=user, password=password,
                            cursor_factory=psycopg2.extras.RealDictCursor,
                            connect_timeout=5,
                            application_name="odo-hms")


def db():
    """One connection per request, as the logged-in user."""
    if "db" not in g:
        cred = LOGINS.get(session.get("token"))
        if not cred:
            abort(401)
        g.db = connect(cred["user"], cred["password"])
    return g.db


@app.teardown_appcontext
def close_db(exc):
    conn = g.pop("db", None)
    if conn is not None:
        conn.close()


def query(sql, params=None, one=False):
    with db().cursor() as cur:
        cur.execute(sql, params or ())
        rows = cur.fetchall() if cur.description else []
    db().commit()
    return (rows[0] if rows else None) if one else rows


def detect_role(conn):
    with conn.cursor() as cur:
        cur.execute("""
            SELECT r.rolsuper,
                   pg_has_role(current_user, 'hospital_admin',    'MEMBER') AS is_admin,
                   pg_has_role(current_user, 'doctor_role',       'MEMBER') AS is_doctor,
                   pg_has_role(current_user, 'receptionist_role', 'MEMBER') AS is_recep
            FROM pg_roles r WHERE r.rolname = current_user""")
        r = cur.fetchone()
    if r["rolsuper"] or r["is_admin"]:
        return "admin"
    if r["is_doctor"]:
        return "doctor"
    if r["is_recep"]:
        return "receptionist"
    return None


# ----------------------------------------------------------------- access control
def login_required(*roles):
    def deco(fn):
        @wraps(fn)
        def wrapper(*a, **kw):
            cred = LOGINS.get(session.get("token"))
            if not cred:
                return redirect(url_for("login", next=request.path))
            if roles and cred["role"] not in roles:
                flash("Your role is not allowed to open that page.", "danger")
                return redirect(url_for("dashboard"))
            g.user = cred
            return fn(*a, **kw)
        return wrapper
    return deco


@app.errorhandler(errors.InsufficientPrivilege)
def denied(e):
    flash(f"Access denied by the database: {e.pgerror.splitlines()[0] if e.pgerror else e}", "danger")
    return redirect(url_for("dashboard"))


@app.errorhandler(401)
def unauth(e):
    return redirect(url_for("login"))


@app.context_processor
def inject():
    cred = LOGINS.get(session.get("token"))
    return {"me": cred, "role_label": ROLE_LABELS.get(cred["role"]) if cred else None,
            "today": dt.date.today()}


def pg_message(e):
    return (e.diag.message_primary if getattr(e, "diag", None) and e.diag.message_primary else str(e)).strip()


# ----------------------------------------------------------------- auth
@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        user = request.form.get("username", "").strip()
        pw = request.form.get("password", "")
        try:
            conn = connect(user, pw)
        except psycopg2.OperationalError:
            flash("Wrong username or password, or this user is not allowed to connect.", "danger")
            return render_template("login.html"), 401
        try:
            role = detect_role(conn)
            doctor = None
            if role == "doctor":
                with conn.cursor() as cur:
                    cur.execute("SELECT doctor_id, first_name, last_name FROM doctor WHERE db_username = current_user")
                    doctor = cur.fetchone()
        finally:
            conn.close()
        if role is None:
            flash("This database user has no hospital role.", "danger")
            return render_template("login.html"), 403
        token = secrets.token_urlsafe(32)
        LOGINS[token] = {"user": user, "password": pw, "role": role,
                         "doctor_id": doctor["doctor_id"] if doctor else None,
                         "display": f"Dr. {doctor['first_name']} {doctor['last_name']}" if doctor else user}
        session.clear()
        session["token"] = token
        session.permanent = True
        return redirect(request.args.get("next") or url_for("dashboard"))
    return render_template("login.html")


@app.route("/logout")
def logout():
    LOGINS.pop(session.pop("token", None), None)
    flash("You have been logged out.", "info")
    return redirect(url_for("login"))


# ----------------------------------------------------------------- dashboard
@app.route("/")
@login_required()
def dashboard():
    role = g.user["role"]
    stats = {}
    stats["patients"] = query("SELECT COUNT(*) AS n FROM patient", one=True)["n"]
    if role == "doctor":
        stats["my_upcoming"] = query("""SELECT COUNT(*) AS n FROM appointment
                                        WHERE doctor_id = %s AND status = 'Scheduled'""",
                                     (g.user["doctor_id"],), one=True)["n"]
        stats["my_consultations"] = query("SELECT COUNT(*) AS n FROM consultation", one=True)["n"]
    else:
        stats["scheduled"] = query("SELECT COUNT(*) AS n FROM appointment WHERE status = 'Scheduled'", one=True)["n"]
    if role == "admin":
        stats["outstanding"] = query("SELECT COALESCE(SUM(balance),0) AS n FROM bill WHERE balance > 0", one=True)["n"]
        stats["to_bill"] = query("""SELECT COUNT(*) AS n FROM consultation c
                                    LEFT JOIN bill b ON b.consultation_id = c.consultation_id
                                    WHERE b.bill_id IS NULL""", one=True)["n"]
    upcoming = query("""
        SELECT a.appointment_id, a.appointment_time, a.status, a.reason,
               p.first_name || ' ' || p.last_name AS patient, p.hospital_number,
               'Dr. ' || d.first_name || ' ' || d.last_name AS doctor
        FROM appointment a JOIN patient p ON p.patient_id = a.patient_id
        JOIN doctor d ON d.doctor_id = a.doctor_id
        WHERE a.status = 'Scheduled' AND (%s IS NULL OR a.doctor_id = %s)
        ORDER BY a.appointment_time LIMIT 8""", (g.user["doctor_id"], g.user["doctor_id"]))
    return render_template("dashboard.html", stats=stats, upcoming=upcoming)


# ----------------------------------------------------------------- patients
@app.route("/patients")
@login_required()
def patients():
    q = request.args.get("q", "").strip()
    if q:
        rows = query("""SELECT * FROM patient
                        WHERE hospital_number ILIKE %(q)s OR phone = %(exact)s
                           OR (first_name || ' ' || last_name) ILIKE %(q)s
                        ORDER BY registered_at DESC LIMIT 50""", {"q": f"%{q}%", "exact": q})
    else:
        rows = query("SELECT * FROM patient ORDER BY registered_at DESC LIMIT 50")
    return render_template("patients.html", rows=rows, q=q)


@app.route("/patients/new", methods=["GET", "POST"])
@login_required("admin", "receptionist")
def patient_new():
    f = request.form
    if request.method == "POST":
        try:
            nxt = query("""SELECT 'OMC-' || LPAD((COALESCE(MAX(SUBSTRING(hospital_number FROM 5)::INT), 0) + 1)::TEXT, 6, '0') AS n
                           FROM patient WHERE hospital_number < 'OMC-100000'""", one=True)["n"]
            row = query("""INSERT INTO patient (hospital_number, first_name, last_name, gender, date_of_birth, phone,
                                                email, address, nhis_number, blood_group,
                                                emergency_contact_name, emergency_contact_phone)
                           VALUES (%s,%s,%s,%s,%s,%s,NULLIF(%s,''),NULLIF(%s,''),NULLIF(%s,''),NULLIF(%s,''),
                                   NULLIF(%s,''),NULLIF(%s,''))
                           RETURNING patient_id, hospital_number""",
                        (nxt, f["first_name"].strip(), f["last_name"].strip(), f["gender"], f["date_of_birth"],
                         f["phone"].strip(), f.get("email", ""), f.get("address", ""), f.get("nhis_number", ""),
                         f.get("blood_group", ""), f.get("ec_name", ""), f.get("ec_phone", "")), one=True)
            flash(f"Patient registered with hospital number {row['hospital_number']}.", "success")
            return redirect(url_for("patient_detail", pid=row["patient_id"]))
        except errors.UniqueViolation as e:
            db().rollback()
            if "uq_patient_identity" in str(e):
                flash("Duplicate registration blocked: a patient with the same name, date of birth and phone already exists.", "warning")
            else:
                flash(f"Duplicate value: {pg_message(e)}", "warning")
        except (errors.CheckViolation, errors.InvalidDatetimeFormat, errors.DatetimeFieldOverflow) as e:
            db().rollback()
            flash(f"Invalid data: {pg_message(e)}", "danger")
    return render_template("patient_form.html", f=f)


@app.route("/patients/<int:pid>")
@login_required()
def patient_detail(pid):
    p = query("SELECT * FROM patient WHERE patient_id = %s", (pid,), one=True)
    if not p:
        abort(404)
    history = query("""
        SELECT a.appointment_id, a.appointment_time, a.status, a.reason,
               'Dr. ' || d.first_name || ' ' || d.last_name AS doctor, dep.dept_name,
               ROW_NUMBER() OVER (ORDER BY a.appointment_time) AS visit_no
        FROM appointment a JOIN doctor d ON d.doctor_id = a.doctor_id
        JOIN department dep ON dep.department_id = d.department_id
        WHERE a.patient_id = %s ORDER BY a.appointment_time DESC""", (pid,))
    clinical = []
    if g.user["role"] in ("doctor", "admin"):
        # row-level security decides which of these rows a doctor may see
        clinical = query("""
            SELECT c.consultation_id, c.consulted_at, c.diagnosis, c.symptoms,
                   'Dr. ' || d.first_name || ' ' || d.last_name AS doctor,
                   (SELECT STRING_AGG(m.drug_name || ' ' || m.strength || ' (' || pr.frequency || ')', '; ')
                    FROM prescription pr JOIN medication m ON m.medication_id = pr.medication_id
                    WHERE pr.consultation_id = c.consultation_id) AS medicines
            FROM consultation c JOIN appointment a ON a.appointment_id = c.appointment_id
            JOIN doctor d ON d.doctor_id = a.doctor_id
            WHERE a.patient_id = %s ORDER BY c.consulted_at DESC""", (pid,))
    return render_template("patient_detail.html", p=p, history=history, clinical=clinical)


# ----------------------------------------------------------------- appointments
@app.route("/appointments")
@login_required()
def appointments():
    status = request.args.get("status", "Scheduled")
    mine = g.user["role"] == "doctor"
    rows = query("""
        SELECT a.appointment_id, a.appointment_time, a.status, a.reason, a.patient_id,
               p.first_name || ' ' || p.last_name AS patient, p.hospital_number,
               'Dr. ' || d.first_name || ' ' || d.last_name AS doctor, dep.dept_name
        FROM appointment a JOIN patient p ON p.patient_id = a.patient_id
        JOIN doctor d ON d.doctor_id = a.doctor_id
        JOIN department dep ON dep.department_id = d.department_id
        WHERE (%(st)s = 'All' OR a.status = %(st)s)
          AND (%(doc)s IS NULL OR a.doctor_id = %(doc)s)
        ORDER BY CASE WHEN a.status = 'Scheduled' THEN a.appointment_time END ASC,
                 a.appointment_time DESC
        LIMIT 100""", {"st": status, "doc": g.user["doctor_id"] if mine else None})
    return render_template("appointments.html", rows=rows, status=status)


@app.route("/appointments/new", methods=["GET", "POST"])
@login_required("admin", "receptionist")
def appointment_new():
    f = request.form
    if request.method == "POST":
        try:
            pat = query("SELECT patient_id FROM patient WHERE hospital_number = %s", (f["hospital_number"].strip().upper(),), one=True)
            if not pat:
                flash("No patient has that hospital number. Register the patient first.", "warning")
            else:
                when = f"{f['date']} {f['time']}"
                query("""INSERT INTO appointment (patient_id, doctor_id, appointment_time, reason)
                         VALUES (%s, %s, %s, %s)""", (pat["patient_id"], int(f["doctor_id"]), when, f["reason"].strip()))
                flash("Appointment booked.", "success")
                return redirect(url_for("appointments"))
        except errors.UniqueViolation:
            db().rollback()
            flash("That doctor already has an appointment at this time. Choose another slot.", "warning")
        except errors.CheckViolation:
            db().rollback()
            flash("Appointments must be between 07:00 and 19:59.", "warning")
    doctors = query("""SELECT d.doctor_id, 'Dr. ' || d.first_name || ' ' || d.last_name || ' - ' || dep.dept_name AS label
                       FROM doctor d JOIN department dep ON dep.department_id = d.department_id
                       WHERE d.is_active ORDER BY dep.dept_name, d.last_name""")
    return render_template("appointment_form.html", f=f, doctors=doctors,
                           hn=request.args.get("hn", ""))


@app.route("/appointments/<int:aid>/status", methods=["POST"])
@login_required("admin", "receptionist", "doctor")
def appointment_status(aid):
    new = request.form["status"]
    if new not in ("Cancelled", "No-Show"):
        abort(400)
    query("UPDATE appointment SET status = %s WHERE appointment_id = %s AND status = 'Scheduled'", (new, aid))
    flash(f"Appointment {aid} marked {new}.", "info")
    return redirect(request.referrer or url_for("appointments"))


# ----------------------------------------------------------------- consultations (doctor)
@app.route("/appointments/<int:aid>/consult", methods=["GET", "POST"])
@login_required("doctor")
def consult(aid):
    a = query("""SELECT a.*, p.first_name || ' ' || p.last_name AS patient, p.hospital_number,
                        p.date_of_birth, p.gender, p.blood_group
                 FROM appointment a JOIN patient p ON p.patient_id = a.patient_id
                 WHERE a.appointment_id = %s AND a.doctor_id = %s""", (aid, g.user["doctor_id"]), one=True)
    if not a:
        flash("That appointment is not assigned to you.", "danger")
        return redirect(url_for("appointments"))
    meds = query("SELECT medication_id, drug_name || ' ' || strength || ' ' || form AS label FROM medication ORDER BY drug_name")
    f = request.form
    if request.method == "POST":
        conn = db()
        try:
            with conn:                                     # ONE transaction: all or nothing
                with conn.cursor() as cur:
                    cur.execute("""INSERT INTO consultation (appointment_id, symptoms, diagnosis, notes,
                                                             temperature_c, blood_pressure, consulted_at)
                                   VALUES (%s,%s,%s,NULLIF(%s,''),NULLIF(%s,'')::NUMERIC,NULLIF(%s,''),CURRENT_TIMESTAMP)
                                   RETURNING consultation_id""",
                                (aid, f["symptoms"], f["diagnosis"], f.get("notes", ""),
                                 f.get("temperature", ""), f.get("bp", "")))
                    cid = cur.fetchone()["consultation_id"]
                    for i in range(1, 4):
                        mid = f.get(f"med{i}")
                        if mid:
                            cur.execute("""INSERT INTO prescription (consultation_id, medication_id, dosage, frequency,
                                                                     duration_days, quantity)
                                           VALUES (%s,%s,%s,%s,%s,%s)""",
                                        (cid, int(mid), f.get(f"dose{i}") or "1 tablet", f.get(f"freq{i}") or "Twice daily",
                                         int(f.get(f"days{i}") or 5), int(f.get(f"qty{i}") or 10)))
                    cur.execute("UPDATE appointment SET status = 'Completed' WHERE appointment_id = %s", (aid,))
            flash("Consultation saved. The accounts office can now issue the bill.", "success")
            return redirect(url_for("patient_detail", pid=a["patient_id"]))
        except psycopg2.Error as e:
            flash(f"Could not save - nothing was saved: {pg_message(e)}", "danger")
    return render_template("consult_form.html", a=a, meds=meds, f=f)


# ----------------------------------------------------------------- billing (admin)
@app.route("/bills")
@login_required("admin")
def bills():
    show = request.args.get("show", "outstanding")
    rows = query("""
        SELECT b.*, p.first_name || ' ' || p.last_name AS patient, p.hospital_number
        FROM bill b JOIN consultation c ON c.consultation_id = b.consultation_id
        JOIN appointment a ON a.appointment_id = c.appointment_id
        JOIN patient p ON p.patient_id = a.patient_id
        WHERE (%s = 'all' OR b.balance > 0)
        ORDER BY b.issued_at DESC LIMIT 100""", (show,))
    to_bill = query("""
        SELECT c.consultation_id, c.consulted_at, c.diagnosis, p.first_name || ' ' || p.last_name AS patient,
               d.consultation_fee
        FROM consultation c JOIN appointment a ON a.appointment_id = c.appointment_id
        JOIN patient p ON p.patient_id = a.patient_id JOIN doctor d ON d.doctor_id = a.doctor_id
        LEFT JOIN bill b ON b.consultation_id = c.consultation_id
        WHERE b.bill_id IS NULL ORDER BY c.consulted_at""")
    return render_template("bills.html", rows=rows, show=show, to_bill=to_bill)


@app.route("/bills/create/<int:cid>", methods=["POST"])
@login_required("admin")
def bill_create(cid):
    other = request.form.get("other_charges") or "0"
    try:
        row = query("""
            INSERT INTO bill (bill_number, consultation_id, issued_at, consultation_charge, medication_charge, other_charges)
            SELECT 'BILL-' || EXTRACT(YEAR FROM CURRENT_DATE) || '-' ||
                       LPAD((COALESCE((SELECT MAX(bill_id) FROM bill), 0) + 1)::TEXT, 5, '0'),
                   c.consultation_id, CURRENT_TIMESTAMP, d.consultation_fee,
                   COALESCE((SELECT SUM(pr.quantity * m.unit_price) FROM prescription pr
                             JOIN medication m ON m.medication_id = pr.medication_id
                             WHERE pr.consultation_id = c.consultation_id), 0),
                   %s::NUMERIC
            FROM consultation c JOIN appointment a ON a.appointment_id = c.appointment_id
            JOIN doctor d ON d.doctor_id = a.doctor_id
            WHERE c.consultation_id = %s
            RETURNING bill_id, bill_number""", (other, cid), one=True)
        flash(f"Bill {row['bill_number']} issued.", "success")
        return redirect(url_for("bill_detail", bid=row["bill_id"]))
    except psycopg2.Error as e:
        db().rollback()
        flash(f"Could not create bill: {pg_message(e)}", "danger")
        return redirect(url_for("bills"))


@app.route("/bills/<int:bid>", methods=["GET", "POST"])
@login_required("admin")
def bill_detail(bid):
    if request.method == "POST":
        f = request.form
        try:
            # process_payment() locks the bill, blocks duplicate references and
            # records the payment + new balance in ONE transaction (script 06a)
            r = query("SELECT * FROM process_payment(%s, %s::NUMERIC, %s, %s)",
                      (f["bill_number"], f["amount"], f["method"], f["reference"]), one=True)
            flash(f"Payment of GHS {float(f['amount']):,.2f} recorded. New balance GHS {r['r_balance']:,.2f} ({r['r_status']}).", "success")
        except psycopg2.Error as e:
            db().rollback()
            flash(f"Payment rejected - nothing was changed: {pg_message(e)}", "danger")
        return redirect(url_for("bill_detail", bid=bid))
    b = query("""SELECT b.*, p.first_name || ' ' || p.last_name AS patient, p.hospital_number, p.patient_id,
                        c.diagnosis, 'Dr. ' || d.first_name || ' ' || d.last_name AS doctor
                 FROM bill b JOIN consultation c ON c.consultation_id = b.consultation_id
                 JOIN appointment a ON a.appointment_id = c.appointment_id
                 JOIN patient p ON p.patient_id = a.patient_id JOIN doctor d ON d.doctor_id = a.doctor_id
                 WHERE b.bill_id = %s""", (bid,), one=True)
    if not b:
        abort(404)
    pays = query("SELECT * FROM payment WHERE bill_id = %s ORDER BY paid_at", (bid,))
    # a reference generated when the form is shown: submitting the same form
    # twice re-uses it, so the second submit is rejected as a duplicate
    ref = f"APP-{dt.datetime.now():%y%m%d%H%M%S}-{secrets.token_hex(2).upper()}"
    return render_template("bill_detail.html", b=b, pays=pays, ref=ref)


# ----------------------------------------------------------------- reports (admin)
@app.route("/reports")
@login_required("admin")
def reports():
    year = int(request.args.get("year", dt.date.today().year))
    dept = query("""
        SELECT dep.dept_name, COUNT(b.bill_id) AS bills, COALESCE(SUM(b.total_amount),0) AS billed,
               COALESCE(SUM(b.amount_paid),0) AS collected, COALESCE(SUM(b.balance),0) AS outstanding,
               ROUND(AVG(b.consultation_charge),2) AS avg_consult
        FROM department dep
        LEFT JOIN doctor d ON d.department_id = dep.department_id
        LEFT JOIN appointment a ON a.doctor_id = d.doctor_id
        LEFT JOIN consultation c ON c.appointment_id = a.appointment_id
        LEFT JOIN bill b ON b.consultation_id = c.consultation_id AND EXTRACT(YEAR FROM b.issued_at) = %s
        GROUP BY dep.dept_name ORDER BY collected DESC""", (year,))
    monthly = query("""
        WITH m AS (SELECT DATE_TRUNC('month', paid_at)::DATE AS mon, COUNT(*) AS n, SUM(amount) AS rev
                   FROM payment WHERE EXTRACT(YEAR FROM paid_at) = %s GROUP BY 1)
        SELECT TO_CHAR(mon, 'Mon YYYY') AS month, n, rev,
               SUM(rev) OVER (ORDER BY mon) AS running
        FROM m ORDER BY mon""", (year,))
    ranking = query("""
        SELECT RANK() OVER (ORDER BY COUNT(c.consultation_id) DESC) AS rank,
               'Dr. ' || d.first_name || ' ' || d.last_name AS doctor, d.specialization,
               COUNT(c.consultation_id) AS consultations
        FROM doctor d LEFT JOIN appointment a ON a.doctor_id = d.doctor_id
                           AND EXTRACT(YEAR FROM a.appointment_time) = %s
        LEFT JOIN consultation c ON c.appointment_id = a.appointment_id
        GROUP BY d.doctor_id ORDER BY rank, doctor""", (year,))
    peak = max([float(r["rev"]) for r in monthly] or [1])
    return render_template("reports.html", dept=dept, monthly=monthly, ranking=ranking, year=year, peak=peak)


# ----------------------------------------------------------------- PWA files
@app.route("/manifest.webmanifest")
def manifest():
    return app.send_static_file("manifest.webmanifest"), 200, {"Content-Type": "application/manifest+json"}


@app.route("/sw.js")
def sw():
    return app.send_static_file("sw.js"), 200, {"Content-Type": "application/javascript"}


@app.template_filter("ghs")
def ghs(v):
    return f"GHS {float(v or 0):,.2f}"


if __name__ == "__main__":
    # host 0.0.0.0 lets a phone on the same Wi-Fi open the app
    app.run(host="0.0.0.0", port=int(os.environ.get("PORT", "5000")), debug=False)
