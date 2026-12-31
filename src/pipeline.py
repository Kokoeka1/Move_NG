"""MoveNG data pipeline: extract -> transform -> load -> archive.

Run from anywhere with:  python src/pipeline.py
"""
import json
import logging
import os
import time
from pathlib import Path

import pandas as pd
import requests
from dotenv import load_dotenv
from sqlalchemy import create_engine, text
from sqlalchemy.engine import URL

# ---------------------------------------------------------------------------
# Paths (built from this file's location, so they work from any folder)
# ---------------------------------------------------------------------------
BASE_DIR = Path(__file__).resolve().parent.parent  # project root (this file lives in src/)
INCOMING = BASE_DIR / "data" / "incoming"
DRIVERS_FILE = BASE_DIR / "data" / "drivers.json"
ZONES_FILE = BASE_DIR / "data" / "reference" / "zones.csv"
ARCHIVE = BASE_DIR / "data" / "archive"
SQL_DIR = BASE_DIR / "sql"

# ---------------------------------------------------------------------------
# Logging: console and file
# ---------------------------------------------------------------------------
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s",
    handlers=[
        logging.FileHandler(BASE_DIR / "pipeline.log"),
        logging.StreamHandler(),
    ],
)

log = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------
REQUIRED_COLUMNS = [
    "trip_id", "rider_id", "driver_id", "pickup_zone_id", "dropoff_zone_id",
    "request_time", "pickup_time", "dropoff_time", "distance_km", "fare_ngn",
    "payment_method", "status", "rating", "surge_multiplier",
]

ALLOWED_STATUS = ["completed", "cancelled_by_rider", "cancelled_by_driver", "no_driver_found"]
ALLOWED_PAYMENT = ["Cash", "Card", "Transfer", "Wallet"]
TIME_COLUMNS = ["request_time", "pickup_time", "dropoff_time"]
NUMERIC_COLUMNS = ["fare_ngn", "distance_km", "surge_multiplier", "rating"]

MAX_ATTEMPTS = 3
WAIT_SECONDS = 5


def get_engine():
    load_dotenv(BASE_DIR / ".env")
    url = URL.create(
        "postgresql+psycopg2",
        username=os.getenv("PG_USER"),
        password=os.getenv("PG_PASSWORD"),
        host=os.getenv("PG_HOST"),
        port=os.getenv("PG_PORT"),
        database=os.getenv("PG_DB"),
    )
    return create_engine(url)


# ===========================================================================
# EXTRACT
# ===========================================================================
def extract_trips():
    files = sorted(INCOMING.glob("trips_*.csv"))

    if not files:
        raise FileNotFoundError("No trip CSV files found in incoming")

    log.info("Found %s trip files", len(files))

    trip_list = []

    for path in files:
        df = pd.read_csv(path, dtype=str)
        missing = set(REQUIRED_COLUMNS) - set(df.columns)
        if missing:
            raise ValueError(f"{path.name} is missing columns: {missing}")
        df["source_file"] = path.name
        trip_list.append(df)

    combined = pd.concat(trip_list, ignore_index=True)
    log.info("Read %s trip rows", len(combined))

    return combined, files


def extract_drivers():
    with open(DRIVERS_FILE, "r") as file:
        drivers = json.load(file)
    drivers_df = pd.json_normalize(drivers["drivers"])
    log.info("Read %s driver rows", len(drivers_df))

    return drivers, drivers_df


def extract_zones():
    zones = pd.read_csv(ZONES_FILE)
    log.info("Read %s zones", len(zones))

    return zones


def extract_weather(start_date, end_date):
    url = "https://archive-api.open-meteo.com/v1/archive"

    params = {
        "latitude": 6.4507,
        "longitude": 3.39467,
        "start_date": str(start_date),
        "end_date": str(end_date),
        "daily": "temperature_2m_max,precipitation_sum",
        "timezone": "Africa/Lagos",
    }

    for attempt in range(1, MAX_ATTEMPTS + 1):
        try:
            response = requests.get(url, params=params, timeout=30)
            response.raise_for_status()
            weather = response.json()
            log.info("Read weather for %s to %s", start_date, end_date)
            return pd.DataFrame(weather["daily"])
        except requests.RequestException as error:
            log.warning("Weather attempt %s failed: %s", attempt, error)
            if attempt < MAX_ATTEMPTS:
                time.sleep(WAIT_SECONDS)

    log.warning("Weather unavailable, continuing without it")
    return None

