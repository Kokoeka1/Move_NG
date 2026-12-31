# 1. how many trips were requested each day 
select 
	request_time::DATE as trip_date,
	count(*) as total_trips
from clean.trips
group by request_time::DATE
order by trip_date;

# 2. how many of those trips were successfully completed each day
select 
	request_time::DATE as trip_date,
	count(*) as completed_trips
from clean.trips
where status = 'completed'
group by request_time::DATE
order by trip_date;

# 3. how many trips were cancelled by riders each day
select 
	request_time::DATE as trip_date,
	count(*) as rider_cancelled
from clean.trips
where status = 'cancelled_by_rider'
group by request_time::DATE
order by trip_date;

# 4. how many trips were cancelled by drivers each day
select 
	request_time::DATE as trip_date,
	count(*) as driver_cancelled
from clean.trips
where status = 'cancelled_by_driver'
group by request_time::DATE
order by trip_date;

# 5. how many trip failed because no driver was found each day
select 
	request_time::DATE as trip_date,
	count(*) as no_driver_found
from clean.trips
where status = 'no_driver_found'
group by request_time::DATE
order by trip_date;

# 6. total revenue generated from completed trips each day
select 
	request_time::DATE as trip_date,
	sum(fare_ngn) as total_revenue
from clean.trips
where status = 'completed'
group by request_time::DATE
order by trip_date;

# 7. what percentage of requested trips were cancelled 
select 
	request_time ::DATE as trip_date,
	count(*) filter (
		where status in ('cancelled_by_rider', 'cancelled_by_driver') 
	) * 100.0 / count(*) as cancellation_rate
from clean.trips
group by request_time::DATE
order by trip_date;

# 8. How did the number of completed trips compare with the previous day 
with daily_completed as (
select 
	request_time::DATE as trip_date,
	count(*) as completed_trips
from clean.trips
where status = 'completed'
group by request_time::DATE
)

select
	trip_date,
	completed_trips,
	lag(completed_trips) over (
		order by trip_date
	) as previous_day_trips,

	completed_trips - lag(completed_trips) over (
		order by trip_date
	) as difference

from daily_completed
order by trip_date;

# 9. Which pickup zone received the highest number of trip request
select 
	z.zone_id,
	z.zone_name,
	count(*) as total_trips
from clean.trips as t
left join clean.zones as z
	on t.pickup_zone_id = z.zone_id
group by z.zone_id, z.zone_name
order by total_trips desc;

# 10. Which pickup zones have the highest number of completed trips
select 
	z.zone_id,
	z.zone_name,
	count(*) as completed_trips
from clean.trips as t
left join clean.zones as z
	on t.pickup_zone_id = z.zone_id
where status = 'completed'
group by z.zone_id, z.zone_name
order by completed_trips desc;

# 11. which pickup zone generate the highest total_revenue
select 
	z.zone_id,
	z.zone_name,
	sum(fare_ngn) as total_revenue
from clean.trips as t
left join clean.zones as z
on t.pickup_zone_id = z.zone_id
group by z.zone_id, z.zone_name
order by total_revenue desc;

# 12. Which pickup zone has the highest rider cancellation_rate
select 
	z.zone_id,
	z.zone_name,
	count(*) filter (
		where t.status = 'cancelled_by_rider'
	) * 100.0 / count(*) as rider_cancellation_rate
from clean.trips as t
left join clean.zones as z
on t.pickup_zone_id = z.zone_id
group by z.zone_id, z.zone_name
order by rider_cancellation_rate desc;

# 13. which pickup zone has the highest driver cancellation_rate
select 
	z.zone_id,
	z.zone_name,
	count(*) filter (
		where t.status = 'cancelled_by_driver'
	) * 100.0 / count(*) as driver_cancellation_rate
from clean.trips as t
left join clean.zones as z
on t.pickup_zone_id = z.zone_id
group by z.zone_id, z.zone_name
order by driver_cancellation_rate desc;

# 14. Which pickup zone has the lowest trip completion rate
select 
	z.zone_id,
	z.zone_name,
	count(*) filter (
		where t.status = 'completed'
	) * 100.0 / count(*) as completion_rate
from clean.trips as t
left join clean.zones as z
on t.pickup_zone_id = z.zone_id
group by z.zone_id, z.zone_name
order by completion_rate asc;

# 15. How does each zones revenue compare with other zones 
with zone_revenue as (
select 
	z.zone_id,
	z.zone_name,
	sum(t.fare_ngn) as total_revenue
from clean.trips as t
left join clean.zones as z
on t.pickup_zone_id = z.zone_id
where t.status = 'completed'
group by z.zone_id, z.zone_name
)

select
	zone_id,
	zone_name,
	total_revenue,
	sum(total_revenue) over () as overall_revenue,
	round(
		(total_revenue * 100.0 /
		sum(total_revenue) over ())::NUMERIC, 2
	) as revenue_contribution_pct

from zone_revenue
order by total_revenue desc;

# 16. what is the ranking of pickup zones based on total revenue
with zone_revenue as (
	select 
		z.zone_id,
		z.zone_name,
		sum(t.fare_ngn) as total_revenue
	from clean.trips as t
	left join clean.zones as z
		on t.pickup_zone_id = z.zone_id
	where t.status = 'completed'
	group by z.zone_id, z.zone_name
)

