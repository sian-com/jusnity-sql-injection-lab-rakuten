# jusnity-sql-injection-lab-rakuten（解答：`solution` ブランチ）

このブランチは、`main` ブランチの脆弱構成に対してコード・構成・運用の3層（4観点）を修正した解答例です。演習問題本体は `main` ブランチにあります。

解説記事：[SQLインジェクションとは｜楽天証券とアララメッセージの公式発表から追う原因・時系列・対策（Jusnity）](https://jusnity.shian.space/blog/sql-injection/)

## `main` からの主な変更点

1. **コード層（`app/main.py`）**：
   - `account_code` を正規表現 `^[0-9]{3}-[0-9]{6}$` で検証し、不正値は `422` で拒否
   - SQL 組み立てをプレースホルダ `%s`（バインド変数）へ変更
   - DB エラー内容を外部レスポンスへ返さない汎用エラーハンドリングに変更
2. **構成層・WAF迂回防止（`docker-compose.yml`）**：
   - ホスト側への直通ポート `:18081` の公開を削除し、WAF（`:18080`）経由のみに制限
3. **構成層・DB最小権限（`db/init.sql`）**：
   - 過大な `stg_app` ロールを廃止し、`stg_customers` の指定列の `SELECT` だけを許可する `api_readonly` に変更（`stg_internal_meta` や書き込み権限を禁止）
4. **運用層・マスキング（`db/init.sql`）**：
   - 未マスク相当の顧客データをマスキング済みダミーデータ（`テスト顧客01` 等）に差し替え

## 検証手順

```bash
docker compose up -d --build
./scripts/verify_fixed.sh
docker compose down -v
```

`main` ブランチに戻る場合：

```bash
git checkout main
```
