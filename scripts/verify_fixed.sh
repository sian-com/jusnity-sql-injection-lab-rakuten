#!/usr/bin/env bash
set -euo pipefail

WAF_PORT="${LAB_WAF_PORT:-18080}"
DIRECT_PORT="${LAB_DIRECT_PORT:-18081}"
TMP_BODY="$(mktemp)"
trap 'rm -f "$TMP_BODY"' EXIT

echo "=== [0] Readiness check (http://127.0.0.1:${WAF_PORT}/ready) ==="
READY_OK=0
for i in $(seq 1 20); do
  CODE="$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${WAF_PORT}/ready" || true)"
  if [ "$CODE" = "200" ]; then
    READY_OK=1
    break
  fi
  sleep 1
done
if [ "$READY_OK" != "1" ]; then
  echo "ERROR: API/DB readiness check failed on port ${WAF_PORT}" >&2
  exit 1
fi
echo "READY: HTTP 200"
echo ""

echo "=== [1] WAF経由(:${WAF_PORT})で正常な検索 -> マスキング済みデータ1件のみ返る ==="
CODE="$(curl -sS -o "$TMP_BODY" -w '%{http_code}' -G "http://127.0.0.1:${WAF_PORT}/api/v1/vendor/lookup" --data-urlencode "account_code=101-000001")"
cat "$TMP_BODY"; echo ""
echo "HTTP_STATUS:${CODE}"
[ "$CODE" = "200" ] || { echo "FAIL [1]: expected 200, got ${CODE}" >&2; exit 1; }
python3 - "$TMP_BODY" <<'PY'
import json, sys
raw = open(sys.argv[1], encoding="utf-8").read()
assert "山田" not in raw and "taro.yamada" not in raw, f"unmasked data leaked: {raw}"
d = json.loads(raw)
assert d["count"] == 1 and d["items"][0]["full_name"] == "テスト顧客01", d
PY
echo ""

echo "=== [2] WAF経由(:${WAF_PORT})でSQLインジェクション送信 -> 403で遮断される ==="
CODE="$(curl -sS -o "$TMP_BODY" -w '%{http_code}' -G "http://127.0.0.1:${WAF_PORT}/api/v1/vendor/lookup" --data-urlencode "account_code=101-000001' OR '1'='1' -- ")"
cat "$TMP_BODY"; echo ""
echo "HTTP_STATUS:${CODE}"
[ "$CODE" = "403" ] || { echo "FAIL [2]: expected 403, got ${CODE}" >&2; exit 1; }
python3 - "$TMP_BODY" <<'PY'
import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
assert d.get("error") == "blocked_by_waf", d
PY
echo ""

echo "=== [3] 直通ポート(:${DIRECT_PORT})への公開がないことの確認（接続拒否＝終了コード7） ==="
API_CID="$(docker compose ps -q api)"
PORT_BIND="$(docker inspect "$API_CID" --format '{{json (index .NetworkSettings.Ports "8000/tcp")}}')"
echo "API_PORT_8000_BINDING:${PORT_BIND}"
if [ "$PORT_BIND" != "null" ] && [ -n "$PORT_BIND" ]; then
  echo "FAIL [3]: api:8000 is unexpectedly published on host: ${PORT_BIND}" >&2
  exit 1
fi
set +e
curl -sS --connect-timeout 2 "http://127.0.0.1:${DIRECT_PORT}/api/v1/vendor/lookup?account_code=101-000001" >/dev/null 2>&1
RC=$?
set -e
echo "CURL_EXIT_CODE:${RC}"
if [ "$RC" -ne 7 ]; then
  echo "FAIL [3]: expected curl exit 7 (Connection refused), got ${RC}" >&2
  exit 1
fi
echo "EXPECTED_CONNECTION_REFUSED"
echo ""

echo "=== [4] コンテナ内部から直接アプリ(:8000)へSQLi送信 -> 入力検証で422拒否 ==="
docker compose exec -T api python3 - <<'PY'
import json, urllib.request, urllib.parse, urllib.error

q = urllib.parse.urlencode({"account_code": "101-000001' OR '1'='1' -- "})
url = f"http://127.0.0.1:8000/api/v1/vendor/lookup?{q}"
try:
    with urllib.request.urlopen(url, timeout=5) as r:
        raise AssertionError(f"expected 422, got {r.status}")
except urllib.error.HTTPError as e:
    body = e.read().decode("utf-8")
    print("HTTP_STATUS:", e.code)
    print(body)
    assert e.code == 422, f"expected 422, got {e.code}"
    data = json.loads(body)
    assert "detail" in data, data
PY
echo ""

echo "=== [5] プレースホルダ(%s)単体と最小権限ロール(api_readonly)のSQLSTATE検証 ==="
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
        assert len(rows) == 0, rows

        for sql in [
            "SELECT meta_key, meta_value FROM stg_internal_meta",
            "INSERT INTO stg_customers (account_code, login_id, full_name, email, asset_summary) VALUES ('999-999999','x','x','x','x')",
            "DELETE FROM stg_customers",
        ]:
            try:
                cur.execute(sql)
                raise AssertionError(f"unexpected permission allow for: {sql}")
            except psycopg.errors.InsufficientPrivilege as exc:
                conn.rollback()
                print("DENIED_42501:", exc.sqlstate, "=>", str(exc).splitlines()[0])
                assert exc.sqlstate == "42501", exc.sqlstate
PY
echo ""

echo "=== [6] DB接続ロールの属性確認（非スーパーユーザー / current_user=api_readonly） ==="
docker compose exec -T api python3 - <<'PY'
import os, psycopg
dsn = os.environ["DATABASE_URL"]
with psycopg.connect(dsn) as conn:
    with conn.cursor() as cur:
        cur.execute("SELECT current_user, usesuper FROM pg_user WHERE usename = current_user")
        user, is_super = cur.fetchone()
        print(f"DB_USER={user}, IS_SUPERUSER={is_super}")
        assert user == "api_readonly" and is_super is False, (user, is_super)
PY
echo ""

echo "ALL FIXED VERIFICATION CHECKS PASSED"
