-- ============================================================================
-- 模块 01：订单全貌、时间边界与月度有效订单趋势
-- Author: MUHUIXIN
-- Environment: MySQL 8.0+
-- Database: olist_ec
-- ============================================================================

CREATE DATABASE IF NOT EXISTS olist_ec;
USE olist_ec;

-- ----------------------------------------------------------------------------
-- Q1：查询 orders 表的最早下单时间与最晚下单时间（确认时间边界）
-- ----------------------------------------------------------------------------
SELECT
    MIN(order_purchase_timestamp) AS first_order_time,
    MAX(order_purchase_timestamp) AS last_order_time
FROM orders;

-- ----------------------------------------------------------------------------
-- Q2：按 order_status 分组，统计各状态订单数与占比（%），按订单数降序
-- 说明：基于窗口函数 SUM(COUNT(...)) OVER () 计算全量分母，百分比保留 2 位小数
-- ----------------------------------------------------------------------------
SELECT
    order_status,
    COUNT(order_id)                                                         AS 各状态的订单数,
    CONCAT(ROUND(COUNT(order_id) / SUM(COUNT(order_id)) OVER () * 100, 2), '%') AS 订单占比
FROM orders
GROUP BY order_status
ORDER BY COUNT(order_id) DESC;

-- ----------------------------------------------------------------------------
-- Q2B：筛选已送达订单（delivered），按下单年月统计每月有效订单量
-- 说明：用于识别头尾残缺月份（2016 年底与 2018-09 后），为后续环比剔除做准备
-- ----------------------------------------------------------------------------
SELECT
    DATE_FORMAT(order_purchase_timestamp, '%Y-%m') AS 下单年月,
    COUNT(DISTINCT order_id)                       AS 每月有效订单量
FROM orders
WHERE order_status = 'delivered'
GROUP BY DATE_FORMAT(order_purchase_timestamp, '%Y-%m')
ORDER BY 下单年月 ASC;
