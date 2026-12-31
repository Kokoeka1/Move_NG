create table if not exists gold.payment_method_summary(
	payment_method text PRIMARY KEY,
	total_trips BIGINT,
	completed_trips BIGINT,
	total_revenue NUMERIC(15,2)
);

create table if not exists gold.weather_vs_demand(
	weather_date DATE PRIMARY KEY,
	temperature NUMERIC (8,2),
	precipitation_sum NUMERIC (10,2),
	total_requested_trips BIGINT,
	completed_trips BIGINT,
	total_revenue NUMERIC(15,2)
);

create table if not exists gold.driver_performance(
	driver_id int PRIMARY KEY,
	full_name text,
	total_assigned_trips BIGINT,
	completed_trips BIGINT,
	rider_cancelled BIGINT,
	driver_cancelled BIGINT,
	total_revenue NUMERIC(15,2),
	average_customer_rating NUMERIC(4,2),
	completion_rate NUMERIC(5,2),
	driver_cancellation_rate NUMERIC(5,2)
);

create table if not exists gold.payment_method_summary(
	payment_method text PRIMARY KEY,
	total_trips BIGINT,
	completed_trips BIGINT,
	total_revenue NUMERIC(15,2)
);

create table if not exists gold.payment_mix_by_day(
	day_of_week_no SMALLINT,
	day_of_week text,
	payment_method text,
	total_trips BIGINT,
	payment_percentage NUMERIC(5,2),
	total_revenue NUMERIC(15,2),
	PRIMARY KEY (day_of_week_no, payment_method)
)