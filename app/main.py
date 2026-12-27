"""A deliberately tiny API. The pipeline around it is the real project."""
import os

from flask import Flask, jsonify

app = Flask(__name__)


@app.get("/health")
def health():
    """Used by Docker, the deployment and monitoring to ask: are you alive?"""
    return jsonify(status="ok")


@app.get("/version")
def version():
    """Shows which Git commit is running, so you can prove a deploy worked."""
    return jsonify(version=os.environ.get("APP_VERSION", "dev"))


@app.after_request
def security_headers(response):
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["Content-Security-Policy"] = "default-src 'none'"
    response.headers["Cache-Control"] = "no-store"
    return response
