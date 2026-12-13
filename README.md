# Olist 巴西电商经营分析与履约诊断

> **Author:** MUHUIXIN  
> **在线交互式可视化看板（GitHub Pages）：** [https://MeiGa0617.github.io/olist-ecommerce-analysis/](https://MeiGa0617.github.io/olist-ecommerce-analysis/)  
> **版本：** v2.0（口径审阅修正版 · 支持 A4 横版 2 页 PDF 导出）

---

## 一、项目背景与技术栈

本项目基于 **Kaggle Brazilian E-Commerce Public Dataset by Olist** 公开数据集，围绕十万级多表电商交易链路开展经营增长、品类结构、用户复购与物流履约差评归因分析。

- **数据规模**：8 张关系型业务表，包含 **99,441** 笔订单（`orders`）、**112,650** 条商品明细（`order_items`）、**103,886** 条支付记录（`payments`）及商品、品类映射、客户、评论与卖家表。
- **技术栈**：
  - **MySQL 8.0**：`utf8mb4_unicode_ci` 编码入库（解决评论表 Emoji 四字节字符入库问题）、分层 CTE、窗口函数（`LAG()` / `DENSE_RANK()` / `SUM() OVER ()`）、条件聚合；
  - **Python**：Pandas / SQLAlchemy 数据入库与清洗；
  - **可视化与交付**：ECharts 5（SVG 矢量无动画渲染）+ 响应式 `@media print` 2 页 A4 横版静态看板。

---

## 二、核心数据口径声明

为保证分析结论严谨、可复现，本项目统一采用以下口径：

1. **有效订单范围**：核心经营与履约分析均基于 `order_status = 'delivered'` 的已送达订单（**96,478 单**，占全量 99,441 单的 **97.02%**）。
2. **订单 GMV 与支付总额区分**：
   - **订单 GMV** = `SUM(order_items.price + order_items.freight_value)`（含商品售价与运费；月度趋势与品类占比分子分母均严格使用同一口径）；
   - **支付总额** = `SUM(payments.payment_value)`（支付流水口径，与订单 GMV 区分列示）。
3. **履约超期与评价口径**：
   - **超期天数** = `DATEDIFF(实际送达日期, 预计送达日期)`，衡量预计送达偏差而非物流总运输时长；
   - **平均评分**为「订单等权平均分」（先将一单多评压平至订单粒度再求均值）；
   - **一星指标**为「一星评价订单率」（订单存在至少 1 条一星评价即计为一星评价订单）。
4. **静态复购口径**：**3.00%** 复购率基于 `customers.customer_unique_id` 去重统计（规避 `orders.customer_id` 单次下单映射陷阱），属全周期静态复购率，存在数据集截止时间观察窗口截断限制（后续可扩展 30/60/90 天 Cohort 留存验证）。

---

## 三、核心发现摘要

1. **多表 JOIN 金额膨胀审计**：验证 `orders`、`order_items`、`payments` 三表直接关联会因一对多关系引发笛卡尔积行裂变，导致已送达支付总额由 **R$ 1,542.25 万**虚增至 **R$ 1,977.62 万**（虚增 **R$ 435.37 万 / +28.23%**）；规范解法为按订单粒度先预聚合再关联。
2. **趋势与量价拆解**：2017-11 订单 GMV 达 **R$ 115.34 万**（环比 **+53.55%**），拆解发现当月订单量环比激增 **+62.77%**（4,478 → 7,289 单），而客单价微降 **-5.66%**（R$ 167.73 → R$ 158.23），证实峰值系典型「以价换量 / 促销拉单」驱动；次月（2017-12）环比回落 **-26.90%**，2018 上半年步入百万级平台震荡期。
3. **品类结构分化**：Top 10 品类合计贡献 **62.40%** 订单 GMV（R$ 961.96 万）。前三大品类呈现明显走量与高客单分化：
   - **美妆个护（`health_beauty`）**：客单价 **R$ 163.30**，以 **9.16%** 占比居 GMV 第一；
   - **手表礼品（`watches_gifts`）**：仅 5,495 单，但凭 **R$ 230.09** 高客单价居 GMV 第二（8.20%）；
   - **家纺日用（`bed_bath_table`）**：单量 **9,272 单**、每单 **1.18 件**（客单 R$ 132.14），居订单量第一。
4. **履约超期差评归因**：基于 **95,824** 笔有评价且有实际送达日期的已送达样本（有效样本覆盖率 **99.32%**，排除无评价/缺日期 654 单），仅占 **6.66%** 的超期订单对应了约 **36.6%** 的一星评价订单；超期超过 3 天后订单等权均分断崖下跌（**3.29 → 2.11**），重度超期（>7 天）一星评价订单率高达 **69.87%**，约为准时/提前订单（**6.65%**）的 **10.5 倍**。

---

## 四、仓库目录结构

```text
olist-ecommerce-analysis/
├── index.html                                    # GitHub Pages 入口页（自动跳转至可视化报告）
├── README.md                                     # 项目说明、口径声明与核心发现
├── .gitignore                                    # 忽略原始 CSV 大文件、虚拟环境与敏感配置
├── report/
│   ├── olist_ecommerce_portfolio.html            # v2.0 2页 A4 横版交互式可视化报告（支持导出 PDF）
│   └── olist_ecommerce_portfolio_data_v2.json    # 报告指标汇总数据包（100% 源自 SQL 实测）
├── sql/
│   ├── 01_order_overview_and_trend.sql           # 订单状态分布、时间边界与月度有效订单趋势
│   ├── 02_gmv_and_join_inflation_audit.sql       # GMV/客单价计算与三表 JOIN 金额膨胀审计
│   ├── 03_category_and_top3_products.sql         # Top 10 品类结构与各品类 Top 3 畅销商品
│   ├── 04_monthly_mom_and_repurchase.sql         # 月度 GMV 环比（LAG）与真实用户静态复购率
│   └── 05_delivery_delay_reviews.sql             # 履约超期分档与评价归因（含 LEFT JOIN 覆盖率口径）
└── scripts/
    └── import_olist_to_mysql.py                  # 本地 MySQL 建库与 CSV 导数脚本（需配置环境变量）
```

---

## 五、本地复现步骤

1. **下载原始数据**：前往 Kaggle 获取 [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) 并解压至本地（`.csv` 文件已被 `.gitignore` 忽略，不会提交到仓库）。
2. **配置数据库并导入**：在 MySQL 8.0 中创建 `olist_ec` 库（推荐字符集 `utf8mb4`、排序规则 `utf8mb4_unicode_ci`），设置环境变量 `MYSQL_PASSWORD` 后运行 `scripts/` 下的导数脚本导入 8 张业务表。
3. **运行 SQL 分析脚本**：在 DataGrip 或 MySQL 客户端中按 `sql/01_*.sql` 至 `sql/05_*.sql` 顺序执行查询验证结果。
4. **预览与导出 PDF 报告**：直接用浏览器打开 `report/olist_ecommerce_portfolio.html`（或访问 GitHub Pages 链接），按 `Ctrl+P` 选择「另存为 PDF / 横向 / 无边距 / 勾选背景图形」即可导出严格 2 页深色 PDF。
