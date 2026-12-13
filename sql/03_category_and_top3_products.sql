-- ============================================================================
-- 模块 03：Top 10 商品品类 GMV 结构与各品类 Top 3 畅销商品
-- Author: MUHUIXIN
-- Environment: MySQL 8.0+
-- Database: olist_ec
-- ============================================================================

USE olist_ec;

-- ----------------------------------------------------------------------------
-- Q4：已送达订单商品品类 GMV Top 10 及占全平台已送达订单 GMV 比重（四表关联 + 空值兜底）
-- ----------------------------------------------------------------------------
WITH detail AS (
    -- ① 明细层：一行 = 一件商品
    SELECT
        o.order_id,
        -- 三重兜底：products 品类为空 / 映射表缺失 / 英文名为空串 → 统一归入 'unknown'
        COALESCE(NULLIF(cm.product_category_name_english, ''), 'unknown') AS 品类英文名,
        oi.price + oi.freight_value                                       AS 件金额
    FROM olist_ec.orders o
    JOIN olist_ec.order_items oi      ON oi.order_id = o.order_id
    LEFT JOIN olist_ec.products p     ON p.product_id = oi.product_id
    LEFT JOIN olist_ec.category_map cm ON cm.product_category_name = p.product_category_name
    WHERE o.order_status = 'delivered'
),
cat AS (
    -- ② 品类层：一行 = 一个品类
    SELECT
        品类英文名,
        COUNT(DISTINCT order_id) AS 订单数,   -- 一单多件需 DISTINCT 去重
        COUNT(*)                 AS 商品件数,
        SUM(件金额)              AS 品类GMV
    FROM detail
    GROUP BY 品类英文名
),
total AS (
    -- ③ 分母层：复用同一明细层，确保分子分母口径完全一致
    SELECT SUM(件金额) AS 总GMV
    FROM detail
)
SELECT
    c.品类英文名,
    c.订单数,
    c.商品件数,
    ROUND(c.品类GMV, 2)                 AS 品类GMV,
    ROUND(c.品类GMV / t.总GMV * 100, 2) AS GMV占比_百分比
FROM cat c
CROSS JOIN total t
ORDER BY c.品类GMV DESC
LIMIT 10;

-- ----------------------------------------------------------------------------
-- Q6：各品类 Top 3 畅销商品（分组排名 DENSE_RANK + 外层 CTE 过滤）
-- ----------------------------------------------------------------------------
WITH cf AS (
    SELECT
        CASE
            WHEN cm.product_category_name_english IS NULL THEN 'unknown'
            WHEN cm.product_category_name_english = ''    THEN 'unknown'
            ELSE cm.product_category_name_english
        END                                        AS 品类英文名,
        p.product_id                               AS 商品ID,
        ROUND(SUM(oi.price + oi.freight_value), 2) AS 商品销售额
    FROM orders o
    JOIN olist_ec.order_items oi       ON o.order_id = oi.order_id
    LEFT JOIN olist_ec.products p      ON oi.product_id = p.product_id
    LEFT JOIN olist_ec.category_map cm ON p.product_category_name = cm.product_category_name
    WHERE o.order_status = 'delivered'
    GROUP BY 品类英文名, 商品ID
),
va AS (
    SELECT
        品类英文名,
        商品ID,
        商品销售额,
        DENSE_RANK() OVER (PARTITION BY 品类英文名 ORDER BY 商品销售额 DESC) AS 品类内排名
    FROM cf
)
SELECT
    品类英文名,
    商品ID,
    商品销售额,
    品类内排名
FROM va
WHERE 品类内排名 <= 3;
