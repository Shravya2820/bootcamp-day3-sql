-- 1. Top vendors by total paid spend
SELECT vendor_id, vendor_name, COUNT(*) AS payment_count, SUM(amount) AS total_paid
FROM vendor_payments
WHERE status = 'PAID'
GROUP BY vendor_id, vendor_name
ORDER BY total_paid DESC;

-- 2. Duplicate invoice detection using ROW_NUMBER() window function
WITH ranked_payments AS (
    SELECT
        payment_id,
        vendor_id,
        vendor_name,
        invoice_number,
        payment_date,
        amount,
        ROW_NUMBER() OVER (
            PARTITION BY vendor_id, invoice_number
            ORDER BY payment_date NULLS LAST, payment_id
        ) AS rn
    FROM vendor_payments
    WHERE status = 'PAID'
)
SELECT payment_id, vendor_id, vendor_name, invoice_number, payment_date, amount
FROM ranked_payments
WHERE rn > 1;

-- 3. Monthly payment totals (cash outflow trend)
SELECT
    DATE_TRUNC('month', payment_date)::DATE AS payment_month,
    COUNT(*) AS payments_processed,
    SUM(amount) AS monthly_total
FROM vendor_payments
WHERE status = 'PAID' AND payment_date IS NOT NULL
GROUP BY payment_month
ORDER BY payment_month;

-- 4. Late payments breakdown (paid after due_date)
SELECT
    payment_id,
    vendor_name,
    invoice_number,
    due_date,
    payment_date,
    (payment_date - due_date) AS days_late,
    amount
FROM vendor_payments
WHERE status = 'PAID' AND payment_date > due_date
ORDER BY days_late DESC;

-- 5. Average days late and late-payment rate by vendor
SELECT
    vendor_name,
    COUNT(*) AS total_paid_invoices,
    COUNT(*) FILTER (WHERE payment_date > due_date) AS late_invoices,
    ROUND(AVG(GREATEST(payment_date - due_date, 0)), 1) AS avg_days_late
FROM vendor_payments
WHERE status = 'PAID'
GROUP BY vendor_name
HAVING COUNT(*) > 0
ORDER BY late_invoices DESC;

-- 6. Spend distribution by expense category
SELECT
    category,
    COUNT(*) AS invoice_count,
    SUM(amount) AS total_spend,
    ROUND(AVG(amount), 2) AS avg_invoice_amount
FROM vendor_payments
GROUP BY category
ORDER BY total_spend DESC;

-- 7. Unpaid / pending liabilities and aging
SELECT
    payment_id,
    vendor_name,
    invoice_number,
    invoice_date,
    due_date,
    amount
FROM vendor_payments
WHERE status = 'PENDING'
ORDER BY due_date ASC;

-- 8. High-value outlier invoices (greater than 2x overall average)
SELECT
    payment_id,
    vendor_name,
    category,
    invoice_number,
    amount
FROM vendor_payments
WHERE amount > (SELECT 2 * AVG(amount) FROM vendor_payments)
ORDER BY amount DESC;

-- 9. Vendor concentration share (% of total paid spend per vendor)
SELECT
    vendor_name,
    SUM(amount) AS vendor_spend,
    ROUND(100.0 * SUM(amount) / SUM(SUM(amount)) OVER (), 2) AS pct_of_total_spend
FROM vendor_payments
WHERE status = 'PAID'
GROUP BY vendor_name
ORDER BY vendor_spend DESC;

-- 10. Weekend payments audit (potential manual override / control flag)
SELECT
    payment_id,
    vendor_name,
    invoice_number,
    payment_date,
    TO_CHAR(payment_date, 'Day') AS day_of_week,
    amount
FROM vendor_payments
WHERE payment_date IS NOT NULL
  AND EXTRACT(ISODOW FROM payment_date) IN (6, 7)
ORDER BY payment_date;

-- Step 4: Index performance comparison (run EXPLAIN ANALYZE before & after)
EXPLAIN ANALYZE
SELECT * FROM vendor_payments
WHERE vendor_id = 'V-01' AND invoice_number = 'INV-1005';

CREATE INDEX IF NOT EXISTS idx_vendor_invoice
ON vendor_payments (vendor_id, invoice_number);

EXPLAIN ANALYZE
SELECT * FROM vendor_payments
WHERE vendor_id = 'V-01' AND invoice_number = 'INV-1005';