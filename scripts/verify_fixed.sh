#!/usr/bin/env bash
set -euo pipefail

echo "=== [1] WAF経由(:18080)で正常な検索 -> マスキング済みデータ1件のみ返る ==="
curl -sS -w "\nHTTP_STATUS:%{http_code}\n" -G "http://127.0.0.1:18080/api/v1/vendor/lookup" \
  --data-urlencode "account_code=101-000001"
echo ""

echo "=== [2] WAF経由(:18080)でSQLインジェクション送信 -> 403で遮断される ==="
curl -sS -w "\nHTTP_STATUS:%{http_code}\n" -G "http://127.0.0.1:18080/api/v1/vendor/lookup" \
  --data-urlencode "account_code=101-000001' OR '1'='1' -- "
echo ""

echo "=== [3] 直通ポート(:18081)へのアクセス試行 -> ポート未公開のため接続拒否 ==="
if curl -sS --connect-timeout 2 "http://127.0.0.1:18081/api/v1/vendor/lookup?account_code=101-000001"; then
  echo "UNEXPECTED_OPEN"
else
  echo "EXPECTED_CONNECTION_REFUSED"
fi
echo ""

echo "=== [4] コンテナ内部から直接アプリ(:8000)へSQLi送信 -> 入力検証で422拒否 ==="
docker compose exec -T api python3 - <<'PY'
import urllib.request, urllib.parse, urllib.error

q = urllib.parse.urlencode({"account_code": "101-000001' OR '1'='1' -- "})
url = f"http://127.0.0.1:8000/api/v1/vendor/lookup?{q}"
try:
    with urllib.request.urlopen(url, timeout=5) as r:
        print("HTTP_STATUS:", r.status)
        print(r.read().decode())
except urllib.error.HTTPError as e:
    print("HTTP_STATUS:", e.code)
    print(e.read().decode())
PY
echo ""

echo "=== [5] 参考：プレースホルダ(%s)単体と最小権限ロール(api_readonly)の確認 ==="
docker compose exec -T api python3 - <<'PY'
import os, psycopg
dsn = os.environ["DATABASE_URL"]
payload = "101-000001' OR '1'='1' -- "
with psycopg.connect(dsn) as conn:
    with conn.cursor() as cur:
        cur.execute(
            "SELECT account_code, login_id, full_name FROM stg_customers WHERE account_code = %s",
            (payload,),
        )
        rows = cur.fetchall()
        print("PLACEHOLDER_ROW_COUNT:", len(rows))
        try:
            cur.execute("SELECT meta_key, meta_value FROM stg_internal_meta")
        except Exception as exc:
            print("OTHER_TABLE_DENIED:", str(exc).splitlines()[0])
PY