def extract_all():
    """Trips, drivers and zones. Weather is fetched later, once the trip dates are known."""
    trips, files = extract_trips()
    drivers_raw, drivers_df = extract_drivers()
    zones = extract_zones()

    return trips, drivers_df, zones, files

# ===========================================================================
# TRANSFORM
# ===========================================================================
def reject_rows(clean, mask, reason, parts):
    """Move rows where mask is True into parts, with a reason. Return the rest."""
    bad = clean[mask].copy()
    bad["reject_reason"] = reason
    parts.append(bad)
    log.info("Rejected %s rows: %s", len(bad), reason)
    return clean[~mask].copy()

def transform_drivers(drivers_df):
    drivers = drivers_df.copy()
    drivers["updated_at"] = pd.to_datetime(drivers["updated_at"], errors="coerce")
    drivers = drivers.sort_values("updated_at", kind="stable", na_position="first")
    drivers = drivers.drop_duplicates(subset="driver_id", keep="last")
    drivers = drivers.drop(columns=["vehicle"], errors="ignore")
    drivers = drivers.rename(columns={
        "vehicle.type": "vehicle_type",
        "vehicle.plate": "vehicle_plate",
        "vehicle.year": "vehicle_year",
    })
    if "vehicle_year" in drivers.columns:
        drivers["vehicle_year"] = drivers["vehicle_year"].astype("Int64")
    return drivers

def transform_weather(weather):
    if weather is None:
        return None
    w = weather.rename(columns={"time": "weather_date"})
    w["weather_date"] = pd.to_datetime(w["weather_date"]).dt.date
    return w


