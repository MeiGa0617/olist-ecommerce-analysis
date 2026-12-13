-- ============================================================================
-- 模块 04：月度订单 GMV 环比增速（LAG 窗口函数）与真实用户静态复购率
-- Author: MUHUIXIN
-- Environment: MySQL 8.0+
-- Database: olist_ec
-- ============================================================================

USE olist_ec;

-- ----------------------------------------------------------------------------
-- Q5：月度 GMV 趋势与环比增速（2017-01 至 2018-07 完整月度）
-- 口径：已送达订单，GMV = SUM(price + freight_value)
-- ----------------------------------------------------------------------------
WITH cs AS (
    SELECT
        DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS 下单年月,
        COUNT(DISTINCT o.order_id)                       AS 每月有效订单数,
        ROUND(SUM(oi.price + oi.freight_value), 2)       AS 每月GMV
    FROM orders o
    JOIN olist_ec.order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
      AND DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') >= '2017-01'
      AND DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') < '2018-08'
    GROUP BY 下单年月
),
go AS (
    SELECT
        下单年月,
        每月有效订单数,
        每月GMV,
        LAG(每月GMV) OVER (ORDER BY 下单年月) AS 上月GMV
    FROM cs
)
SELECT
    下单年月,
    每月有效订单数,
    每月GMV,
    上月GMV,
    CONCAT(ROUND((每月GMV - 上月GMV) / 上月GMV * 100, 2), '%') AS 环比增速
FROM go
ORDER BY 下单年月;

-- ----------------------------------------------------------------------------
-- Q7：平台真实用户全周期静态复购率（customer_unique_id 口径避坑）
-- 说明：orders.customer_id 为单次下单映射 ID，必须关联 customers.customer_unique_id
-- ----------------------------------------------------------------------------
WITH alls AS (
    SELECT
        COUNT(DISTINCT c.customer_unique_id) AS 总消费用户数
    FROM orders o
    JOIN olist_ec.customers c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
),
pay_user AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id) AS 订单数
    FROM orders o
    JOIN olist_ec.customers c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
),
onlys AS (
    SELECT
        COUNT(*) AS 复购用户数
    FROM pay_user
    WHERE 订单数 > 1
)
SELECT
    a.总消费用户数                                                   AS 总消费用户数,
    ol.复购用户数                                                    AS 复购用户数,
    CONCAT(ROUND(ol.复购用户数 / NULLIF(a.总消费用户数, 0) * 100, 2), '%') AS 平台整体复购率
FROM alls a
CROSS JOIN onlys ol;
