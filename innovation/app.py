# ============================================================================
# Name:        Mihigo Wycliff
# Student ID:  29652
# Group:       Tuesday
# Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
# Script:      innovation/app.py
# Run as:      Python (standard library web server + python-oracledb), logs in to
#              tue_29652_mihigo_voltguard_db as VG_CLERK
# ============================================================================
# Innovation (Phase VII): a small web app for the billing clerk.
#   - shows the bills and a few KPIs read from the real Oracle database;
#   - "Record reading" calls proc_record_meter_reading;
#   - "Generate bill" calls proc_generate_bill;
#   - the app NEVER contains a business rule: the weekday/holiday triggers (Phase VI) and the procedures (Phase V)
#     decide. On a weekday the database refuses and the app only shows the database's own message.
# Security: the app connects as VG_CLERK (role VG_EMPLOYEE: SELECT + EXECUTE only, no INSERT/UPDATE/DELETE), so it
#     cannot bypass the procedures. All values travel as bind variables (no SQL injection). Everything printed on the
#     page is HTML-escaped. The password is read from an environment variable and is never written in a file.
import html
import json
import os
from datetime import datetime
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs, urlparse

import oracledb

DSN = os.environ.get("VG_DSN", "localhost:1521/tue_29652_mihigo_voltguard_db")
USER = os.environ.get("VG_USER", "VG_CLERK")
PASSWORD = os.environ.get("VG_CLERK_PASSWORD")
S = "mihigo_admin."          # schema that owns the objects
esc = html.escape


def connect():
    if not PASSWORD:
        raise RuntimeError("Set the VG_CLERK_PASSWORD environment variable before starting the app.")
    return oracledb.connect(user=USER, password=PASSWORD, dsn=DSN)


def ora_message(exc):
    """First line of the database message, for example 'ORA-20401: Action denied: ...'"""
    err = exc.args[0] if exc.args else exc
    return str(getattr(err, "message", err)).split("\n")[0]


def load_page_data():
    """Everything the page shows, read with the clerk's SELECT / EXECUTE rights."""
    data = {}
    with connect() as conn:
        cur = conn.cursor()
        cur.execute("SELECT " + S + "func_dml_check(NULL), SYS_CONTEXT('USERENV','SESSION_USER'), "
                    "SYS_CONTEXT('USERENV','CON_NAME') FROM dual")
        data["rule"], data["db_user"], data["pdb"] = cur.fetchone()

        cur.execute("SELECT COUNT(*), NVL(SUM(total_amount), 0), "
                    "NVL(SUM(CASE WHEN status <> 'PAID' THEN total_amount END), 0) FROM " + S + "bill")
        data["kpi_bills"], data["kpi_total"], data["kpi_unpaid"] = cur.fetchone()

        cur.execute("SELECT b.bill_id, c.customer_name, m.meter_number, b.consumption_kwh, b.total_amount, "
                    "       TO_CHAR(b.issue_date, 'YYYY-MM-DD'), b.status "
                    "FROM " + S + "bill b "
                    "JOIN " + S + "meter_reading r ON r.meter_reading_id = b.meter_reading_id "
                    "JOIN " + S + "meter m ON m.meter_id = r.meter_id "
                    "LEFT JOIN " + S + "customer c ON c.customer_id = m.customer_id "
                    "ORDER BY b.issue_date DESC, b.bill_id DESC FETCH FIRST 15 ROWS ONLY")
        data["bills"] = cur.fetchall()

        cur.execute("SELECT meter_id, meter_number FROM " + S + "meter WHERE status = 'ACTIVE' ORDER BY meter_number")
        data["meters"] = cur.fetchall()

        cur.execute("SELECT r.meter_reading_id, m.meter_number, TO_CHAR(r.reading_date, 'YYYY-MM-DD HH24:MI'), r.kwh_value "
                    "FROM " + S + "meter_reading r JOIN " + S + "meter m ON m.meter_id = r.meter_id "
                    "WHERE NOT EXISTS (SELECT 1 FROM " + S + "bill b WHERE b.meter_reading_id = r.meter_reading_id) "
                    "ORDER BY r.reading_date DESC FETCH FIRST 20 ROWS ONLY")
        data["unbilled"] = cur.fetchall()
    return data


