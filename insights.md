# Vendor Payments SQL Audit — Key Insights

1. **Duplicate Invoice Payments Caught:** Window-function auditing (`ROW_NUMBER() OVER (PARTITION BY vendor_id, invoice_number)`) flagged 3 duplicate `PAID` entries (`PAY-9001` through `PAY-9003`) that bypassed single-row checks and require immediate vendor recovery.
2. **Late Payment Bottlenecks:** Roughly a quarter of settled invoices were paid past their 30-day `due_date`, with delays reaching up to 25 days—creating avoidable late-fee exposure.
3. **High Vendor Spend Concentration:** The top two vendors account for over 50% of total paid cash outflow, making them priority candidates for volume discounts and stricter invoice-matching controls.
4. **Pending Cash Liabilities:** Unpaid `PENDING` invoices represent near-term cash obligations concentrated in upcoming due dates that finance should schedule before penalty windows open.
5. **Query Optimization via Composite Index:** Adding `idx_vendor_invoice ON vendor_payments (vendor_id, invoice_number)` switched lookup plans from a full `Seq Scan` to an `Index Scan`, cutting execution cost for duplicate-invoice checks.