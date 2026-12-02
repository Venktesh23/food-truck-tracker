"""Food Truck Tracker — Tampa / USF.

A small Flask web app backed by Postgres.
Two containers (app + db) run on the same user-defined Docker network,
created and managed by Terraform (see ../terraform/).

Endpoints:
  GET  /                  HTML page listing trucks + add-truck form
  GET  /health            {"status": "ok", "db": "ok"} when the DB answers
  GET  /api/trucks        list all trucks (?status=open&cuisine=Mexican)
  GET  /api/trucks/<id>   one truck
  POST /api/trucks        add a truck (JSON or form)
  POST /api/trucks/<id>/toggle  flip open <-> closed
  DELETE /api/trucks/<id> remove a truck
"""
import os
from contextlib import closing

import psycopg2
import psycopg2.extras
from flask import Flask, jsonify, redirect, render_template, request

app = Flask(__name__)

DATABASE_URL = os.environ.get(
    "DATABASE_URL", "postgres://foodtruck:foodtruck@foodtruck-db:5432/foodtrucks"
)
VALID_STATUSES = ("open", "closed")


def get_conn():
    # psycopg2's own context manager only ends the transaction; closing()
    # makes sure the connection itself is released after every request.
    return closing(psycopg2.connect(DATABASE_URL))


@app.route("/health")
def health():
    try:
        with get_conn() as conn:
            with conn.cursor() as cur:
                cur.execute("SELECT 1;")
                cur.fetchone()
        return jsonify({"status": "ok", "db": "ok"})
    except Exception as exc:  # noqa: BLE001 - surface the cause in the API
        return jsonify({"status": "error", "db": str(exc)}), 500


@app.route("/")
def index():
    with get_conn() as conn:
        with conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor) as cur:
            cur.execute("SELECT * FROM food_trucks ORDER BY id;")
            trucks = [dict(r) for r in cur.fetchall()]
    return render_template("index.html", trucks=trucks)


@app.route("/api/trucks")
def list_trucks():
    status = request.args.get("status")
    cuisine = request.args.get("cuisine")
    if status and status not in VALID_STATUSES:
        return jsonify({"error": "status must be 'open' or 'closed'"}), 400
    query = "SELECT * FROM food_trucks"
    clauses, params = [], []
    if status:
        clauses.append("status = %s")
        params.append(status)
    if cuisine:
        clauses.append("cuisine ILIKE %s")
        params.append(f"%{cuisine}%")
    if clauses:
        query += " WHERE " + " AND ".join(clauses)
    query += " ORDER BY id;"
    with get_conn() as conn:
        with conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor) as cur:
            cur.execute(query, params)
            trucks = [dict(r) for r in cur.fetchall()]
    return jsonify(trucks)


@app.route("/api/trucks/<int:truck_id>")
def get_truck(truck_id):
    with get_conn() as conn:
        with conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor) as cur:
            cur.execute("SELECT * FROM food_trucks WHERE id = %s;", (truck_id,))
            row = cur.fetchone()
    if row is None:
        return jsonify({"error": "truck not found"}), 404
    return jsonify(dict(row))


@app.route("/api/trucks", methods=["POST"])
def add_truck():
    is_form = not request.is_json
    data = request.form if is_form else request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify({"error": "request body must be a JSON object"}), 400
    name = data.get("name")
    cuisine = data.get("cuisine")
    location = data.get("location")
    status = data.get("status") or "open"
    if not name or not cuisine or not location:
        return jsonify({"error": "name, cuisine and location are required"}), 400
    if status not in VALID_STATUSES:
        return jsonify({"error": "status must be 'open' or 'closed'"}), 400
    with get_conn() as conn:
        with conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor) as cur:
            cur.execute(
                "INSERT INTO food_trucks "
                "(name, cuisine, location, status, menu_item, hours) "
                "VALUES (%s, %s, %s, %s, %s, %s) RETURNING *;",
                (
                    name,
                    cuisine,
                    location,
                    status,
                    data.get("menu_item") or "",
                    data.get("hours") or "",
                ),
            )
            row = cur.fetchone()
        conn.commit()
    if is_form:
        # The HTML form on "/" posts here; send the browser back to the list.
        return redirect("/", code=303)
    return jsonify(dict(row)), 201


@app.route("/api/trucks/<int:truck_id>/toggle", methods=["POST"])
def toggle_truck(truck_id):
    with get_conn() as conn:
        with conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor) as cur:
            cur.execute(
                "UPDATE food_trucks SET status = "
                "CASE WHEN status = 'open' THEN 'closed' ELSE 'open' END "
                "WHERE id = %s RETURNING *;",
                (truck_id,),
            )
            row = cur.fetchone()
        conn.commit()
    if row is None:
        return jsonify({"error": "truck not found"}), 404
    return jsonify(dict(row))


@app.route("/api/trucks/<int:truck_id>", methods=["DELETE"])
def delete_truck(truck_id):
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("DELETE FROM food_trucks WHERE id = %s;", (truck_id,))
            deleted = cur.rowcount
        conn.commit()
    if deleted == 0:
        return jsonify({"error": "truck not found"}), 404
    return jsonify({"deleted": truck_id})


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
