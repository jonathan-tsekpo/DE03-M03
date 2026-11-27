# Data findings — Kloud Kart Ltd.

## Summary

I read the schema for the constraints it lacks, ran one check per missing constraint (22 checks, `sql/01_integrity_checks.sql`), and measured what each fault does to a figure Kloud Kart uses (`sql/02_costing_queries.sql`), on a fresh load of the supplied extract. Findings are ranked by danger to the business, not by row count.

The two most dangerous faults are **negative stock** — 14 products, 27 units sold that did not exist, proof the overselling race is live and multiplied by the coming flash sales — and **status spelled 15 ways**, which makes a report filtering on "completed" see only about 20% of completed spend (273.1M missing). Both are fixed in this engagement. The stock record and its history disagree for 144 products and need a physical count. Ten findings are reported; three things that look wrong are correct by design.

**Why negative stock ranks above status, although status has far more rows:** a wrong Monday report leads to a decision that can be corrected the following week; an oversell during a flash sale reaches customers as refunds and public reviews that cannot be undone, and while those rows stayed negative the safety-net constraint against overselling could not be added. *(Rewrite in your own words.)*

## Reconciliation

| Stage | Rows | Delta | Reason |
|---|---|---|---|
| Orders loaded from the extract | 159,384 | — | `load.sql` |
| Orders after the documented changes | 159,384 | 0 | No order deleted; 116,394 status values rewritten to 5 standard spellings |
| Completed orders (report scope) | 111,351 | −48,033 | Excluded by definition: pending 16,009, shipped 12,848, cancelled 12,697, refunded 6,479 |
| Customers in the Monday report | 38,036 | — | One row per customer with ≥1 completed order; orders whose customer is missing are kept as "(unknown customer)" |
| Customer rows in the extract | 40,420 | 0 | Includes 535 surplus duplicate rows (not merged — F-05) |
| Order lines | 336,559 | 0 | 692 lines with no parent order kept; they never reach the customer report |
| Inventory movements | 282,352 → 282,366 | +14 | One logged correction per negative-stock product reset to 0 |
| Products | 4,023 | 0 | 14 stock values changed from negative to 0 |

## Findings, ranked by risk

### F-01: Negative stock — Severity: High

- **What it is:** no `CHECK (stock_quantity >= 0)`; 14 products below zero (lowest −4: Unilever Keyboard Lite, Asus Fan, LG Mice XL).
- **How I detected it:** `WHERE stock_quantity < 0` (check 10; costing section 11).
- **Scale:** 14 products, 27 units.
- **Effect on the client's number:** 27 units sold that did not exist — a refund, apology and possible review each. 13 of the 14 agree with the inventory log, so these are real sales recorded correctly: evidence of the overselling race in production. They also blocked the constraint that makes overselling impossible to store.
- **What I did about it:** reset each to 0 with a `correction` movement noting why; added the CHECK constraint; built `place_order()` so it cannot oversell (ADR-001).
- **Residual risk:** customers may still be owed goods for those units; a physical count should confirm the real figure.

### F-02: Order status spelled 15 ways for 5 meanings — Severity: High

- **What it is:** `orders.status` is free text: `" completed"` (leading space), `COMPLETED`, `complete`, `Completed`, `completed`, `Pending`, `pending`, `shipped`, `Shipped`, `Refunded`, `refunded`, `cancelled`, `canceled`, `Cancelled`, `CANCELLED`.
- **How I detected it:** `GROUP BY status` with values quoted and their length shown; normalised with `lower(trim())` (checks 16–17; costing 01–03).
- **Scale:** 15 spellings; 116,394 of 159,384 rows non-standard.
- **Effect on the client's number:** completed orders are 111,351 worth 339,609,366.03. A report filtering `status = 'completed'` sees 22,091 worth 66,480,695.79 — about 20%, understating completed spend by 273,128,670.24. A report excluding only `'cancelled'` keeps 48,601,227.61 of cancelled and refunded orders as spend. Per-customer spend and the top-100 depend on which spelling each customer's orders received.
- **What I did about it:** normalised to five values and added a CHECK constraint; `place_order()` writes the standard value.
- **Residual risk:** any other application path writing a non-standard spelling will now be refused at insert — visible, but it must be updated.

### F-03: Stock record disagrees with stock history; corrections not auditable — Severity: High

- **What it is:** stock is stored twice (`products.stock_quantity` and the running sum of `inventory_log`) with nothing keeping them in step; corrections noted "see WhatsApp msg", "??"; stock-takes logged as 0 with no note.
- **How I detected it:** products joined to the summed log (check 22; costing 12–13, 16).
- **Scale:** 144 products, 2,553 units of absolute gap (log totals 258,593 vs table 256,338); 3,067 units in completed and shipped orders (0.7%) with no sale movement.
- **Effect on the client's number:** 21 products would show the wrong low-stock status depending on which record is read; the existing trail cannot prove why stock changed.
- **What I did about it:** every future stock change is logged by a trigger with a reason (ADR-003); `stock_reconciliation` lists the disagreements.
- **Residual risk:** the historical figures stay unreliable until a physical count resets both records.

