import os, random, socket, json, time
from flask import Flask, jsonify, request, abort

SERVICE = os.getenv("SERVICE_NAME", "patients")
VERSION = os.getenv("APP_VERSION", "v2")
ERROR_RATE = float(os.getenv("ERROR_RATE", "0"))
DB_INSTANCE_ID = os.getenv("DB_INSTANCE_ID")  # e.g. proj2-db -> use RDS + Secrets Manager
DOCS_BUCKET = os.getenv("DOCS_BUCKET")        # e.g. proj2-patient-docs-<account>
REGION = os.getenv("AWS_REGION", "us-east-1")

# Synthetic (fake) data only - no real patient information
SEED = [
    {"name": "Jane Doe (synthetic)", "dob": "1985-04-12"},
    {"name": "John Smith (synthetic)", "dob": "1979-09-30"},
    {"name": "Amina Yusuf (synthetic)", "dob": "1992-01-23"},
]

app = Flask(__name__)
_cache = {"conninfo": None, "ready": False}


def db_conninfo():
    """Find the DB endpoint + password at runtime: RDS -> Secrets Manager (no passwords in code/Git)."""
    if _cache["conninfo"] is None:
        import boto3
        rds = boto3.client("rds", region_name=REGION)
        inst = rds.describe_db_instances(DBInstanceIdentifier=DB_INSTANCE_ID)["DBInstances"][0]
        sm = boto3.client("secretsmanager", region_name=REGION)
        secret = json.loads(sm.get_secret_value(SecretId=inst["MasterUserSecret"]["SecretArn"])["SecretString"])

        _cache["conninfo"] = dict(
            host=inst["Endpoint"]["Address"], port=inst["Endpoint"]["Port"],
            dbname=inst.get("DBName", "healthcare"), user=secret["username"],
            password=secret["password"], sslmode="require", connect_timeout=5,
        )
    return _cache["conninfo"]


def db_run(sql, params=None, fetch=True):
    import psycopg
    with psycopg.connect(**db_conninfo()) as conn:
        with conn.cursor() as cur:
            cur.execute(sql, params)
            return cur.fetchall() if fetch else None


def ensure_db():
    if _cache["ready"]:
        return
    db_run("CREATE TABLE IF NOT EXISTS patients ("
           "id SERIAL PRIMARY KEY, name TEXT UNIQUE NOT NULL, dob DATE NOT NULL)", fetch=False)
    for p in SEED:
        db_run("INSERT INTO patients (name, dob) VALUES (%s, %s) ON CONFLICT (name) DO NOTHING",
               (p["name"], p["dob"]), fetch=False)
    _cache["ready"] = True


@app.before_request
def fault_injection():
    # Used in the auto-rollback demo: a "bad release" sets ERROR_RATE > 0
    if request.path.startswith("/api") and random.random() < ERROR_RATE:
        abort(500)



@app.get("/")
def info():
    return jsonify(service=SERVICE, version=VERSION, pod=socket.gethostname(),
                   data_source="rds" if DB_INSTANCE_ID else "memory",
                   docs_bucket=DOCS_BUCKET or "not-configured")


@app.get("/healthz")
def health():
    # Liveness only - deliberately does NOT check the database
    return jsonify(status="ok")


@app.get("/api/patients")
def patients():
    if DB_INSTANCE_ID:
        ensure_db()
        rows = db_run("SELECT id, name, dob::text FROM patients ORDER BY id")
        items = [{"id": r[0], "name": r[1], "dob": r[2]} for r in rows]
        return jsonify(service=SERVICE, version=VERSION, source="rds", items=items)
    items = [dict(id=i + 1, **p) for i, p in enumerate(SEED)]
    return jsonify(service=SERVICE, version=VERSION, source="memory", items=items)


@app.get("/api/patients/docs")
def list_docs():
    if not DOCS_BUCKET:
        return jsonify(error="DOCS_BUCKET not configured"), 503
    import boto3
    s3 = boto3.client("s3", region_name=REGION)

    resp = s3.list_objects_v2(Bucket=DOCS_BUCKET, Prefix="docs/")
    return jsonify(bucket=DOCS_BUCKET, docs=[o["Key"] for o in resp.get("Contents", [])])


@app.post("/api/patients/docs")
def upload_doc():
    if not DOCS_BUCKET:
        return jsonify(error="DOCS_BUCKET not configured"), 503
    import boto3
    key = f"docs/visit-note-{int(time.time())}.txt"
    body = f"Synthetic visit note created by pod {socket.gethostname()} ({VERSION})\n"
    boto3.client("s3", region_name=REGION).put_object(Bucket=DOCS_BUCKET, Key=key, Body=body.encode())
    return jsonify(uploaded=key, bucket=DOCS_BUCKET), 201
