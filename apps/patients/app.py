import os, random, socket
from flask import Flask, jsonify, request, abort

SERVICE = os.getenv("SERVICE_NAME", "patients")
VERSION = os.getenv("APP_VERSION", "v1")
ERROR_RATE = float(os.getenv("ERROR_RATE", "0"))

# Synthetic (fake) data only - no real patient information
DATA = {
    "patients": [
        {"id": 1, "name": "Jane Doe (synthetic)", "dob": "1985-04-12"},
        {"id": 2, "name": "John Smith (synthetic)", "dob": "1979-09-30"},
    ],
    "appointments": [
        {"id": 101, "patient_id": 1, "date": "2026-12-15", "doctor": "Dr. Lee"},
        {"id": 102, "patient_id": 2, "date": "2026-12-18", "doctor": "Dr. Patel"},
    ],
    "billing": [
        {"invoice": "INV-5001", "patient_id": 1, "amount_usd": 120.00, "status": "paid"},
        {"invoice": "INV-5002", "patient_id": 2, "amount_usd": 85.50, "status": "due"},
    ],
}

app = Flask(__name__)

@app.before_request
def fault_injection():
    # Used in the auto-rollback demo: a "bad release" sets ERROR_RATE > 0
    if request.path.startswith("/api") and random.random() < ERROR_RATE:

        abort(500)

@app.get("/")
def info():
    return jsonify(service=SERVICE, version=VERSION, pod=socket.gethostname())

@app.get("/healthz")
def health():
    return jsonify(status="ok")

@app.get(f"/api/{SERVICE}")
def items():
    return jsonify(service=SERVICE, version=VERSION, items=DATA.get(SERVICE, []))
