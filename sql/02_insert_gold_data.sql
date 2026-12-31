-- 1. Daily summary tripa
insert into gold.daily_summary_trips(
	trip_date,
	total_trips,
	completed_trips,
	rider_cancelled,
	driver_cancelled,
	no_driver_found,
	total_revenue,
	cancellation_rate
)
select 
	request_time::DATE as trip_date,
	count(*) as total_trips,

	count(*) filter (
		where status = 'completed'
	) as completed_trips,

	count(*) filter (
		where status = 'cancelled_by_rider'
	) as rider_cancelled,

	count(*) filter (
		where status = 'cancelled_by_driver'
	) as driver_cancelled,

	count(*) filter (
		where status = 'no_driver_found'
	) as no_driver_found,

	coalesce(
		sum(fare_ngn) filter (
			where status = 'completed'
		), 0
	) as total_revenue,

	round(
		count(*) filter (
			where status in (
				'cancelled_by_rider',
				'cancelled_by_driver'
			)
		) * 100.0 / nullif(count(*), 0),
		2
	) as cancellation_rate
from clean.trips
group by request_time::DATE
order by trip_date;

-- 2. Zone performance
INSERT INTO gold.zone_performance (
    zone_id,
    zone_name,
    total_trips,
    completed_trips,
    rider_cancelled,
    driver_cancelled,
    no_driver_found,
    total_revenue,
    cancellation_rate
)
SELECT
    z.zone_id,
    z.zone_name,

    COUNT(t.trip_id) AS total_trips,

    COUNT(t.trip_id) FILTER (
        WHERE t.status = 'completed'
    ) AS completed_trips,

    COUNT(t.trip_id) FILTER (
        WHERE t.status = 'cancelled by rider'
    ) AS rider_cancelled,

    COUNT(t.trip_id) FILTER (
        WHERE t.status = 'cancelled by driver'
    ) AS driver_cancelled,

    COUNT(t.trip_id) FILTER (
        WHERE t.status = 'no driver found'
    ) AS no_driver_found,

    COALESCE(
        SUM(t.fare_ngn) FILTER (
            WHERE t.status = 'completed'
        ), 0
    ) AS total_revenue,

    ROUND(
        COUNT(t.trip_id) FILTER (
            WHERE t.status IN (
                'cancelled by rider',
                'cancelled by driver'
            )
        ) * 100.0 / NULLIF(COUNT(t.trip_id), 0),
        2
    ) AS cancellation_rate

FROM clean.zones z

LEFT JOIN clean.trips t
    ON z.zone_id = t.pickup_zone_id

GROUP BY
    z.zone_id,
    z.zone_name

ORDER BY z.zone_id;

-- 3. Driver performance
insert into gold.driver_performance (
	driver_id,
	full_name,
	total_assigned_trips,
	completed_trips,
	rider_cancelled,
	driver_cancelled,
	total_revenue,
	average_customer_rating,
	completion_rate,
	driver_cancellation_rate
)
select 
	d.driver_id,
	d.full_name,

	count(t.trip_id) as total_assigned_trips,

	count(t.trip_id) filter (
		where t.status = 'completed'
	) as completed_trips,

	count(t.trip_id) filter (
		where t.status = 'cancelled_by_rider'
	) as rider_cancelled,

	count(t.trip_id) filter (
		where t.status = 'cancelled_by_driver'
	) as driver_cancelled,

	coalesce(
		sum(t.fare_ngn) filter (
			where t.status = 'completed'
		), 0
	) as total_revenue,

	round(avg(t.rating)::NUMERIC, 2) as average_customer_rating,

	round(
		count(t.trip_id) filter (
			where t.status = 'completed'
		) * 100.0 / nullif(count(t.trip_id), 0),
		2
	) as completion_rate,

	round(
		count(t.trip_id) filter (
			where t.status = 'cancelled_by_driver'
		) * 100.0 / nullif(count(t.trip_id), 0),
		2
	) as driver_cancellation_rate
from clean.drivers as d 
left join clean.trips as t
	on d.driver_id = t.driver_id
group by 
	d.driver_id,
	d.full_name
order by d.driver_id;

-- 4. Payment method summary
insert into gold.payment_method_summary (
	payment_method,
	total_trips,
	completed_trips,
	total_revenue
)
select 
	payment_method,

	count(*) as total_trips,

	count(*) filter (
		where status = 'completed'
	) as completed_trips,

	coalesce(
		sum(fare_ngn) filter (
			where status = 'completed'
		), 0
	) as total_revenue
from clean.trips
group by payment_method
order by payment_method;

-- 5. Payment mix by day
INSERT INTO gold.payment_mix_by_day (
    day_of_week_no,
    day_of_week,
    payment_method,
    total_trips,
    payment_percentage,
    total_revenue
)
SELECT
    EXTRACT(DOW FROM request_time)::SMALLINT AS day_of_week_number,

    TO_CHAR(request_time, 'FMDay') AS day_of_week,

    payment_method,

    COUNT(*) AS total_trips,

    ROUND(
        COUNT(*) * 100.0 /
        NULLIF(
            SUM(COUNT(*)) OVER (
                PARTITION BY EXTRACT(DOW FROM request_time)
            ), 0
        ),
        2
    ) AS payment_percentage,

    COALESCE(
        SUM(fare_ngn) FILTER (
            WHERE status = 'completed'
        ), 0
    ) AS total_revenue

FROM clean.trips

GROUP BY
    EXTRACT(DOW FROM request_time),
    TO_CHAR(request_time, 'FMDay'),
    payment_method

ORDER BY
    day_of_week_number,
    payment_method;

-- 6. Weather vs demand
INSERT INTO gold.weather_vs_demand (
    weather_date,
    temperature,
    precipitation_sum,
    total_requested_trips,
    completed_trips,
    total_revenue
)
SELECT
    w.weather_date,
    w.temperature_2m_max,
    w.precipitation_sum,

    COUNT(t.trip_id) AS total_requested_trips,

    COUNT(t.trip_id) FILTER (
        WHERE t.status = 'completed'
    ) AS completed_trips,

    COALESCE(
        SUM(t.fare_ngn) FILTER (
            WHERE t.status = 'completed'
        ), 0
    ) AS total_revenue

FROM clean.weather w

LEFT JOIN clean.trips t
    ON w.weather_date = t.request_time::DATE

GROUP BY
    w.weather_date,
    w.temperature_2m_max,
    w.precipitation_sum

ORDER BY w.weather_date;