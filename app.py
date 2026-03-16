import os
from flask import Flask, request, jsonify

app = Flask(__name__)

# Optional backend config (set in EKS via env/ConfigMap/Secret)
DATABASE_URL = os.environ.get("DATABASE_URL", "").strip()  # e.g. postgresql://user:pass@host:5432/dbname
S3_BUCKET = os.environ.get("S3_BUCKET", "").strip()        # e.g. my-bucket (for connection test)
AWS_REGION = os.environ.get("AWS_REGION", "eu-west-2")


def get_client_ip() -> str:
    """
    Determine the originating client IP address, taking into account
    common proxy headers such as X-Forwarded-For.
    """
    # X-Forwarded-For may contain multiple IPs: "client, proxy1, proxy2"
    x_forwarded_for = request.headers.get("X-Forwarded-For", "")
    if x_forwarded_for:
        # Take the first IP in the list, stripping whitespace
        ip = x_forwarded_for.split(",")[0].strip()
        if ip:
            return ip

    # Fall back to the direct remote address
    return request.remote_addr or "Unknown"


def _check_database(url_override: str | None = None) -> dict:
    """Test backend DB connection. Uses url_override if provided, else env DATABASE_URL."""
    url = (url_override or DATABASE_URL or "").strip()
    if not url:
        return {"status": "not_configured", "message": "DATABASE_URL not set and no URL provided"}
    try:
        import psycopg2
        # Strip schema for psycopg2 (postgresql://...)
        conn = psycopg2.connect(url, connect_timeout=3)
        conn.close()
        return {"status": "ok", "message": "connected"}
    except ImportError:
        return {"status": "error", "message": "psycopg2 not installed"}
    except Exception as e:
        return {"status": "error", "message": str(e)}


def _check_s3(bucket_override: str | None = None) -> dict:
    """Test S3 access. Uses bucket_override if provided, else env S3_BUCKET. Uses IRSA/default creds."""
    bucket = (bucket_override or S3_BUCKET or "").strip()
    if not bucket:
        return {"status": "not_configured", "message": "S3_BUCKET not set and no bucket provided"}
    try:
        import boto3
        client = boto3.client("s3", region_name=AWS_REGION)
        client.head_bucket(Bucket=bucket)
        return {"status": "ok", "message": "accessible", "bucket": bucket}
    except ImportError:
        return {"status": "error", "message": "boto3 not installed"}
    except Exception as e:
        return {"status": "error", "message": str(e)}


@app.route("/health", methods=["GET"])
def health():
    """ALB/K8s probes — return 200 JSON."""
    return jsonify({"status": "ok"}), 200


@app.route("/status", methods=["GET"])
def backend_status():
    """
    Test backend database and S3 connectivity. Use for debugging EKS pod → RDS/S3.
    Set DATABASE_URL and/or S3_BUCKET (and AWS_REGION) via env to enable checks.
    """
    database = _check_database()
    s3 = _check_s3()
    return jsonify({
        "app": "ip-viewer",
        "database": database,
        "s3": s3,
    }), 200


