-- ============================================================================
-- 模块 05：履约超期分档与评价归因（一单多评压平 + LEFT JOIN 样本覆盖率口径）
-- Author: MUHUIXIN
-- Environment: MySQL 8.0+
-- Database: olist_ec
-- ============================================================================

USE olist_ec;

-- ----------------------------------------------------------------------------
-- Q8（v2.0 严谨口径）：LEFT JOIN 保留全量已送达样本，同步输出评价覆盖率（99.32%）
-- 指标定义：
--   1. 超期天数 = DATEDIFF(实际送达日期, 预计送达日期)
--   2. 平均分 = 订单等权平均分；一星指标 = 一星评价订单率（订单含至少 1 条一星即计入）
-- ----------------------------------------------------------------------------
WITH base AS (
    -- 每个已送达订单 → 一个超期档位（一行一单，不重复）
    SELECT
        o.order_id,
        CASE
            WHEN DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) <= 0
                THEN '准时/提前'
            WHEN DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) BETWEEN 1 AND 3
                THEN '轻度超期(1-3天)'
            WHEN DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) BETWEEN 4 AND 7
                THEN '中度超期(4-7天)'
            WHEN DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) > 7
                THEN '重度超期(>7天)'
            ELSE '未知'
        END AS delay_bucket
    FROM olist_ec.orders o
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
),
rv AS (
    -- 压平一单多评：把"多"的一侧先压成"一"（每个订单只留一行评价汇总）
    SELECT
        order_id,
        AVG(review_score)                                 AS order_avg_score,
        MAX(CASE WHEN review_score = 1 THEN 1 ELSE 0 END) AS is_1star_order
    FROM olist_ec.reviews
    GROUP BY order_id
),
agg AS (
    SELECT
        b.delay_bucket,
        COUNT(*)                          AS delivered_orders,
        COUNT(rv.order_id)                AS reviewed_orders,
        ROUND(AVG(rv.order_avg_score), 2) AS avg_order_score,
        SUM(rv.is_1star_order)            AS one_star_orders
    FROM base b
    LEFT JOIN rv ON rv.order_id = b.order_id
    GROUP BY b.delay_bucket
)
SELECT
    delay_bucket,
    delivered_orders,
    reviewed_orders,
    CONCAT(ROUND(reviewed_orders / delivered_orders * 100, 2), '%')            AS review_coverage_rate,
    avg_order_score,
    CONCAT(ROUND(one_star_orders / NULLIF(reviewed_orders, 0) * 100, 2), '%')  AS one_star_order_rate
FROM agg
ORDER BY delivered_orders DESC;

-- ----------------------------------------------------------------------------
-- Q8-Ref（初版手写对照）：INNER JOIN 仅统计有评价订单的占比分布（95,824 单）
-- ----------------------------------------------------------------------------
WITH base AS (
    SELECT
        o.order_id,
        CASE
            WHEN DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) <= 0
                THEN '准时/提前'
            WHEN DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) BETWEEN 1 AND 3
                THEN '轻度延迟'
            WHEN DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) BETWEEN 4 AND 7
                THEN '中度延迟'
            WHEN DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) > 7
                THEN '重度延迟'
            ELSE '未知'
        END AS 物流状态
    FROM olist_ec.orders o
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
),
rv AS (
    SELECT
        order_id,
        评价数,
        AVG(review_score)                                AS 平均分,
        SUM(CASE WHEN review_score = 1 THEN 1 ELSE 0 END) AS 一星条数
    FROM (
        SELECT
            order_id,
            review_score,
            COUNT(*) OVER (PARTITION BY order_id) AS 评价数
        FROM olist_ec.reviews
    ) x
    GROUP BY order_id, 评价数
),
agg AS (
    SELECT
        b.物流状态,
        COUNT(*)                                         AS 订单数,
        ROUND(AVG(rv.平均分), 2)                          AS 平均评分,
        SUM(CASE WHEN rv.一星条数 > 0 THEN 1 ELSE 0 END)  AS 有一星订单数
    FROM base b
    JOIN rv ON rv.order_id = b.order_id
    GROUP BY b.物流状态
)
SELECT
    物流状态,
    订单数,
    CONCAT(ROUND(订单数 / SUM(订单数) OVER () * 100, 2), '%') AS 订单占比,
    平均评分,
    CONCAT(ROUND(有一星订单数 / 订单数 * 100, 2), '%')        AS 一星差评率
FROM agg
ORDER BY 订单数 DESC;
