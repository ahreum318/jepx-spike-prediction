-- =====================================================================
-- 05_analysis.sql  |  発表用SQL分析(前処理ではない · 完成した fact_30min を参照するだけ)
-- 実行の前提: 01 ~ 04 完了(fact_30min テーブルが存在すること)
-- 結果ごとにキャプチャ → 「SQLで見る電力価格のパターン」スライドに使用
-- =====================================================================
USE jepx;

-- ① 月別の平均価格と高騰率 → 「2026年4月以降、価格が跳ね上がった」
SELECT DATE_FORMAT(date, '%Y-%m')        AS ym,
       ROUND(AVG(y_price), 2)            AS avg_price,
       ROUND(AVG(y_spike_rel) * 100, 1)  AS spike_pct
FROM fact_30min
GROUP BY ym
ORDER BY ym;

-- ② 時間帯別の平均価格と高騰率 → 「いつ高く、いつ高騰するのか」
SELECT hour,
       ROUND(AVG(y_price), 2)            AS avg_price,
       ROUND(AVG(y_spike_rel) * 100, 1)  AS spike_pct
FROM fact_30min
GROUP BY hour
ORDER BY hour;

-- ③ 平日 vs 休日 → 「需要が少ない日は安い」
SELECT CASE WHEN is_offday = 1 THEN '休日' ELSE '平日' END AS day_type,
       COUNT(*)                          AS n_slots,
       ROUND(AVG(y_price), 2)            AS avg_price,
       ROUND(AVG(y_spike_rel) * 100, 1)  AS spike_pct
FROM fact_30min
GROUP BY day_type;

-- ④ 気温の区間別平均価格 → 「暑すぎても寒すぎても高い」
SELECT CASE WHEN temp_c < 5  THEN '01) 5℃未満'
            WHEN temp_c < 14 THEN '02) 5~14℃'
            WHEN temp_c < 22 THEN '03) 14~22℃'
            WHEN temp_c < 30 THEN '04) 22~30℃'
            ELSE '05) 30℃以上' END       AS temp_band,
       COUNT(*)                          AS n_slots,
       ROUND(AVG(y_price), 2)            AS avg_price,
       ROUND(AVG(y_spike_rel) * 100, 1)  AS spike_pct
FROM fact_30min
GROUP BY temp_band
ORDER BY temp_band;

-- ⑤ 予備率(供給余力)の区間別平均価格 → 「余力が少ないほど高い」(2025-04 以降のみ)
SELECT CASE WHEN occto_reserve_rate <= 5  THEN '01) 5%以下'
            WHEN occto_reserve_rate <= 8  THEN '02) 5~8%'
            WHEN occto_reserve_rate <= 10 THEN '03) 8~10%'
            WHEN occto_reserve_rate <= 15 THEN '04) 10~15%'
            WHEN occto_reserve_rate <= 20 THEN '05) 15~20%'
            ELSE '06) 20%超' END          AS reserve_band,
       COUNT(*)                          AS n_slots,
       ROUND(AVG(y_price), 2)            AS avg_price,
       ROUND(AVG(y_spike_rel) * 100, 1)  AS spike_pct
FROM fact_30min
WHERE occto_reserve_rate IS NOT NULL
GROUP BY reserve_band
ORDER BY reserve_band;