CSS = """
 body{font-family:Segoe UI,Arial,sans-serif;margin:0;background:#f3f5f9;color:#1c2733}
 header{background:#1f3a5f;color:#fff;padding:14px 28px} header small{opacity:.8}
 main{max-width:1100px;margin:18px auto;padding:0 18px}
 .row{display:flex;gap:14px;flex-wrap:wrap;margin-bottom:14px}
 .card{background:#fff;border-radius:8px;padding:14px 18px;box-shadow:0 1px 3px #0002;flex:1;min-width:230px}
 .kpi b{display:block;font-size:24px;color:#1f3a5f}
 table{border-collapse:collapse;width:100%;font-size:14px} th,td{padding:6px 8px;border-bottom:1px solid #e3e7ee;text-align:left}
 th{background:#eaf0f8}
 .ok{background:#e4f6e8;border-left:5px solid #2e9e4f;padding:10px 14px;margin-bottom:14px}
 .bad{background:#fde8e8;border-left:5px solid #c0392b;padding:10px 14px;margin-bottom:14px}
 .pill{display:inline-block;padding:3px 10px;border-radius:12px;color:#fff;font-weight:600}
 .ALLOWED{background:#2e9e4f}.WEEKDAY,.HOLIDAY{background:#c0392b}
 input,select,button{padding:6px 8px;margin:3px 0;font-size:14px}
 button{background:#1f3a5f;color:#fff;border:0;border-radius:5px;cursor:pointer} button.warn{background:#7a4a14}
"""


def render(d, msg, kind):
    now = datetime.now().replace(second=0, microsecond=0).strftime("%Y-%m-%dT%H:%M")
    rule = d["rule"]
    pill = "ALLOWED" if rule == "ALLOWED" else "DENIED: " + rule
    meters = "".join('<option value="%s">%s</option>' % (esc(str(m[0])), esc(m[1])) for m in d["meters"])
    unbilled = "".join('<option value="%s">%s | %s | %s kWh</option>' % (esc(str(r[0])), esc(r[1]), esc(r[2]), esc(str(r[3])))
                       for r in d["unbilled"])
    bills = "".join("<tr><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>" % (
        esc(str(b[0])), esc(b[1] or "-"), esc(b[2]), esc(str(b[3])), "{:,.0f}".format(b[4]), esc(b[5]), esc(b[6]))
        for b in d["bills"])
    box = '<div class="%s">%s</div>' % ("ok" if kind == "ok" else "bad", esc(msg)) if msg else ""
    return f"""<!doctype html><html lang="en"><head><meta charset="utf-8"><title>VoltGuard clerk app</title>
<style>{CSS}</style></head><body>
<header><b>VoltGuard Rwanda</b> &middot; clerk app <small>&nbsp; connected as <b>{esc(d['db_user'])}</b> to <b>{esc(d['pdb'])}</b></small></header>
<main>{box}
<div class="row">
 <div class="card kpi">Bills<b>{d['kpi_bills']}</b></div>
 <div class="card kpi">Total billed (RWF)<b>{d['kpi_total']:,.0f}</b></div>
 <div class="card kpi">Not yet paid (RWF)<b>{d['kpi_unpaid']:,.0f}</b></div>
 <div class="card kpi">Data entry today<b><span class="pill {esc(rule)}">{esc(pill)}</span></b>
   <small>decided by the database rule, not by this app</small></div>
</div>
<div class="row">
 <div class="card"><h3>Record a meter reading</h3>
  <form method="post" action="/record">
   Meter <select name="meter_id">{meters}</select><br>
   Reading (kWh, cumulative) <input name="kwh" type="number" step="0.01" min="0" required><br>
   Date and time <input name="when" type="datetime-local" value="{now}" required><br>
   <button>Save reading</button> <small>calls proc_record_meter_reading</small>
  </form></div>
 <div class="card"><h3>Generate a bill</h3>
  <form method="post" action="/bill">
   Reading without a bill <select name="reading_id">{unbilled}</select><br>
   <button>Generate bill</button> <small>calls proc_generate_bill</small>
  </form>
  <h3>Security test</h3>
  <form method="post" action="/direct-insert"><button class="warn">Try a direct INSERT into CUSTOMER</button></form>
  <small>The clerk has no INSERT right: the database must refuse.</small></div>
</div>
<div class="card"><h3>Latest bills</h3>
<table><tr><th>Bill</th><th>Customer</th><th>Meter</th><th>kWh</th><th>Amount (RWF)</th><th>Issued</th><th>Status</th></tr>{bills}</table>
<small>Read-only JSON for one meter: /api/bills?meter=VG-0001</small></div>
</main></body></html>"""


