USE ecommerce_portfolio;

SHOW TABLES;

-- SELECT COUNT(*) FROM fact_sales;

-- DESCRIBE fact_sales;

-- SELECT * FROM fact_sales LIMIT 20;

SELECT* FROM dim_channels;

SELECT * FROM dim_customers

SELECT * FROM fact_sales;
SELECT* FROM dim_products;

SELECT * FROM dim_date;
--analyzing the quries to find the main things

SELECT MIN(calendar_date) AS start_date,
MAX(calendar_date) AS end_date
 FROM dim_date;
SELECT COUNT(DISTINCT sales_id)
FROM fact_sales;
SHOW TABLES;

SELECT DISTINCT order_id
FROM fact_sales;