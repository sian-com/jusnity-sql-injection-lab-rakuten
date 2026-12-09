-- 修正構成DB初期化スクリプト（ローカル学習用の固定認証情報のみ使用・本番流用禁止）
-- マスキング済みテストデータのみを配置し、PUBLIC 権限整理と最小権限ロールを設定する

CREATE ROLE api_readonly WITH LOGIN PASSWORD 'api_readonly_pass'
    NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT NOREPLICATION NOBYPASSRLS;

CREATE TABLE stg_customers (
    id SERIAL PRIMARY KEY,
    account_code VARCHAR(16) NOT NULL,
    login_id VARCHAR(32) NOT NULL,
    full_name VARCHAR(64) NOT NULL,
    email VARCHAR(128) NOT NULL,
    asset_summary VARCHAR(64) NOT NULL
);

CREATE TABLE stg_internal_meta (
    meta_key VARCHAR(64) PRIMARY KEY,
    meta_value TEXT NOT NULL
);

-- マスキング済みのダミーデータのみを保存
INSERT INTO stg_customers (account_code, login_id, full_name, email, asset_summary) VALUES
('101-000001', 'masked_id_01', 'テスト顧客01', 'masked01@example.invalid', '残高帯A'),
('101-000002', 'masked_id_02', 'テスト顧客02', 'masked02@example.invalid', '残高帯B'),
('101-000003', 'masked_id_03', 'テスト顧客03', 'masked03@example.invalid', '残高帯C');

INSERT INTO stg_internal_meta (meta_key, meta_value) VALUES
('env_notice', 'マスキング済みSTG環境'),
('internal_api_note', 'DUMMY_PROTECTED_VALUE');

-- PUBLIC の既定権限を外したうえで、api_readonly に必要最小限の権限だけを付与する
REVOKE ALL ON DATABASE stg_verify FROM PUBLIC;
GRANT CONNECT ON DATABASE stg_verify TO api_readonly;

REVOKE ALL ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO api_readonly;

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC;

-- stg_customers の検索応答に必要な5列のみ SELECT 許可（書き込み・シーケンス・別テーブル参照は不可）
GRANT SELECT (account_code, login_id, full_name, email, asset_summary)
    ON stg_customers TO api_readonly;