select 
	zone_id,
	zone_name,
	total_revenue,
	RANK() over (
		order by total_revenue desc
	) as revenue_rank
from zone_revenue
order by revenue_rank;

# 17. How many trips has each driver been assigned 
select 
	d.driver_id,
	d.full_name,
	count(t.trip_id) as total_assigned_trips
from clean.drivers as d
left join clean.trips as t
	on d.driver_id = t.driver_id
group by d.driver_id, d.full_name
order by total_assigned_trips desc

# 17. How many trips has each driver successfully completed 
select 
	d.driver_id,
	d.full_name,
	count(t.trip_id) as completed_trips
from clean.drivers as d
left join clean.trips as t
	on d.driver_id = t.driver_id
where t.status = 'completed'
group by d.driver_id, d.full_name
order by completed_trips desc

# 18. How many trips has each driver cancelled 
select 
	d.driver_id,
	d.full_name,
	count(t.trip_id) as total_assigned_trips
from clean.drivers as d
left join clean.trips as t
	on d.driver_id = t.driver_id
where t.status = 'cancelled_by_driver'
group by d.driver_id, d.full_name
order by total_assigned_trips desc

# 19. How much revenue has each driver generated from completed trips
select 
	d.driver_id,
	d.full_name,
	sum(fare_ngn) as total_revenue
from clean.drivers as d
left join clean.trips as t
on d.driver_id = t.driver_id 
where t.status = 'completed'
group by d.driver_id, d.full_name
order by total_revenue desc

# 20. What is the average customer rating for each driver
select 
	d.driver_id,
	d.full_name,
	round(avg(t.rating)::NUMERIC,2) as average_customer_rating
from clean.drivers as d
left join clean.trips as t
on d.driver_id = t.driver_id 
group by d.driver_id, d.full_name
order by average_customer_rating desc

# 21. Which drivers has completed the highest number of trips 
select 
	d.driver_id,
	d.full_name,
	count(t.trip_id) as total_trips
from clean.drivers as d
left join clean.trips as t
on d.driver_id = t.driver_id 
where t.status = 'completed'
group by d.driver_id, d.full_name
order by total_trips desc

# 22. Which drivers has generated the highest revenue
3 repeated question 

# 23. Which driver has the highest average customer ratings
# repeated question

# 24. Which drivers has the highest cancellation rate
# repeated question 

# 25. How many completed trips were paid for using cash
select 
	count(*) as cash_completed_trips
from clean.trips
where status = 'completed'
and payment_method = 'Cash'

# 26. How many completed trips were paid for using cards
select 
	count(*) as card_completed_trips
from clean.trips
where status = 'completed'
and payment_method = 'Card'

# 27. How many completed trips were paid for using bank transfers
select 
	count(*) as Transfer_completed_trips
from clean.trips
where status = 'completed'
and payment_method = 'Transfer'

# 28. How many completed trips were paid for using wallets
select 
	count(*) as Wallet_completed_trips
from clean.trips
where status = 'completed'
and payment_method = 'Wallet'

# 29. what is the total revenue generated by each payment method 
select 
	payment_method
	sum(fare_ngn) as total_revenue
from clan.trips
group by payment_method
order by total_revnue desc

# 30. Which payment method generates the highest revenue
select 
	payment_method,
	sum(fare_ngn) as total_revenue
from clean.trips
group by payment_method
order by total_revenue desc
fetch first row with ties

# 31. Which payment method is used most frquently 
select 
	payment_method,
	count(*) as usage_count
from clean.trips
group by payment_method
order by usage_count desc

# 32. Does payment method preference change depending on the day of the week
select 
	to_char(request_time, 'FMDay') as day_of_week,
	payment_method,
	count(trip_id) as total_trips,
	round(
		count(trip_id) * 100.0 /
		sum(count(trip_id)) over (
			partition by extract (dow from request_time)
		),
		2
	) as payment_percentage
from clean.trips
group by 
	extract(dow from request_time),
	to_char(request_time, 'FMDay'),
	payment_method
order by 
	extract(dow from request_time),
	payment_percentage desc

# 33. Which day of the week has the highest cash payment usage
select 
	to_char(request_time, 'FMDay') as day_of_week,
	count(trip_id) as cash_trips
from clean.trips
where payment_method = 'Cash'
group by 
	extract(dow from request_time),
	to_char(request_time, 'FMDay')
order by cash_trips desc

# 34. Which day of the week has the highest card payment usage 
select 
	to_char(request_time, 'FMDay') as day_of_week,
	count(trip_id) as cash_trips
from clean.trips
where payment_method = 'Card'
group by 
	extract(dow from request_time),
	to_char(request_time, 'FMDay')
order by cash_trips desc

# 35. What was the total rainfall recorded on each day 
select 
	weather_date,
	precipitation_sum as total_rainfall
from clean.weather

# 36. What was the average temperature recorded on each day
select 
	weather_date,
	temperature_2m_max as average_temperature
from clean.weather

# 37. did the number of requested trips increase or decrease on rainy days
# 38. Did completed trips decrease on days with heavy rainfall
# 39. Did revenue increase or decrease on rainy days
# 40. Were there more trip requests on days with higher temperatures 
# 41. How did trip demand compare between rainy days an days without rainfall