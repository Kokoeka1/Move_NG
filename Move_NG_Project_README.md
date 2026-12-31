# Move NG

## End-to-end Data Engineering Project

Move NG is an end-to-end data engineering project built around a
ride-hailing dataset. The project demonstrates how raw data from
multiple sources can be collected, processed, stored in PostgreSQL, and
transformed into analytics-ready tables using Python and SQL.

## Project objectives

-   Build a Python ETL pipeline to extract, transform, and load
    ride-hailing data.
-   Process CSV and JSON source files and incorporate weather data from
    an external API.
-   Organise data in PostgreSQL using raw, clean, and gold schemas.
-   Create analytical tables that can support reporting and further
    analysis.
-   Practise data engineering workflows, including data cleaning,
    database loading, SQL transformations, logging, and file archiving.

## Technology stack

-   **Python** --- ETL pipeline
-   **Pandas** --- data manipulation and transformation
-   **PostgreSQL** --- relational database and data storage
-   **SQL** --- table creation, transformations, and analytical queries
-   **pgAdmin** --- PostgreSQL database management and SQL execution
-   **Open-Meteo Archive API** --- historical weather data
-   **Git and GitHub** --- version control and project hosting

## Data sources

The project uses the following data sources:

-   **Ride-hailing trip data:** 21 CSV files containing trip records.
-   **Driver data:** a JSON file containing driver information.
-   **Zone reference data:** a CSV file containing zone information.
-   **Weather data:** historical weather data retrieved from the
    Open-Meteo Archive API.

Weather API documentation:\
https://archive-api.open-meteo.com/v1/archive

The weather data is used to explore the relationship between weather
conditions and ride-hailing demand.

> Add the original dataset provider's name and source link here if they
> were supplied separately with the dataset. Retain the dataset's
> original README and follow its attribution and licence terms.

## Project architecture

The project follows a simple ETL workflow:

1.  **Extract:** Read the incoming CSV and JSON files and retrieve the
    required weather data.
2.  **Transform:** Clean and prepare the data for loading into the
    database.
3.  **Load:** Load the processed data into PostgreSQL.
4.  **Archive:** Move processed source files into the archive folder
    after successful processing.

The PostgreSQL database is organised into three schemas:

-   **raw** --- stores the source data in its initial database form.
-   **clean** --- stores the cleaned and prepared data.
-   **gold** --- stores the final tables created for analytical use.

## Gold tables

The project creates and populates six Gold tables:

  -----------------------------------------------------------------------
  Gold table                          Description
  ----------------------------------- -----------------------------------
  `gold.daily_trip_summary`           Summarises daily trip activity,
                                      trip outcomes, revenue, and
                                      cancellation rate.

  `gold.driver_performance`           Summarises driver activity,
                                      completed trips, cancellations,
                                      revenue, ratings, and performance
                                      rates.

  `gold.payment_method_summary`       Summarises trip counts and revenue
                                      by payment method.

  `gold.zone_performance`             Summarises trip activity, outcomes,
                                      revenue, and cancellation rate by
                                      pickup zone.

  `gold.payment_mix_by_day_of_week`   Shows payment-method usage and
                                      revenue across days of the week.

  `gold.weather_vs_demand`            Combines daily weather conditions
                                      with trip demand, completed trips,
                                      and revenue.
  -----------------------------------------------------------------------

These tables are created from the cleaned data and provide a structured
layer for querying the results.

## Project structure

The main project folders and files are organised as follows. The exact
contents of the data folders may vary depending on whether source files
have already been processed and archived.

``` text
Move-NG/
├── data/
│   ├── incoming/
│   ├── archive/
│   ├── reference/
│   └── drivers.json
├── sql/
│   ├── 00_create_tables.sql
│   ├── 01_create_gold_tables.sql
│   ├── 02_insert_gold_data.sql
│   └── business_questions.sql
├── src/
│   └── pipeline.py
├── tests/
├── .env.example
├── .gitignore
├── requirements.txt
└── README.md
```

## Setting up and running the project

### 1. Create a PostgreSQL database

Install PostgreSQL and pgAdmin, then create a new database for the
project using pgAdmin.

### 2. Set up the Python environment

Open the project folder in a terminal and create a virtual environment:

``` bash
python -m venv venv
```

Activate it on Windows:

``` bash
venv\Scripts\activate
```

Install the project dependencies:

``` bash
pip install -r requirements.txt
```

### 3. Configure the environment variables

Create a local `.env` file using `.env.example` as a guide. Enter the
connection details for the PostgreSQL database you created.

Do not upload your actual `.env` file or expose database passwords or
other credentials. The `.env.example` file should contain only
placeholder values.

### 4. Create the initial database tables

In pgAdmin, connect to the project database and open the Query Tool.

Open `sql/00_create_tables.sql` and execute it using the **Execute**
button or **F5**. This creates the initial tables and schemas required
by the pipeline.

### 5. Run the ETL pipeline

From the project root folder, run:

``` bash
python src/pipeline.py
```

The pipeline extracts and processes the source data and loads it into
PostgreSQL. It also archives processed input files after successful
processing.

### 6. Create the Gold tables

In pgAdmin's Query Tool, open:

``` text
sql/01_create_gold_tables.sql
```

Execute the script to create the six Gold tables.

### 7. Populate the Gold tables

Open:

``` text
sql/02_insert_gold_data.sql
```

Execute the script to insert the transformed data into the Gold tables.

### 8. Run the analytical queries

Open:

``` text
sql/business_questions.sql
```

Execute the queries in pgAdmin to explore the data and answer the
project's analytical questions.

**Execution order matters:** create the database, run
`00_create_tables.sql`, run the Python pipeline, run
`01_create_gold_tables.sql`, and then run `02_insert_gold_data.sql`. The
business-question queries can be run after the required tables have been
populated.

## Key learning outcomes

Through this project, I practised:

-   Building an ETL pipeline with Python.
-   Working with CSV and JSON data.
-   Retrieving external data from an API.
-   Cleaning and preparing data for database loading.
-   Designing and working with PostgreSQL schemas.
-   Writing SQL queries involving joins, aggregations, filtering, common
    table expressions, and window functions.
-   Creating analytics-ready tables from cleaned data.
-   Using Git and GitHub to manage and present a project.

## Conclusion

Move NG demonstrates a practical data engineering workflow, from
extracting data from multiple sources to transforming it, loading it
into PostgreSQL, and preparing Gold-layer tables for analytical
querying. It brings together Python, SQL, and database management in one
end-to-end project.
