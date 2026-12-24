
import os
import time
import psycopg2

from flask import Flask, request, jsonify
from psycopg2.extras import RealDictCursor

app = Flask(__name__)

def get_db_connection():
    return psycopg2.connect(
        host=os.getenv("DB_HOST", "localhost"),
        database=os.getenv("DB_NAME", "myapp"),
        user=os.getenv("DB_USER", "admin"),
        password=os.getenv("DB_PASSWORD"),
        port=os.getenv("DB_PORT", "5432")
    )

def initialize_database():
    for attempt in range(30):
        try:
            conn = get_db_connection()
            cur = conn.cursor()

            cur.execute("""
                CREATE TABLE IF NOT EXISTS employees (
                    id SERIAL PRIMARY KEY,
                    name VARCHAR(100) NOT NULL,
                    email VARCHAR(150) UNIQUE NOT NULL,
                    department VARCHAR(100) NOT NULL
                )
            """)

            conn.commit()
            cur.close()
            conn.close()

            print("Database connected successfully!")
            return

        except psycopg2.OperationalError:
            print("Waiting for PostgreSQL...")
            time.sleep(2)

    raise RuntimeError("Could not connect to PostgreSQL")

@app.route("/api/health", methods=["GET"])
def health():
    return jsonify({"status": "Backend is running"})

@app.route("/api/employees", methods=["GET"])
def get_employees():
    conn = get_db_connection()
    cur = conn.cursor(cursor_factory=RealDictCursor)

    cur.execute("SELECT * FROM employees ORDER BY id")
    employees = cur.fetchall()

    cur.close()
    conn.close()

    return jsonify(employees)

@app.route("/api/employees", methods=["POST"])
def add_employee():
    data = request.get_json()

    try:
        conn = get_db_connection()
        cur = conn.cursor(cursor_factory=RealDictCursor)

        cur.execute("""
            INSERT INTO employees (name, email, department)
            VALUES (%s, %s, %s)
            RETURNING *
        """, (
            data["name"],
            data["email"],
            data["department"]
        ))

        employee = cur.fetchone()

        conn.commit()
        cur.close()
        conn.close()

        return jsonify(employee), 201

    except psycopg2.IntegrityError:
        conn.rollback()
        conn.close()
        return jsonify({"error": "Email already exists"}), 409

@app.route("/api/employees/<int:employee_id>", methods=["DELETE"])
def delete_employee(employee_id):
    conn = get_db_connection()
    cur = conn.cursor()

    cur.execute(
        "DELETE FROM employees WHERE id = %s",
        (employee_id,)
    )

    deleted = cur.rowcount

    conn.commit()
    cur.close()
    conn.close()

    if deleted == 0:
        return jsonify({"error": "Employee not found"}), 404

    return jsonify({"message": "Employee deleted successfully"})

if __name__ == "__main__":
    initialize_database()
    app.run(host="0.0.0.0", port=5000)

