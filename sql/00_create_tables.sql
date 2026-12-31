-- Schemas: one per layer
CREATE SCHEMA IF NOT EXISTS raw;
CREATE SCHEMA IF NOT EXISTS clean;
CREATE SCHEMA IF NOT EXISTS gold;

-- raw.trips: exactly as received, everything stored as text
CREATE TABLE IF NOT EXISTS raw.trips (
    trip_id TEXT, rider_id TEXT, driver_id TEXT, pickup_zone_id TEXT, dropoff_zone_id TEXT,
    request_time TEXT, pickup_time TEXT, dropoff_time TEXT, distance_km TEXT, fare_ngn TEXT,
    payment_method TEXT, status TEXT, rating TEXT, surge_multiplier TEXT, source_file TEXT
);

-- clean.trips: validated trips, one row per trip_id
CREATE TABLE IF NOT EXISTS clean.trips (
    trip_id TEXT PRIMARY KEY, rider_id TEXT, driver_id TEXT, pickup_zone_id TEXT, dropoff_zone_id TEXT,
    request_time TIMESTAMP, pickup_time TIMESTAMP, dropoff_time TIMESTAMP,
    distance_km DOUBLE PRECISION, fare_ngn DOUBLE PRECISION, payment_method TEXT, status TEXT,
    rating DOUBLE PRECISION, surge_multiplier DOUBLE PRECISION, source_file TEXT
);

-- clean.rejected_trips: rows that failed validation, values kept as text, with a reason
CREATE TABLE IF NOT EXISTS clean.rejected_trips (
    trip_id TEXT, rider_id TEXT, driver_id TEXT, pickup_zone_id TEXT, dropoff_zone_id TEXT,
    request_time TEXT, pickup_time TEXT, dropoff_time TEXT, distance_km TEXT, fare_ngn TEXT,
    payment_method TEXT, status TEXT, rating TEXT, surge_multiplier TEXT, source_file TEXT,
    reject_reason TEXT
);

-- weather: raw keeps the API's "time" text, clean has a real date
CREATE TABLE IF NOT EXISTS raw.weather (
    time TEXT, temperature_2m_max DOUBLE PRECISION, precipitation_sum DOUBLE PRECISION
);

CREATE TABLE IF NOT EXISTS clean.weather (
    weather_date DATE, temperature_2m_max DOUBLE PRECISION, precipitation_sum DOUBLE PRECISION
);