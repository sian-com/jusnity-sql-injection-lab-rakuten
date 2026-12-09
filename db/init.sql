-- 学習・検証用の脆弱構成DB初期化スクリプト
-- すべて架空のサンプルデータ（実在の人物・口座とは無関係）

CREATE ROLE stg_app WITH LOGIN PASSWORD 'stg_app_insecure_pass';

CREATE TABLE stg_customers (
    id SERIAL PRIMARY KEY,
    account_code VARCHAR(16) NOT NULL,
    login_id VARCHAR(32) NOT NULL,
    full_name VARCHAR(64) NOT NULL,
    kana_name VARCHAR(64) NOT NULL,
    birth_date DATE NOT NULL,
    address TEXT NOT NULL,
    phone VARCHAR(20) NOT NULL,
    email VARCHAR(128) NOT NULL,
    workplace VARCHAR(64) NOT NULL,
    payout_account VARCHAR(64) NOT NULL,
    asset_summary VARCHAR(64) NOT NULL
);

CREATE TABLE stg_internal_meta (
    meta_key VARCHAR(64) PRIMARY KEY,
    meta_value TEXT NOT NULL
);

-- 無マスキング状態の本番相当データ配置を再現した架空サンプル（10件）
INSERT INTO stg_customers (
    account_code, login_id, full_name, kana_name, birth_date,
    address, phone, email, workplace, payout_account, asset_summary
) VALUES
('101-000001', 'demo_user_01', '山田 太郎', 'ヤマダ タロウ', '1984-04-12', '東京都サンプル区1-1-1', '090-0000-0001', 'taro.yamada@example.invalid', '株式会社サンプル商事', 'サンプル銀行 本店 普通 0000001', '国内株式: 1,200,000円'),
('101-000002', 'demo_user_02', '佐藤 花子', 'サトウ ハナコ', '1990-08-23', '大阪府テスト市2-2-2', '090-0000-0002', 'hanako.sato@example.invalid', 'テスト工業株式会社', 'ダミー銀行 梅田 普通 0000002', '投資信託: 850,000円'),
('101-000003', 'demo_user_03', '鈴木 一郎', 'スズキ イチロウ', '1978-11-05', '愛知県ダミー区3-3-3', '090-0000-0003', 'ichiro.suzuki@example.invalid', 'ダミー製作所', '架空銀行 名駅 普通 0000003', '米国株式: 2,400,000円'),
('101-000004', 'demo_user_04', '高橋 美咲', 'タカハシ ミサキ', '1995-02-19', '福岡県仮置区4-4-4', '090-0000-0004', 'misaki.takahashi@example.invalid', '仮置システムズ', '試験銀行 博多 普通 0000004', '預り金: 300,000円'),
('101-000005', 'demo_user_05', '田中 健太', 'タナカ ケンタ', '1987-06-30', '北海道見本市5-5-5', '090-0000-0005', 'kenta.tanaka@example.invalid', '見本物流株式会社', '演習銀行 札幌 普通 0000005', '国内株式: 540,000円'),
('101-000006', 'demo_user_06', '伊藤 裕子', 'イトウ ユウコ', '1982-09-14', '宮城県例題区6-6-6', '090-0000-0006', 'yuko.ito@example.invalid', '例題サービス', '例題銀行 仙台 普通 0000006', '投資信託: 1,920,000円'),
('101-000007', 'demo_user_07', '渡辺 誠', 'ワタナベ マコト', '1975-12-01', '広島県検証市7-7-7', '090-0000-0007', 'makoto.watanabe@example.invalid', '検証電機', '検証銀行 広島 普通 0000007', '債券: 3,100,000円'),
('101-000008', 'demo_user_08', '中村 彩', 'ナカムラ アヤ', '1992-03-27', '神奈川県模擬区8-8-8', '090-0000-0008', 'aya.nakamura@example.invalid', '模擬デザイン', '模擬銀行 横浜 普通 0000008', '米国株式: 760,000円'),
('101-000009', 'demo_user_09', '小林 翔', 'コバヤシ ショウ', '1989-07-08', '京都府教材区9-9-9', '090-0000-0009', 'sho.kobayashi@example.invalid', '教材テック', '教材銀行 京都 普通 0000009', '国内株式: 980,000円'),
('101-000010', 'demo_user_10', '加藤 直美', 'カトウ ナオミ', '1980-01-16', '埼玉県演習市10-10', '090-0000-0010', 'naomi.kato@example.invalid', '演習コーポレーション', '演習銀行 大宮 普通 0000010', '投資信託: 410,000円');

INSERT INTO stg_internal_meta (meta_key, meta_value) VALUES
('env_notice', 'STG検証DB：本来は異例申請とマスキングが必要'),
('internal_api_note', 'vendor_api_db_token=DUMMY_LAB_SECRET_ONLY_FOR_LOCAL_TEST');

-- 過大な権限を付与（他テーブルへのアクセスも許可されてしまう）
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO stg_app;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO stg_app;
