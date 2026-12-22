-- =====================================================================
-- 03_validate.sql  |  格納・変換結果の点検(結果表をキャプチャして報告書に使用)
-- =====================================================================
USE jepx;

-- 1. ステージングテーブル別の行数と期間
SELECT 'stg_jepx'    AS tbl, COUNT(*) AS n_rows, MIN(date) AS first_day, MAX(date) AS last_day FROM stg_jepx
UNION ALL SELECT 'stg_tepco',   COUNT(*), MIN(date), MAX(date) FROM stg_tepco
UNION ALL SELECT 'stg_weather', COUNT(*), MIN(DATE(obs_time)), MAX(DATE(obs_time)) FROM stg_weather
UNION ALL SELECT 'stg_holiday', COUNT(*), MIN(date), MAX(date) FROM stg_holiday
UNION ALL SELECT 'stg_occto',   COUNT(*), MIN(date), MAX(date) FROM stg_occto
UNION ALL SELECT 'stg_lng',     COUNT(*), MIN(ym),   MAX(ym)   FROM stg_lng
UNION ALL SELECT 'fact_30min',  COUNT(*), MIN(date), MAX(date) FROM fact_30min;

-- 2. 1日48コマになっていない日(東京電力 2026-11-13 の1行だけが出れば正常: ダウンロード当日のため部分データ)
SELECT 'jepx' AS src, date, COUNT(*) AS n FROM stg_jepx  GROUP BY date HAVING COUNT(*) <> 48
UNION ALL
SELECT 'tepco', date, COUNT(*) FROM stg_tepco GROUP BY date HAVING COUNT(*) <> 48
UNION ALL
SELECT 'occto(東京)', date, COUNT(*) FROM stg_occto WHERE area_name = '東京' GROUP BY date HAVING COUNT(*) <> 48;

-- 3. 最終テーブル: 行数 = 日数 × 48 になっているか(944日 × 48 = 45,312)
SELECT COUNT(*) AS n_rows, COUNT(DISTINCT date) AS n_days, COUNT(DISTINCT date) * 48 AS expected
FROM fact_30min;

-- 4. 主要列の欠損数(OCCTO は 2025-04 以前の1年分が空なのが正常: 17,520コマ)
SELECT SUM(y_price IS NULL)            AS null_y_price,
       SUM(y_spike_rel IS NULL)        AS null_y_spike,
       SUM(temp_c IS NULL)             AS null_temp,
       SUM(solar_rad_mj IS NULL)       AS null_solar_rad,
       SUM(price_tokyo_lag7d IS NULL)  AS null_price_lag7d,
       SUM(demand_mw_lag7d IS NULL)    AS null_demand_lag7d,
       SUM(lng_yen_per_t_m2 IS NULL)   AS null_lng_m2,
       SUM(occto_reserve_rate IS NULL) AS null_occto
FROM fact_30min;

-- 5. 分割別の行数と高騰率(学習 3.8% / 検証 6.1% / テスト 9.2% 付近なら正常)
SELECT split, COUNT(*) AS n_rows, ROUND(AVG(y_spike_rel) * 100, 1) AS spike_pct,
       ROUND(AVG(y_price), 2) AS avg_price
FROM fact_30min
GROUP BY split
ORDER BY MIN(date);

-- 6. 予備率の区間別平均価格(EDAプレビュー: 低いほど価格が高いはず)
SELECT CASE WHEN occto_reserve_rate <= 5  THEN '01) 5%以下'
            WHEN occto_reserve_rate <= 8  THEN '02) 5~8%'
            WHEN occto_reserve_rate <= 10 THEN '03) 8~10%'
            WHEN occto_reserve_rate <= 15 THEN '04) 10~15%'
            WHEN occto_reserve_rate <= 20 THEN '05) 15~20%'
            ELSE '06) 20%超' END AS reserve_band,
       COUNT(*) AS n_slots, ROUND(AVG(y_price), 2) AS avg_price
FROM fact_30min
WHERE occto_reserve_rate IS NOT NULL
GROUP BY reserve_band
ORDER BY reserve_band;

-- 7. 時刻合わせの点検: 日射量は正午ごろに最大になるはず
SELECT hour, ROUND(AVG(solar_rad_mj), 3) AS avg_solar_rad
FROM fact_30min
GROUP BY hour
ORDER BY hour;
