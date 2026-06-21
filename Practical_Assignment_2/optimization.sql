SELECT * from assignment2.opt_clients;
SELECT * from assignment2.opt_orders;
SELECT * from assignment2.opt_products;

-- BAD
EXPLAIN ANALYZE
SELECT 
    cl.id, 
    CONCAT(cl.name, ' ', cl.surname) as name, 
    cl.status, 
    pr.product_category, 
    count_sub.total_products,
    max_sub.max_category,
    max_sub.max_total_products
FROM assignment2.opt_clients as cl
JOIN assignment2.opt_orders as ord ON cl.id = ord.client_id
JOIN assignment2.opt_products as pr ON ord.product_id = pr.product_id
JOIN ( -- count products by category and id
    SELECT cl2.id, pr2.product_category, COUNT(*) as total_products
    FROM assignment2.opt_clients as cl2
    JOIN assignment2.opt_orders as ord2 ON cl2.id = ord2.client_id
    JOIN assignment2.opt_products as pr2 ON ord2.product_id = pr2.product_id
    WHERE cl2.status = 'active'
    GROUP BY cl2.id, pr2.product_category
    LIMIT 100
) as count_sub 
    ON count_sub.id = cl.id 
   AND count_sub.product_category = pr.product_category
JOIN (-- max bought category per user
    SELECT 
        sel1.id, 
        MAX(sel1.total_products) as max_total_products,
        MAX(CASE WHEN sel1.total_products = maxsel.max_total THEN sel1.product_category END) as max_category
    FROM ( -- get the count again
        SELECT cl3.id, pr3.product_category, COUNT(*) as total_products
        FROM assignment2.opt_clients as cl3
        JOIN assignment2.opt_orders as ord3 ON cl3.id = ord3.client_id
        JOIN assignment2.opt_products as pr3 ON ord3.product_id = pr3.product_id
        WHERE cl3.status = 'active'
        GROUP BY cl3.id, pr3.product_category
        LIMIT 100
    ) as sel1
    JOIN ( -- get max for getting category
        SELECT id, MAX(total_products) as max_total
        FROM (
            SELECT cl4.id, COUNT(*) as total_products
            FROM assignment2.opt_clients as cl4
            JOIN assignment2.opt_orders as ord4 ON cl4.id = ord4.client_id
            JOIN assignment2.opt_products as pr4 ON ord4.product_id = pr4.product_id
            WHERE cl4.status = 'active'
            GROUP BY cl4.id, pr4.product_category
            LIMIT 100
        ) as sel4
        GROUP BY id
    ) as maxsel ON sel1.id = maxsel.id
    GROUP BY sel1.id
) as max_sub 
    ON max_sub.id = cl.id

WHERE cl.status = 'active'
GROUP BY cl.id, cl.name, cl.surname, cl.status, pr.product_category, 
         count_sub.total_products, 
         max_sub.max_category, 
         max_sub.max_total_products
HAVING count_sub.total_products >= ( -- only more than avg total
    SELECT AVG(whe1.total_products) 
    FROM (
        SELECT cl5.id, pr5.product_category, COUNT(*) as total_products
        FROM assignment2.opt_clients as cl5
        JOIN assignment2.opt_orders as ord5 ON cl5.id = ord5.client_id
        JOIN assignment2.opt_products as pr5 ON ord5.product_id = pr5.product_id
        WHERE cl5.status = 'active'
        GROUP BY cl5.id, pr5.product_category
        LIMIT 100
    ) as whe1
)
LIMIT 100;


-- GOOD
CREATE INDEX IF NOT EXISTS status_idx
ON assignment2.opt_clients(status);
CREATE INDEX IF NOT EXISTS category_idx
ON assignment2.opt_products(product_category);

DROP INDEX assignment2.status_idx;
DROP INDEX assignment2.category_idx;

EXPLAIN ANALYZE
WITH join_everything_count AS (
	SELECT cl.id, CONCAT(cl.name, ' ', cl.surname) as name, cl.status, pr.product_category,
	COUNT(*) as total_products
	FROM assignment2.opt_clients as cl
	JOIN assignment2.opt_orders as ord ON cl.id = ord.client_id
	JOIN assignment2.opt_products as pr ON ord.product_id = pr.product_id
	WHERE cl.status = 'active'
	GROUP BY cl.id, cl.name, cl.surname, cl.status, pr.product_category
),
get_max_product_for_id AS (
	SELECT *,
	MAX(total_products) OVER(PARTITION BY id) as max_total_products,
	FIRST_VALUE(product_category)
	OVER (PARTITION BY id ORDER BY total_products DESC) AS max_category
	FROM join_everything_count
	WHERE total_products >= (SELECT AVG(total_products) FROM join_everything_count as j2)
)
SELECT * FROM get_max_product_for_id;