def transform_trips(trips, zones, drivers, existing_ids):
    parts = []  # collects the rejected rows
    clean = trips.copy()

    # 1. Duplicates: extra copies in this batch, or trips already stored from
    #    earlier files. They are removed and counted, not rejected.
    clean["trip_id"] = clean["trip_id"].str.strip()
    duplicate_mask = clean.duplicated(subset="trip_id", keep="first") | clean["trip_id"].isin(existing_ids)
    duplicates_removed = int(duplicate_mask.sum())
    log.info("Duplicates removed: %s", duplicates_removed)
    clean = clean[~duplicate_mask].copy()

    # 2. Fix text
    for col in ["rider_id", "driver_id", "pickup_zone_id", "dropoff_zone_id"]:
        clean[col] = clean[col].str.strip()
    clean["payment_method"] = clean["payment_method"].str.strip().str.title()
    clean["status"] = clean["status"].str.strip().str.lower().str.replace(" ", "_")

    # 2b. Numbers: reject anything that has text but cannot be read as a number
    converted = {}
    unreadable = pd.Series(False, index=clean.index)
    for col in NUMERIC_COLUMNS:
        converted[col] = pd.to_numeric(clean[col], errors="coerce")
        unreadable = unreadable | (converted[col].isna() & clean[col].notna())
    clean = reject_rows(clean, unreadable, "invalid_number", parts)
    for col in NUMERIC_COLUMNS:
        clean[col] = converted[col]

    # 3. Allowed values
    clean = reject_rows(clean, ~clean["status"].isin(ALLOWED_STATUS), "invalid_status", parts)
    clean = reject_rows(clean, ~clean["payment_method"].isin(ALLOWED_PAYMENT), "invalid_payment_method", parts)

    # 4. Zones
    valid_zones = zones["zone_id"]
    bad_zone = ~clean["pickup_zone_id"].isin(valid_zones) | ~clean["dropoff_zone_id"].isin(valid_zones)
    clean = reject_rows(clean, bad_zone, "invalid_zone_id", parts)

    # 5. Drivers
    missing_driver = clean["driver_id"].isna() | clean["driver_id"].eq("")
    no_driver_found = clean["status"].eq("no_driver_found")
    clean = reject_rows(clean, missing_driver & ~no_driver_found, "missing_driver_id", parts)

    unknown_driver = (
        clean["driver_id"].notna()
        & clean["driver_id"].ne("")
        & ~clean["driver_id"].isin(drivers["driver_id"])
    )
    clean = reject_rows(clean, unknown_driver, "unknown_driver_id", parts)

    # 6. Timestamps: parse both formats, reject what can't be read
    parsed = {}
    bad_time = pd.Series(False, index=clean.index)
    for col in TIME_COLUMNS:
        iso = pd.to_datetime(clean[col], format="%Y-%m-%d %H:%M:%S", errors="coerce")
        slash = pd.to_datetime(clean[col], format="%d/%m/%Y %H:%M", errors="coerce")
        parsed[col] = iso.fillna(slash)
        bad_time = bad_time | (parsed[col].isna() & clean[col].notna())
    clean = reject_rows(clean, bad_time, "invalid_timestamp", parts)
    for col in TIME_COLUMNS:
        clean[col] = parsed[col]

    # 7. Completed trips: fare, distance, times
    completed = clean["status"].eq("completed")
    clean = reject_rows(
        clean,
        completed & (clean["fare_ngn"].isna() | (clean["fare_ngn"] <= 0)),
        "invalid_fare", parts)

    completed = clean["status"].eq("completed")
    clean = reject_rows(
        clean,
        completed & (clean["distance_km"].isna() | (clean["distance_km"] <= 0)),
        "invalid_distance", parts)

    completed = clean["status"].eq("completed")
    clean = reject_rows(
        clean,
        completed & (clean["distance_km"] > 150),
        "distance_over_150km", parts)

    completed = clean["status"].eq("completed")
    clean = reject_rows(
        clean,
        completed & (clean["pickup_time"].isna() | clean["dropoff_time"].isna()),
        "missing_trip_time", parts)

    completed = clean["status"].eq("completed")
    clean = reject_rows(
        clean,
        completed & (clean["dropoff_time"] <= clean["pickup_time"]),
        "dropoff_not_after_pickup", parts)

    # 8. Rating, if present
    clean = reject_rows(
        clean,
        clean["rating"].notna() & ((clean["rating"] < 1) | (clean["rating"] > 5)),
        "invalid_rating", parts)

    # 9. Combine rejects and reconcile
    rejects = pd.concat(parts, ignore_index=True)
    log.info(
        "Reconciliation: read %s = clean %s + rejected %s + duplicates %s",
        len(trips), len(clean), len(rejects), duplicates_removed,
    )
    if len(trips) != len(clean) + len(rejects) + duplicates_removed:
        log.error("Reconciliation failed")
        raise ValueError("Reconciliation failed: rows do not add up")

    return clean, rejects, duplicates_removed

def transform(trips, zones, drivers_df, existing_ids):
    drivers = transform_drivers(drivers_df)
    clean, rejects, duplicates_removed = transform_trips(trips, zones, drivers, existing_ids)
    return clean, rejects, drivers, duplicates_removed

# ===========================================================================
# LOAD
# ===========================================================================
def create_tables(engine):
    with engine.begin() as conn:
        conn.execute(text((SQL_DIR / "00_create_tables.sql").read_text()))


def get_existing_trip_ids(engine, files):
    """Trip IDs already stored from OTHER files (rerunning the same files is not a repeat)."""
    batch_files = [f.name for f in files]
    query = text("""
        SELECT trip_id FROM clean.trips WHERE source_file <> ALL(:files)
        UNION
        SELECT trip_id FROM clean.rejected_trips WHERE source_file <> ALL(:files)
    """)
    with engine.begin() as conn:
        rows = conn.execute(query, {"files": batch_files}).fetchall()
    return {row[0] for row in rows}


