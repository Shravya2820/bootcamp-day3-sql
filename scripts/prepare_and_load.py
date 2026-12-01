import random
from datetime import date, timedelta
import pandas as pd
from sqlalchemy import create_engine, text

# 1. Generate synthetic vendor-payments dataset (100% fake data)
random.seed(42)
vendors = [
    ("V-01", "Apex Cloud Services", "Cloud"),
    ("V-02", "Kiran Facility AMC", "Maintenance"),
    ("V-03", "Metro Office Supplies", "Supplies"),
    ("V-04", "Apex Cloud Services", "Cloud"),  # same vendor name, clean id check
    ("V-05", "BrightLine Logistics", "Logistics"),
    ("V-06", "Zenith Security Systems", "Security"),
]

rows = []
base_date = date(2026, 7, 1)

for i in range(1, 121):
    vendor_id, vendor_name, category = random.choice(vendors[:3] + vendors[4:])
    inv_num = f"INV-{1000 + i}"
    inv_date = base_date + timedelta(days=random.randint(0, 140))
    due_date = inv_date + timedelta(days=30)
    # Mix of on-time, late, and unpaid invoices
    roll = random.random()
    if roll < 0.65:
        pay_date = due_date - timedelta(days=random.randint(1, 15))
        status = "PAID"
    elif roll < 0.90:
        pay_date = due_date + timedelta(days=random.randint(2, 25))
        status = "PAID"
    else:
        pay_date = None
        status = "PENDING"

    amount = round(random.uniform(500.0, 25000.0), 2)
    rows.append({
        "payment_id": f"PAY-{2000 + i}",
        "vendor_id": vendor_id,
        "vendor_name": vendor_name,
        "category": category,
        "invoice_number": inv_num,
        "invoice_date": inv_date.isoformat(),
        "due_date": due_date.isoformat(),
        "payment_date": pay_date.isoformat() if pay_date else None,
        "amount": amount,
        "status": status,
    })

# Inject 3 deliberate duplicate invoice payments for TrustGuard detection
for dup_idx, orig_idx in enumerate([4, 19, 52], start=1):
    dup = rows[orig_idx].copy()
    dup["payment_id"] = f"PAY-900{dup_idx}"
    dup["payment_date"] = "2026-11-18"
    dup["status"] = "PAID"
    rows.append(dup)

df_raw = pd.DataFrame(rows)
df_raw.to_csv("data/vendor_payments.csv", index=False)

# 2. Step 1: Explore CSV in pandas (shape, nulls, dtypes)
df = pd.read_csv("data/vendor_payments.csv")
print("=== SHAPE ===")
print(df.shape)
print("\n=== DTYPES ===")
print(df.dtypes)
print("\n=== NULL COUNTS ===")
print(df.isna().sum())

# Convert date columns cleanly before loading
for col in ["invoice_date", "due_date", "payment_date"]:
    df[col] = pd.to_datetime(df[col]).dt.date

# 3. Step 2: Create Postgres table + load data
# Update password/port if your local Postgres uses a different port (e.g., 5432 or 5433)
DB_URL = "postgresql+psycopg://postgres:postgres@localhost:5432/postgres"
engine = create_engine(DB_URL)

create_table_sql = """
DROP TABLE IF EXISTS vendor_payments;
CREATE TABLE vendor_payments (
    payment_id VARCHAR(20) PRIMARY KEY,
    vendor_id VARCHAR(20) NOT NULL,
    vendor_name VARCHAR(100) NOT NULL,
    category VARCHAR(50) NOT NULL,
    invoice_number VARCHAR(30) NOT NULL,
    invoice_date DATE NOT NULL,
    due_date DATE NOT NULL,
    payment_date DATE,
    amount NUMERIC(12, 2) NOT NULL,
    status VARCHAR(20) NOT NULL
);
"""

with engine.begin() as conn:
    conn.execute(text(create_table_sql))

df.to_sql("vendor_payments", engine, if_exists="append", index=False)
print(f"\nLoaded {len(df)} rows into Postgres table 'vendor_payments'.")