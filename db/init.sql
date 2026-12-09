-- 修正構成DB初期化スクリプト
-- マスキング済みテストデータのみを配置し、アプリ接続ユーザーには最小権限だけを付与する

CREATE ROLE api_readonly WITH LOGIN PASSWORD 'api_readonly_pass';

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

-- 最小権限：参照APIに必要な stg_customers の SELECT のみ許可し、別テーブルや更新は禁止
GRANT SELECT (account_code, login_id, full_name, email, asset_summary) ON stg_customers TO api_readonly;