### F-04: Order totals disagree with their lines; lines with no price — Severity: Medium

- **What it is:** order value stored twice (header total and lines); no rule keeps them equal; `unit_price` can be NULL.
- **How I detected it:** orders joined to per-order line totals (checks 15, 19, 20; costing 06–08).
- **Scale:** 2,398 orders disagree (1.5%); 148 lines in 147 orders have no price.
- **Effect on the client's number:** net −3,477,551.62 (headers lower), but the largest gaps are implausible lines (order 583621: header 87.35, line 873,412.65). In the trailing 12 months the net effect is −62,928.42 across 179 orders; the priceless orders total 742,179.85 (455,904.42 completed, 12 in the window). The Monday report is barely affected because it uses header totals.
- **What I did about it:** report spend from header totals (ADR-006).
- **Residual risk:** where a header is wrong and its lines right, that order is misstated.

### F-05: Duplicate customer rows — Severity: Medium

- **What it is:** no UNIQUE on email.
- **How I detected it:** `GROUP BY lower(trim(email)) HAVING count(*) > 1` (checks 8–9; costing 09–10).
- **Scale:** 533 addresses on 1,068 rows; 535 surplus of 40,420; every group has the same name.
- **Effect on the client's number:** customer count overstated 1.3%; one person's spend split across rows; one real top-100 customer missing from a per-row ranking.
- **What I did about it:** reported; merge recommended (memo).
- **Residual risk:** until merged, the top-100 can omit a real top spender.

### F-06: Orders pointing at customers that do not exist — Severity: Medium–Low

- **What it is:** no foreign key orders → customers.
- **How I detected it:** anti-join (checks 3–4; costing 04).
- **Scale:** 210 orders, 190 missing customer ids; no NULL customer ids.
- **Effect on the client's number:** 665,180.61 (388,780.89 completed), all dated Sep 2025 – Aug 2026 — inside the report window. An inner join would silently drop them (~0.1% of completed spend).
- **What I did about it:** kept and reported as "(unknown customer)".
- **Residual risk:** this spend cannot be attributed to a person.

### F-07: Order lines pointing at orders that do not exist — Severity: Low

- **What it is:** no foreign key order_items → orders.
- **How I detected it:** anti-join (check 2; costing 05).
- **Scale:** 692 lines, 968 units, 826,327.80.
- **Effect on the client's number:** inflates product-level sales; never reaches the customer report.
- **What I did about it:** reported; excluded from customer reporting.
- **Residual risk:** product sales totals include goods with no order behind them.

### F-08: Stock movements for products that no longer exist — Severity: Low

- **What it is:** no foreign key inventory_log → products.
- **How I detected it:** anti-join (check 7; costing 14).
- **Scale:** 120 sale movements, 111 products, Aug 2025 – Aug 2026.
- **Effect on the client's number:** an auditor cannot identify what 120 units were; shows products are hard-deleted.
- **What I did about it:** kept and reported (the audit view labels them "(deleted product)").
- **Residual risk:** archiving rather than deleting products is recommended.

### F-09: "Clearance" category points at a missing parent — Severity: Low

- **What it is:** no foreign key on `categories.parent_id`; Clearance (id 9003) → parent 8999, which does not exist.
- **How I detected it:** self anti-join, then a recursive walk beneath it (check 6; costing 15).
- **Scale:** 1 category, 0 subcategories, 0 products.
- **Effect on the client's number:** none today; a rollup starting from top-level categories would never show it.
- **What I did about it:** the rollup treats it as top-level so it stays visible (ADR-005).
- **Residual risk:** none.

### F-10: Order dates stored without a time zone — Severity: Latent

- **What it is:** `order_date` is `timestamp` (a clock reading), not `timestamptz` (an instant).
- **How I detected it:** schema review.
- **Scale:** every order.
- **Effect on the client's number:** none today — Ghana is on GMT all year with no daylight saving.
- **What I did about it:** nothing; noted.
- **Residual risk:** wrong day/month boundaries if systems in other time zones start writing orders.

## Looked wrong, is not wrong

| Apparent problem | Why it looks wrong | Why it is actually fine |
|---|---|---|
| Negative `change_qty` in the inventory log | Quantities are normally positive | It is how outward movements (sale, damage, correction) are recorded — the schema says so |
| Line `unit_price` differs from the product's current price | The "same" price appears twice | Prices change over time; the line records the price actually paid |
| Stock-take movements of 0 | A movement that moves nothing | A count that confirmed the stock; only the missing note is a weakness (F-03) |

Checked and clean: no order lines for missing products; no products in missing categories; no NULL customer ids; no NULL or non-positive prices; no NULL stock; no zero, negative or NULL quantities; no blank emails; no orders without lines; no loops in the category tree.

## Could not verify

- Which of the two stock records matches the warehouse — only a physical count can settle it.
- Whether the largest total/line gaps are errors in the lines or the header — needs payment records.
- Why customer, order and product rows were deleted while references to them remained.
