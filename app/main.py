import os
from fastapi import FastAPI, Query
from fastapi.responses import JSONResponse
import psycopg

app = FastAPI(title="STG Vendor API (Vulnerable Lab)")

DB_DSN = os.environ.get(
    "DATABASE_URL",
    "postgresql://stg_app:stg_app_insecure_pass@db:5432/stg_verify",
)


@app.get("/health")
def health():
    return {"status": "ok", "mode": "vulnerable"}


@app.get("/ready")
def ready():
    try:
        with psycopg.connect(DB_DSN) as conn:
            with conn.cursor() as cur:
                cur.execute("SELECT 1 FROM stg_customers LIMIT 1")
                cur.fetchone()
        return {"status": "ready", "mode": "vulnerable"}
    except Exception:
        return JSONResponse(status_code=503, content={"status": "not_ready"})


@app.get("/api/v1/vendor/lookup")
def lookup_customer(account_code: str = Query(..., description="部店・お客様コード")):
    """
    外部業者提供APIの脆弱な実装を再現したサンプル。
    1) 入力値を文字列結合してSQL文を組み立てている（SQLインジェクション）
    2) DBエラー詳細をレスポンスにそのまま返している
    """
    sql = (
        "SELECT account_code, login_id, full_name, email, asset_summary "
        f"FROM stg_customers WHERE account_code = '{account_code}'"
    )
    try:
        with psycopg.connect(DB_DSN) as conn:
            with conn.cursor() as cur:
                cur.execute(sql)
                rows = cur.fetchall()
        items = [
            {
                "account_code": r[0],
                "login_id": r[1],
                "full_name": r[2],
                "email": r[3],
                "asset_summary": r[4],
            }
            for r in rows
        ]
        return {"count": len(items), "items": items}
    except Exception as exc:
        # アンチパターン：エラーメッセージとSQL文の情報を外部に返す
        return JSONResponse(
            status_code=500,
            content={"error": "sql_error", "detail": str(exc)},
        )
