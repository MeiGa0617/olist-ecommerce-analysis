"""
Olist 巴西电商数据集 MySQL 8.0 批量导数脚本（已脱敏）
Author: MUHUIXIN

使用方式：
  1. 在 MySQL 8.0 中先创建数据库：
       CREATE DATABASE IF NOT EXISTS olist_ec
       DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
  2. 通过环境变量配置数据库连接与本地数据目录（严禁在代码中硬编码密码）：
       export OLIST_DATA_DIR="./data"
       export MYSQL_USER="root"
       export MYSQL_PASSWORD="YOUR_PASSWORD"
       export MYSQL_HOST="127.0.0.1"
       export MYSQL_PORT="3306"
       export MYSQL_DB="olist_ec"
  3. 运行脚本：
       python scripts/import_olist_to_mysql.py
"""

import os
import pandas as pd
from sqlalchemy import create_engine


# 1. 本地配置（全部通过环境变量读取，避免敏感信息泄露）
DATA_DIR = os.getenv("OLIST_DATA_DIR", "./data")
MYSQL_USER = os.getenv("MYSQL_USER", "root")
MYSQL_PASSWORD = os.getenv("MYSQL_PASSWORD", "YOUR_PASSWORD")
MYSQL_HOST = os.getenv("MYSQL_HOST", "127.0.0.1")
MYSQL_PORT = int(os.getenv("MYSQL_PORT", "3306"))
DB_NAME = os.getenv("MYSQL_DB", "olist_ec")

engine = create_engine(
    f"mysql+pymysql://{MYSQL_USER}:{MYSQL_PASSWORD}@{MYSQL_HOST}:{MYSQL_PORT}/{DB_NAME}?charset=utf8mb4"
)

# 2. 原始 CSV 文件名 → 规范化 MySQL 表名映射
TABLE_MAP = {
    "olist_orders_dataset.csv": "orders",
    "olist_order_items_dataset.csv": "order_items",
    "olist_order_payments_dataset.csv": "payments",
    "olist_order_reviews_dataset.csv": "reviews",
    "olist_products_dataset.csv": "products",
    "olist_customers_dataset.csv": "customers",
    "olist_sellers_dataset.csv": "sellers",
    "product_category_name_translation.csv": "category_map",
}

# 3. 需转换为 DATETIME 类型的日期字段
DATE_COLS = {
    "orders": [
        "order_purchase_timestamp",
        "order_approved_at",
        "order_delivered_carrier_date",
        "order_delivered_customer_date",
        "order_estimated_delivery_date",
    ],
    "order_items": ["shipping_limit_date"],
    "reviews": ["review_creation_date", "review_answer_timestamp"],
}


def import_all_tables() -> None:
    for fname, tbl in TABLE_MAP.items():
        fpath = os.path.join(DATA_DIR, fname)
        if not os.path.exists(fpath):
            print(f"跳过（未找到文件）: {fname}")
            continue

        df = pd.read_csv(fpath)
        for col in DATE_COLS.get(tbl, []):
            df[col] = pd.to_datetime(df[col], errors="coerce")

        df.to_sql(
            tbl,
            con=engine,
            if_exists="replace",
            index=False,
            chunksize=5000,
            method="multi",
        )
        print(f"[OK] {tbl:<14} 导入完成 | {len(df):>7,} 行 × {len(df.columns)} 列")

    print(f"\n全部核心表导入完成，可在 DataGrip / MySQL 客户端刷新 {DB_NAME} 开始分析。")


if __name__ == "__main__":
    import_all_tables()
