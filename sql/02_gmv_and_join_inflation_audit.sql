-- ============================================================================
-- 模块 02：总订单 GMV、客单价计算与三表 JOIN 金额膨胀审计
-- Author: MUHUIXIN
-- Environment: MySQL 8.0+
-- Database: olist_ec
-- ============================================================================

USE olist_ec;

-- ----------------------------------------------------------------------------
-- Q3A：正确口径计算已送达总订单 GMV（price + freight_value）、有效订单数与客单价
-- ----------------------------------------------------------------------------
WITH gmv_orders AS (
    SELECT
        ROUND(SUM(oi.price + oi.freight_value), 2) AS 总GMV
    FROM orders o
    LEFT JOIN olist_ec.order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
),
cnt_orders AS (
    SELECT
        COUNT(DISTINCT order_id) AS 有效订单数
    FROM orders
    WHERE order_status = 'delivered'
)
SELECT
    g.总GMV                         AS 总GMV,
    c.有效订单数                    AS 有效订单数,
    ROUND(g.总GMV / c.有效订单数, 2) AS 客单价
FROM gmv_orders g
CROSS JOIN cnt_orders c;

-- ----------------------------------------------------------------------------
-- Q3B-1（避坑实验）：三表直接 JOIN（orders + order_items + payments）
-- 风险：orders→order_items 与 orders→payments 均为一对多关系，直接关联产生笛卡尔积行裂变
-- 实测结果：支付总额膨胀至 R$ 19,776,160.44（虚增 R$ 4,353,698.67 / +28.23%）
-- ----------------------------------------------------------------------------
SELECT
    ROUND(SUM(oi.price + oi.freight_value), 2) AS 膨胀后GMV,
    ROUND(SUM(p.payment_value), 2)             AS 膨胀后总支付
FROM orders o
JOIN olist_ec.order_items oi ON o.order_id = oi.order_id
JOIN olist_ec.payments p     ON o.order_id = p.order_id
WHERE o.order_status = 'delivered';

-- ----------------------------------------------------------------------------
-- Q3B-2（正确基准）：两表单独 JOIN（orders + payments）
-- 实测结果：已送达支付总额 R$ 15,422,461.77（规范解法：先按 order_id 预聚合再关联）
-- ----------------------------------------------------------------------------
SELECT
    ROUND(SUM(p.payment_value), 2) AS 正确总支付
FROM orders o
JOIN olist_ec.payments p ON o.order_id = p.order_id
WHERE o.order_status = 'delivered';
