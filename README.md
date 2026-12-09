# jusnity-sql-injection-lab-rakuten（解答：`solution` ブランチ）

このブランチは、`main` ブランチの脆弱構成に対してコード・構成・運用の観点を修正した**非公式の架空データ教材（解答例）**です。演習問題本体は `main` ブランチにあります。

解説記事：[SQLインジェクションとは｜楽天証券約441万件・アララ82,035,384件の原因と対策（Jusnity）](https://jusnity.shian.space/blog/sql-injection-lab-rakuten/)

> **重要な注意・利用境界（必ず確認してください）**
>
> - 本教材は株式会社志庵（Jusnity）が作成した**非公式の架空データ教材**であり、楽天証券株式会社と提携・認定・公式の関係にはありません。
> - 実運用システムや他者管理の環境へ流用・実行しないでください。認証情報は教材専用の固定値であり、実データや実認証情報を入れないでください。
> - 本ブランチのコードは**SQLインジェクション・WAF直通経路の停止・DB最小権限・マスキング**に焦点を当てた教材です。実環境ではさらに**認証・レコード単位の認可（IDOR対策）・監査ログ・レート制限**などが別途必要です。
> - `waf/nginx.conf` は典型ペイロード用の簡易フィルタであり、一般的な WAF や SQL インジェクション対策の代替にはなりません。
> - **Docker Engine 28.0.0 以降**推奨（28.0.0 未満では localhost バインドの扱いについて Docker 公式の注意があります）。

## `main` からの主な変更点

1. **コード層（`app/main.py`）**：
   - `account_code` の長さ（16文字以内）と ASCII 数字形式 `^[0-9]{3}-[0-9]{6}$` を検証し、不正値は `422` で拒否
   - SQL 組み立てをプレースホルダ `%s`（バインド変数）へ変更
   - 例外時はサーバー側ログ（`logger.exception`）にだけ記録し、HTTP 応答には汎用 `500` を返す
   - `GET /ready` による DB 接続確認を追加
2. **構成層・ポート非公開とネットワーク分離（`docker-compose.yml`）**：
   - ホスト側への `:18081` 直通公開を削除し、`frontend`（WAF ↔ API）と `backend`（API ↔ DB、`internal: true`）にネットワークを分離（※同一ホスト上の管理者操作までは防ぎません）
   - `app/Dockerfile` に非 root ユーザー `appuser` を追加
3. **構成層・DB最小権限（`db/init.sql`）**：
   - 過大な `stg_app` ロールを廃止し、`PUBLIC` の既定権限を剥奪したうえで `stg_customers` の指定5列の `SELECT` だけを許可する非スーパーユーザー `api_readonly` に変更
4. **運用層・マスキング（`db/init.sql`）**：
   - 未マスク相当の顧客データをマスキング済みダミーデータ（`テスト顧客01` 等）に差し替え

## 必要環境・ブランチ切り替え時の注意

- OS：macOS / Linux（Windows は WSL または Git Bash）
- 通信範囲：検証リクエストは `127.0.0.1` のみ（初回ビルド時はイメージ取得と `pip install` のため外部通信が必要）
- ポート競合時：`LAB_WAF_PORT=28080` のように環境変数で変更可能（スクリプト側にも同じ環境変数を渡してください）
- **重要（DB再初期化）**：PostgreSQL は空のボリュームでのみ `db/init.sql` を実行します。`main` から切り替えた後や再検証時は必ず対象プロジェクトのコンテナとボリュームを削除してください（`down -v` はこのプロジェクトのボリュームのみを削除します）。

## 検証手順

```bash
docker compose down -v
docker compose up -d --build
./scripts/verify_fixed.sh
docker compose down -v
```

`verify_fixed.sh` は `/ready` を最大20秒待ったあと、6項目すべてを厳密にアサーションし、1件でも失敗すると終了コード 1 で停止します。起動に問題がある場合は `docker compose logs` を確認してください。

`main` ブランチに戻る場合：

```bash
git checkout main
```