@app.route("/", methods=["GET", "POST"])
def show_ip():
    client_ip = get_client_ip()

    # JSON variant for programmatic use
    if request.method == "GET" and request.accept_mimetypes.best == "application/json":
        return jsonify({"ip": client_ip})

    # Handle form submission for DB/S3 tests
    db_url_input = ""
    s3_bucket_input = ""
    db_result = None
    s3_result = None

    if request.method == "POST":
        db_url_input = request.form.get("db_url", "").strip()
        s3_bucket_input = request.form.get("s3_bucket", "").strip()
        db_result = _check_database(db_url_input or None)
        s3_result = _check_s3(s3_bucket_input or None)

    # Fall back to env defaults for placeholders
    db_placeholder = db_url_input or DATABASE_URL or "mysql://user:pass@host:3306/dbname"
    s3_placeholder = s3_bucket_input or S3_BUCKET or "my-test-bucket"

    def _fmt_status(res: dict | None) -> str:
        if not res:
            return "Not checked yet"
        status = res.get("status", "unknown")
        msg = res.get("message", "")
        extra = ""
        if res is s3_result and res.get("bucket"):
            extra = f" (bucket: {res['bucket']})"
        return f"{status}: {msg}{extra}"

    html = f"""
        <html>
            <head>
                <title>IP + Backend status ver1.6</title>
                <style>
                    body {{
                        font-family: Arial, sans-serif;
                        display: flex;
                        align-items: center;
                        justify-content: center;
                        height: 100vh;
                        margin: 0;
                        background: #0f172a;
                        color: #e5e7eb;
                    }}
                    .card {{
                        background: #020617;
                        padding: 2rem 3rem;
                        border-radius: 0.75rem;
                        box-shadow: 0 20px 40px rgba(0, 0, 0, 0.6);
                        border: 1px solid #1f2937;
                        max-width: 720px;
                        width: 100%;
                    }}
                    h1 {{
                        margin-bottom: 0.5rem;
                        font-size: 1.6rem;
                    }}
                    .ip {{
                        font-family: "SF Mono", Menlo, Monaco, Consolas, "Liberation Mono", "Courier New", monospace;
                        font-size: 1.3rem;
                        padding: 0.4rem 0.8rem;
                        border-radius: 0.5rem;
                        background: #0b1120;
                        border: 1px solid #1d283a;
                        display: inline-block;
                        margin-top: 0.25rem;
                    }}
                    .section-title {{
                        margin-top: 1.5rem;
                        margin-bottom: 0.5rem;
                        font-size: 1.1rem;
                        font-weight: 600;
                    }}
                    form {{
                        margin-top: 0.5rem;
                        display: grid;
                        gap: 0.75rem;
                    }}
                    label {{
                        display: block;
                        font-size: 0.9rem;
                        margin-bottom: 0.25rem;
                    }}
                    input[type="text"] {{
                        width: 100%;
                        padding: 0.5rem 0.6rem;
                        border-radius: 0.375rem;
                        border: 1px solid #1f2937;
                        background: #020617;
                        color: #e5e7eb;
                    }}
                    .status {{
                        font-size: 0.85rem;
                        margin-top: 0.25rem;
                        color: #9ca3af;
                    }}
                    .status span.ok {{ color: #22c55e; }}
                    .status span.error {{ color: #f97316; }}
                    .status span.not_configured {{ color: #9ca3af; }}
                    button {{
                        margin-top: 0.75rem;
                        padding: 0.5rem 1.25rem;
                        border-radius: 0.5rem;
                        border: none;
                        background: #2563eb;
                        color: white;
                        font-weight: 600;
                        cursor: pointer;
                    }}
                    button:hover {{
                        background: #1d4ed8;
                    }}
                    .hint {{
                        margin-top: 0.75rem;
                        font-size: 0.8rem;
                        color: #9ca3af;
                    }}
                </style>
            </head>
            <body>
                <div class="card">
                    <h1>Client IP address v1.8</h1>
                    <div class="ip">{client_ip}</div>
                    <div class="section-title">Backend connection test</div>
                    <form method="post">
                        <div>
                            <label for="db_url">Database URL (optional)</label>
                            <input type="text" id="db_url" name="db_url" value="{db_url_input}" placeholder="{db_placeholder}">
                            <div class="status">
                                DB status:
                                <span class="{(db_result or {}).get('status', 'not_checked')}">
                                    {_fmt_status(db_result)}
                                </span>
                            </div>
                        </div>
                        <div>
                            <label for="s3_bucket">S3 bucket name (optional)</label>
                            <input type="text" id="s3_bucket" name="s3_bucket" value="{s3_bucket_input}" placeholder="{s3_placeholder}">
                            <div class="status">
                                S3 status:
                                <span class="{(s3_result or {}).get('status', 'not_checked')}">
                                    {_fmt_status(s3_result)}
                                </span>
                            </div>
                        </div>
                        <button type="submit">Run checks</button>
                    </form>
                    <div class="hint">
                        Leave fields empty to use pod env vars (DATABASE_URL / S3_BUCKET), or enter values to test manually.
                    </div>
                </div>
            </body>
        </html>
    """

    return html, 200, {"Content-Type": "text/html; charset=utf-8"}


if __name__ == "__main__":
    # For local development. In Docker we'll use gunicorn.
    app.run(host="0.0.0.0", port=5000, debug=True)