def page(msg=None, kind="ok"):
    try:
        return 200, "text/html; charset=utf-8", render(load_page_data(), msg, kind)
    except Exception as exc:                      # connection problem: say it clearly
        return 500, "text/html; charset=utf-8", "<h3>Cannot reach the database</h3><pre>%s</pre>" % esc(ora_message(exc))


def do_record(form):
    try:
        when = datetime.fromisoformat(form["when"][0])
        with connect() as conn:
            cur = conn.cursor()
            rid = cur.var(oracledb.NUMBER)
            cur.execute("BEGIN " + S + "proc_record_meter_reading(:m, :k, :d, :r); END;",
                        m=int(form["meter_id"][0]), k=float(form["kwh"][0]), d=when, r=rid)
            conn.commit()
            return page("Reading saved (id %d)." % rid.getvalue(0), "ok")
    except oracledb.DatabaseError as exc:
        return page(ora_message(exc), "bad")
    except (ValueError, KeyError):
        return page("Please enter a valid number and date.", "bad")


def do_bill(form):
    try:
        with connect() as conn:
            cur = conn.cursor()
            bid = cur.var(oracledb.NUMBER)
            total = cur.var(oracledb.NUMBER)
            cur.execute("DECLARE v_issue DATE := NULL; BEGIN " + S +
                        "proc_generate_bill(:rid, v_issue, :bid, :total); END;",
                        rid=int(form["reading_id"][0]), bid=bid, total=total)
            conn.commit()
            return page("Bill %d created, total %s RWF." % (bid.getvalue(0), "{:,.0f}".format(total.getvalue(0))), "ok")
    except oracledb.DatabaseError as exc:
        return page(ora_message(exc), "bad")
    except (ValueError, KeyError):
        return page("Choose a reading first.", "bad")


def do_direct_insert():
    try:
        with connect() as conn:
            cur = conn.cursor()
            cur.execute("INSERT INTO " + S + "customer (customer_name, district_id, category_id) VALUES (:n, 1, 1)",
                        n="TEST direct insert")
            conn.rollback()
            return page("The insert worked: this must not happen, check the privileges.", "bad")
    except oracledb.DatabaseError as exc:
        return page("Refused by the database, as expected: " + ora_message(exc), "ok")


def api_bills(query):
    """Read-only JSON, the meter number is passed as a bind variable (no SQL injection)."""
    with connect() as conn:
        cur = conn.cursor()
        cur.execute("SELECT b.bill_id, m.meter_number, b.consumption_kwh, b.total_amount, "
                    "       TO_CHAR(b.issue_date, 'YYYY-MM-DD'), b.status "
                    "FROM " + S + "bill b JOIN " + S + "meter_reading r ON r.meter_reading_id = b.meter_reading_id "
                    "JOIN " + S + "meter m ON m.meter_id = r.meter_id WHERE m.meter_number = :m "
                    "ORDER BY b.issue_date DESC", m=query.get("meter", [""])[0])
        cols = ["bill_id", "meter_number", "consumption_kwh", "total_amount", "issue_date", "status"]
        return 200, "application/json", json.dumps([dict(zip(cols, row)) for row in cur.fetchall()], default=str)


class Handler(BaseHTTPRequestHandler):
    def reply(self, result):
        status, ctype, body = result
        data = body.encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        url = urlparse(self.path)
        if url.path == "/":
            self.reply(page())
        elif url.path == "/api/bills":
            try:
                self.reply(api_bills(parse_qs(url.query)))
            except Exception as exc:
                self.reply((500, "application/json", json.dumps({"error": ora_message(exc)})))
        else:
            self.reply((404, "text/plain; charset=utf-8", "Not found"))

    def do_POST(self):
        length = int(self.headers.get("Content-Length", 0))
        form = parse_qs(self.rfile.read(length).decode("utf-8"))
        route = urlparse(self.path).path
        if route == "/record":
            self.reply(do_record(form))
        elif route == "/bill":
            self.reply(do_bill(form))
        elif route == "/direct-insert":
            self.reply(do_direct_insert())
        else:
            self.reply((404, "text/plain; charset=utf-8", "Not found"))


if __name__ == "__main__":
    print("VoltGuard clerk app running on http://127.0.0.1:5000  (press Ctrl+C to stop)")
    HTTPServer(("127.0.0.1", 5000), Handler).serve_forever()
