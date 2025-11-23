CREATE TABLE customer (
	customer_id	INTEGER PRIMARY KEY,
	first_name VARCHAR(50),
	last_name VARCHAR(50),
	gender VARCHAR(10),
	DOB	VARCHAR(10),
	job_title VARCHAR(100),
	job_industry_category VARCHAR(50),
	wealth_segment VARCHAR(50),
	deceased_indicator VARCHAR(10),
	owns_car VARCHAR(10),
	address VARCHAR(100),
	postcode INTEGER,
	state VARCHAR(50),
	country VARCHAR(20),
	property_valuation INTEGER
);

CREATE TABLE product (
	product_id INTEGER PRIMARY KEY,
	brand VARCHAR(50),
	product_line VARCHAR(50),
	product_class VARCHAR(50),
	product_size VARCHAR(50),
	list_price	NUMERIC,
	standard_cost NUMERIC
);

CREATE TABLE orders (
	order_id INTEGER PRIMARY KEY,
	customer_id	INTEGER,
	order_date	DATE,
	online_order BOOLEAN,
	order_status VARCHAR(50)
);

CREATE TABLE order_items (
	order_item_id INTEGER PRIMARY KEY,
	order_id INTEGER,
	product_id INTEGER,
	quantity INTEGER,
	item_list_price_at_sale NUMERIC,
	item_standard_cost_at_sale NUMERIC
);

ALTER TABLE product DROP CONSTRAINT product_pkey;

CREATE TABLE product_cor AS
SELECT *
FROM (
  SELECT *
    ,ROW_NUMBER() OVER(PARTITION BY product_id ORDER BY list_price DESC) AS rn
  FROM product
) 
WHERE rn = 1;

select distinct p.brand
from product_cor p
where p.product_id in (
	select product_id
	from order_items ord
	group by ord.product_id
	having sum(ord.quantity) > 1000
	) 
	and 
	p.product_id in (
	select product_id
	from product_cor p2
	where p2.standard_cost > 1500
	);

select order_date, count(*) as count_approved_order,
	count(distinct customer_id) as count_unique_customer
from orders 
where online_order = true 
	and order_status = 'Approved'
	and order_date between '2017-04-01' and '2017-04-09'
group by order_date


ALTER TABLE customer 
ADD COLUMN dob_cor DATE;

UPDATE customer 
SET dob_cor = 
  CASE 
    WHEN DOB = '' THEN NULL
    WHEN DOB LIKE '%-%-%' THEN DOB::DATE
    ELSE TO_DATE(DOB, 'DD.MM.YYYY')
  END;


select job_title
from customer
where job_industry_category = 'IT' 
	and job_title like 'Senior%' 
	and age(dob_cor) > interval '35 years'
union all
select job_title
from customer
where job_industry_category = 'Financial Services' 
	and job_title like 'Lead%' 
	and age(dob_cor) > interval '35 years';

SELECT * FROM product 
WHERE brand IS NULL OR brand = '';

DELETE FROM product 
WHERE brand IS NULL OR brand = '';

select distinct p.brand
from product_cor p
inner join order_items oi
	on p.product_id = oi.product_id 
inner join orders ord
	on ord.order_id = oi.order_id 
inner join customer c 
	on c.customer_id = ord.customer_id 
where c.job_industry_category = 'Financial Services' 
	and ord.order_status = 'Approved'
except
select distinct p.brand
from product_cor p
inner join order_items oi
	on p.product_id = oi.product_id 
inner join orders ord
	on ord.order_id = oi.order_id 
inner join customer c 
	on c.customer_id = ord.customer_id 
where c.job_industry_category = 'IT' 
	and ord.order_status = 'Approved'

with 
state_avg_val as (
    select state, avg(property_valuation) as avg_state_val
    from customer
    group by state),
customer_orders as (
    select c.customer_id, c.first_name,	c.last_name, count(distinct ord.order_id) as count_orders, c.property_valuation, c.state 
	from customer c
	inner join orders ord
		on ord.customer_id = c.customer_id
	inner join order_items oi
		on ord.order_id = oi.order_id 
	inner join product_cor p
		on p.product_id = oi.product_id 
	where p.brand in ('Giant Bicycles', 'Norco Bicycles', 'Trek Bicycles')
		and ord.online_order = 'True'
		and c.deceased_indicator = 'N'
		and ord.order_status = 'Approved'
	group by c.customer_id, c.first_name,	c.last_name, c.property_valuation, c.state)
select co.customer_id, co.first_name, co.last_name, co.count_orders
from customer_orders co
inner join state_avg_val st_val 
	on co.state = st_val.state
where co.property_valuation > st_val.avg_state_val
order by co.count_orders desc
limit 10;


select c.customer_id, c.first_name, c.last_name, c.wealth_segment
from customer c
left join orders o 
	on c.customer_id = o.customer_id
    	and o.online_order = 'True'
   		and o.order_status = 'Approved'
    	and o.order_date >= (
        	select max(order_date) - interval '1 year' 
        	from orders
   			)
where c.owns_car = 'Yes'
    and c.wealth_segment != 'Mass Customer'
    and o.order_id is null
   
with top_5_road_prod as (
    select product_id
    from product_cor
    where product_line = 'Road'
    order by list_price desc
    limit 5)
select c.customer_id, c.first_name, c.last_name
from customer c
inner join orders o on c.customer_id = o.customer_id
inner join order_items oi on o.order_id = oi.order_id
inner join product_cor p on oi.product_id = p.product_id
where c.job_industry_category = 'IT'
    and o.order_status = 'Approved'
    and p.product_id in (select product_id from top_5_road_prod)
group by c.customer_id, c.first_name, c.last_name
having count(distinct p.product_id) = 2;   
    

select c.customer_id, c.first_name, c.last_name, c.job_industry_category,
    count(distinct o.order_id) as order_count,
    sum(oi.quantity * oi.item_list_price_at_sale) as total_revenue
from customer c
inner join orders o on c.customer_id = o.customer_id
inner join order_items oi on o.order_id = oi.order_id
where c.job_industry_category = 'IT'
    and o.order_status = 'Approved'
    and o.order_date between '2017-01-01' and '2017-03-01'
group by c.customer_id, c.first_name, c.last_name, c.job_industry_category
having count(distinct o.order_id) >= 3
    and sum(oi.quantity * oi.item_list_price_at_sale) > 10000   
union
select c.customer_id, c.first_name, c.last_name, c.job_industry_category,
    count(distinct o.order_id) as order_count,
    sum(oi.quantity * oi.item_list_price_at_sale) as total_revenue
from customer c
inner join orders o on c.customer_id = o.customer_id
inner join order_items oi on o.order_id = oi.order_id
where c.job_industry_category = 'Health'
    and o.order_status = 'Approved'
    and o.order_date between '2017-01-01' and '2017-03-01'
group by c.customer_id, c.first_name, c.last_name, c.job_industry_category
having count(distinct o.order_id) >= 3
    and sum(oi.quantity * oi.item_list_price_at_sale) > 10000
order by job_industry_category, total_revenue desc;