def load(engine, trips, drivers_df, zones, weather_raw, weather, clean, rejects, drivers, files):
    batch_files = [f.name for f in files]
    rejects = rejects.astype("string")  # rejected rows are stored as plain text

    with engine.begin() as conn:  # one transaction: everything is saved, or nothing is
        # raw trips: replace this batch's rows
        conn.execute(text("DELETE FROM raw.trips WHERE source_file = ANY(:files)"), {"files": batch_files})
        trips.to_sql("trips", con=conn, schema="raw", if_exists="append", index=False)
        log.info("raw.trips: %s rows loaded", len(trips))

        # clean trips: add only trips that are not already stored
        cols = ", ".join(clean.columns)
        clean.to_sql("trips_stage", con=conn, schema="clean", if_exists="replace", index=False)
        result = conn.execute(text(
            f"INSERT INTO clean.trips ({cols}) SELECT {cols} FROM clean.trips_stage "
            "ON CONFLICT (trip_id) DO NOTHING"
        ))
        conn.execute(text("DROP TABLE clean.trips_stage"))
        log.info(
            "clean.trips: %s inserted, %s already stored",
            result.rowcount, len(clean) - result.rowcount,
        )

        # rejected trips: replace this batch's rows
        conn.execute(
            text("DELETE FROM clean.rejected_trips WHERE source_file = ANY(:files)"),
            {"files": batch_files},
        )
        rejects.to_sql("rejected_trips", con=conn, schema="clean", if_exists="append", index=False)
        log.info("clean.rejected_trips: %s rows loaded", len(rejects))

        # drivers and zones are full snapshots, so they are replaced
        drivers_df.to_sql("drivers", con=conn, schema="raw", if_exists="replace", index=False)
        zones.to_sql("zones", con=conn, schema="raw", if_exists="replace", index=False)
        drivers.to_sql("drivers", con=conn, schema="clean", if_exists="replace", index=False)
        zones.to_sql("zones", con=conn, schema="clean", if_exists="replace", index=False)
        log.info("Loaded %s drivers and %s zones", len(drivers), len(zones))

        # weather may be missing if the API was down
        if weather is not None:
            conn.execute(
                text("DELETE FROM raw.weather WHERE time = ANY(:days)"),
                {"days": list(weather_raw["time"])},
            )
            weather_raw.to_sql("weather", con=conn, schema="raw", if_exists="append", index=False)
            conn.execute(
                text("DELETE FROM clean.weather WHERE weather_date = ANY(:days)"),
                {"days": list(weather["weather_date"])},
            )
            weather.to_sql("weather", con=conn, schema="clean", if_exists="append", index=False)
            log.info("Loaded weather: %s rows", len(weather))
        else:
            log.warning("No weather data, skipping weather tables")


def archive_files(files):
    ARCHIVE.mkdir(parents=True, exist_ok=True)
    for file in files:
        file.replace(ARCHIVE / file.name)
        log.info("Archived %s", file.name)

# ===========================================================================
# RUN
# ===========================================================================
def run_pipeline():
    start = time.time()
    try:
        engine = get_engine()
        create_tables(engine)

        try:
            trips, drivers_df, zones, files = extract_all()
        except FileNotFoundError:
            log.info("No new files to process")
            return

        existing_ids = get_existing_trip_ids(engine, files)
        clean, rejects, drivers, duplicates_removed = transform(trips, zones, drivers_df, existing_ids)

        weather_raw, weather = None, None
        if clean["request_time"].notna().any():
            start_date = clean["request_time"].min().date()
            end_date = clean["request_time"].max().date()
            weather_raw = extract_weather(start_date, end_date)
            weather = transform_weather(weather_raw)

        load(engine, trips, drivers_df, zones, weather_raw, weather, clean, rejects, drivers, files)
        archive_files(files)
        log.info("Run finished in %.1f seconds", time.time() - start)
    except Exception:
        log.exception("Pipeline failed")
        raise

if __name__ == "__main__":
    run_pipeline()