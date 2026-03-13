from flask import Flask, request, jsonify

app = Flask(__name__)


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


@app.route("/health", methods=["GET"])
def health():
    """ALB/K8s probes — return 200 JSON."""
    return jsonify({"status": "ok"}), 200


@app.route("/", methods=["GET"])
def show_ip():
    client_ip = get_client_ip()
    # Simple HTML response; also include JSON variant for programmatic use
    if request.accept_mimetypes.best == "application/json":
        return jsonify({"ip": client_ip})

    return (
        f"""
        <html>
            <head>
                <title>Your IP ver1.0</title>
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
                        text-align: center;
                        border: 1px solid #1f2937;
                    }}
                    h1 {{
                        margin-bottom: 0.75rem;
                        font-size: 1.75rem;
                    }}
                    .ip {{
                        font-family: "SF Mono", Menlo, Monaco, Consolas, "Liberation Mono", "Courier New", monospace;
                        font-size: 1.5rem;
                        padding: 0.5rem 1rem;
                        border-radius: 0.5rem;
                        background: #0b1120;
                        border: 1px solid #1d283a;
                        display: inline-block;
                        margin-top: 0.5rem;
                    }}
                    .hint {{
                        margin-top: 1rem;
                        font-size: 0.85rem;
                        color: #9ca3af;
                    }}
                </style>
            </head>
            <body>
                <div class="card">
                    <h1>Your public IP address is</h1>
                    <div class="ip">{client_ip}</div>
                    <div class="hint">Send <code>Accept: application/json</code> header for JSON output.</div>
                </div>
            </body>
        </html>
        """,
        200,
        {"Content-Type": "text/html; charset=utf-8"},
    )


if __name__ == "__main__":
    # For local development. In Docker we'll use gunicorn.
    app.run(host="0.0.0.0", port=5000, debug=True)

