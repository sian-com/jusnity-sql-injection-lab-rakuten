import logging
import os
import re
from fastapi import FastAPI, HTTPException, Query
from fastapi.responses import JSONResponse
import psycopg

logger = logging.getLogger("stg_vendor_api")

app = FastAPI(title="STG Vendor API (Fixed Lab)")

DB_DSN = os.environ.get(
    "DATABASE_URL",
    "postgresql://api_readonly:api_readonly_pass@db:5432/stg_verify",
)

ACCOUNT_CODE_RE = re.compile(r"^[0-9]{3}-[0-9]{6}$")


@app.get("/health")
def health():
    return {"status": "ok", "mode": "fixed"}


@app.get("/ready")
def ready():
    try:
        with psycopg.connect(DB_DSN) as conn:
            with conn.cursor() as cur:
                cur.execute("SELECT 1 FROM stg_customers LIMIT 1")
                cur.fetchone()
        return {"status": "ready", "mode": "fixed"}
    except Exception:
        logger.exception("readiness check failed")
        return JSONResponse(status_code=503, content={"status": "not_ready"})


@app.get("/api/v1/vendor/lookup")
def lookup_customer(account_code: str = Query(..., description="部店・お客様コード（例: 101-000001）")):
    """
    修正版の実装（SQLインジェクション演習の範囲に限定した解答例）：
    1) 入力値の長さ・形式をホワイトリスト（正規表現）で検証する
    2) プレースホルダ（バインド変数 %s）でSQLを実行する
    3) 予期しない例外時はサーバーログにだけ記録し、内部SQL情報を返さない
    """
    if len(account_code) > 16 or not ACCOUNT_CODE_RE.fullmatch(account_code):
        raise HTTPException(
            status_code=422,
            detail="account_code の形式が不正です（例: 101-000001）",
        )

    sql = (
        "SELECT account_code, login_id, full_name, email, asset_summary "
        "FROM stg_customers WHERE account_code = %s"
    )
    try:
        with psycopg.connect(DB_DSN) as conn:
            with conn.cursor() as cur:
                cur.execute(sql, (account_code,))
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
    except Exception:
        logger.exception("vendor lookup failed")
        return JSONResponse(
            status_code=500,
            content={"error": "internal_error", "message": "処理中にエラーが発生しました"},
        )
