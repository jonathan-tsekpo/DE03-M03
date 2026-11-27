-- check_setup.sql : confirms the DE03 environment is correct
SELECT version();          -- should begin "PostgreSQL 18"
SHOW max_connections;      -- must be 500, not 100

SELECT 'categories'    AS table_name, count(*) AS row_count FROM categories
UNION ALL SELECT 'customers',     count(*) FROM customers
UNION ALL SELECT 'inventory_log', count(*) FROM inventory_log
UNION ALL SELECT 'order_items',   count(*) FROM order_items
UNION ALL SELECT 'orders',        count(*) FROM orders
UNION ALL SELECT 'products',      count(*) FROM products
ORDER BY table_name;