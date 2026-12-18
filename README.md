# Polish vehicle registrations pipeline

A car parts distributor is planning where to put its warehouses. It wants to
know two things: what kind of vehicles come onto the roads in each region, by
age and fuel, and where demand for parts and service will grow fastest.

This project answers the first question with public data from Poland's
central vehicle register (CEPiK). The second question needs data on all
vehicles on the road, not only new registrations, so it stays open.

It downloads two years of registrations, loads them into DuckDB, cleans them
with SQL, checks them with data tests and runs a few analyses.

**[Interactive dashboard on Tableau Public](https://public.tableau.com/app/profile/szymon.k.siak/viz/Polishvehicleregistrations2024-2026/Overview)**:
trends, fuels and brands, and a regional comparison. Its data comes from
`sql/export_tableau.sql`.

## Key findings

- [About 1 in 9 new cars now comes from a Chinese brand](#chinese-brands-are-growing-fast),
  up from 1 in 50 two years earlier.
- [Hybrids overtook plain petrol among new cars](#hybrids-overtook-petrol-among-new-cars).
  Among used cars almost nothing changed.
- [Vehicles arrive either new or around 10 years old](#two-groups-of-cars-not-one-average),
  so a region's average age says little.
- [Leasing companies distort Mazowieckie and some big cities](#leasing-companies-distort-some-regions),
  so they are left out of regional comparisons.
- [Lubelskie, Podkarpackie and Świętokrzyskie register the fewest new cars](#what-each-region-gets).
- [The same brands lead in every region, but their shares differ a lot](#same-brands-everywhere-different-shares).

## What the data covers

- Passenger cars and trucks (mostly vans) registered in Poland for the
  first time.
- July 2024 to June 2026.
- All 16 Polish regions (voivodeships).
- About 3.2 million vehicles.

Every vehicle here entered the Polish register during this period. Some are
new. Most are used, either brought from abroad or bought in Poland. So the data
shows what comes onto the roads. It does not show how many cars are on the
roads today, because cars that are scrapped or exported are not counted.

## Findings

Every finding below has its query in `sql/analysis/`.

### Chinese brands are growing fast

In mid-2024 about 1 in 50 new cars came from a Chinese brand. Two years
later it was about 1 in 9.

![Share of new cars from Chinese brands by month](charts/chinese_brands_share.png)

This is a lower bound. Some new Chinese brands, such as Omoda, Jaecoo, BAIC,
Leapmotor and Jetour, come into the register with an empty brand field.
I matched them by model name, and only where a model clearly belongs to one
brand. Some cars are still missed.

I found this by accident. The share of vehicles with no brand grew from about
1% to over 4% a month, which looked like the data was getting worse. The model
names showed that most of these cars are Cupra models and new Chinese brands.

### Hybrids overtook petrol among new cars

Among new cars, petrol hybrids grew from about 3 in 10 to almost 4 in 10.
Since January 2026 they have been clearly ahead of plain petrol cars. Diesel
lost share.

Diesel hybrids are a small group, about 1 in 40 new cars. They are almost all
Mercedes-Benz, BMW and Audi, and their share slowly went down.

Electric cars rose to about 1 in 9 new cars in December 2025. In early 2026
they fell back to about 1 in 20.

Among used cars almost nothing changed. Petrol cars even gained a little.
One chart for all cars together would hide this.

![Fuel mix of new and used cars by month](charts/fuel_mix_new_vs_used.png)

### Two groups of cars, not one average

About 4 in 10 vehicles are new or 1 year old. Most of the others are
between 5 and 20 years old. Very few are in between.

![Vehicles by age at first registration](charts/age_at_registration.png)

Because of this, the average or median age of a region is not very useful.
A small change in the share of new cars can move the median by several years.
It is more useful to compare the share of new cars, or the age of used
imports on their own.

### Leasing companies distort some regions

Most leasing and company cars are registered where the company is based, not
where the car is driven. In Mazowieckie this effect is so strong that the
region cannot be compared with the others, so I leave it out of regional
comparisons.

The same pattern shows up in Gdańsk, Gdynia and Katowice, where most
registrations are new cars. With Gdańsk and Gdynia, Pomorskie looks like the
region with the most new cars outside Mazowieckie. Without them, it is one of
the regions with the fewest.

So the regional findings below leave out Mazowieckie and these three cities.

### What each region gets

Lubelskie, Podkarpackie and Świętokrzyskie register the fewest new cars,
fewer than 1 in 4. Śląskie, Dolnośląskie and Małopolskie register the most,
more than 1 in 3.

Used cars brought from abroad are oldest in Lubuskie, about 13 years on
average, and youngest in Podlaskie and Małopolskie, about 11. The gap is
small, about 2 years.

![New cars and age of used imports by region](charts/region_profile.png)

### Same brands everywhere, different shares

The same few brands lead among used cars in every region. A top-five list
looks almost identical from region to region. The shares behind it do not.

Volkswagen is about 1 in 6 used cars in Lubuskie, but about 1 in 16 in
Podkarpackie. Peugeot is more than twice as common in Wielkopolskie as in
Opolskie.

![Brand shares by region compared with Poland](charts/brand_share_by_region.png)

## What this means for the distributor

These points are my reading of the findings, not results from the data.

- Chinese brands are gaining fast among new cars. In a few years their owners
  will need parts that few warehouses stock today.
- Hybrids are taking a large share of new cars. They will need different parts
  than plain petrol and diesel cars.
- The oldest used imports go to a few regions. Older cars usually need more
  repairs, so these regions may need more parts per car.
- Mazowieckie and some big cities need a different approach. Many cars are
  registered there but driven somewhere else.

## How it works

```
CEPiK API → JSON files → raw table → cleaned table → monthly summary → tests
                                      ↑    │
             published Parquet file ──┘    └──→ analysis queries → charts
```

1. **Download** (`src/fetch_cepik.py`). The API returns one region and one
   month at a time, 200 vehicles per page. Each page is saved as its own file,
   so a stopped download picks up where it left off. The API often refuses
   requests, so the script waits longer after each failure and tries again.
   Months it still cannot finish are listed in `data/raw/skipped.txt`.
2. **Load** (`sql/load_raw.sql`). Reads all JSON files into one table.
3. **Clean** (`sql/stg_vehicles.sql`). Keeps cars and trucks only. Groups
   fuel types into petrol, diesel, petrol hybrid, diesel hybrid, electric and
   LPG. Groups vehicle origin into new or used, bought in Poland or imported.
   Works out each vehicle's age when it was registered. Removes vehicles that
   appear twice.
4. **Summarise** (`sql/fct_registrations_monthly.sql`). Counts vehicles by
   month, region, county, fuel type and new or used. The table holds only
   counts, so its rows can be added up to any larger group.
5. **Test** (`sql/tests.sql`, `sql/tests_raw.sql`). 13 checks, for
   example: the download matches the API's own totals, every region has
   every month, no vehicle appears twice, only known categories are used,
   totals match between tables. The build stops if any check fails.
6. **Analyse** (`sql/analysis/`, `src/make_charts.py`). One query for each
   finding. The chart script runs them and saves the charts.
7. **Export** (`sql/export_tableau.sql`). Writes two small CSV files for the
   Tableau dashboard to `data/tableau/`. They hold counts and age sums, not
   averages, so Tableau can add them up to any region or month.

## Cleaning decisions

- **Only cars and trucks.** They make up about 4 in 5 downloaded vehicles.
  Motorcycles, farm machines and trailers are left out, because they form
  separate markets.
- **Hybrids.** The register has no hybrid fuel type. A hybrid shows up as
  petrol or diesel with electricity as the second fuel. So the hybrid check
  has to come before the plain petrol check.
- **Production years before 1950.** These are set to empty, but the vehicles
  are kept. A wrong year only breaks age statistics, not the vehicle counts.
- **Rare origin types**, such as re-registration or a car recovered after
  theft, are grouped as "other". They are under 0.1% of vehicles.

## How to run it

You need:

- Python with the packages in `requirements.txt`
- the DuckDB command line tool ([duckdb.org](https://duckdb.org))
- bash, to run `run.sh`

Tested with Python 3.14 and DuckDB 1.5.5 on macOS.

On Windows, run the commands in Git Bash (it comes with Git for Windows)
or in WSL. In PowerShell, type `curl.exe` instead of `curl`.

### Quick way: use the published data

The cleaned data is published as one file (about 50 MB) with each
[release](https://github.com/skesiak/polish-vehicle-registrations-pipeline/releases).

```bash
curl -L -o data/release/stg_vehicles.parquet --create-dirs https://github.com/skesiak/polish-vehicle-registrations-pipeline/releases/latest/download/stg_vehicles.parquet
```

```bash
./run.sh
```

This builds the tables, runs the tests and makes the charts in under a
minute. The download check is skipped, because it needs the raw files.

### Full way: download from the API

```bash
python src/fetch_cepik.py
```

This takes many hours, because the API only allows slow requests. Then run
`./run.sh` as above. With raw files present it builds everything from them,
runs all tests and saves a new copy of the cleaned data to
`data/release/stg_vehicles.parquet`.

## Limitations

- The data shows vehicles coming onto the roads, not all vehicles on the roads.
  So it cannot say where demand for parts and service will grow fastest. That
  would need data on every vehicle on the road.
- The API only returns vehicles that are still registered on the day of
  download. A car registered in 2024 and scrapped before the download is
  missing, so the oldest months are probably a little too low.
- Age is counted in whole years. A new car built in December and registered
  in January counts as 1 year old.
- The download can only be checked against the API's own totals for about a
  quarter of region-months. For the others the API does not return a real
  total. Where a check was possible, almost all months matched, and three
  were short by less than 1%.
- About 1 in 6 vehicles is listed as used and bought in Poland, even though
  this is its first registration in Poland. It is not clear what these
  vehicles are. They are kept in the counts.
- A few hundred vehicles appear in two regions. The pipeline keeps one copy,
  but it picks the region by file order, not by any rule.
- Trucks, mostly vans, are analysed together with passenger cars.
- Production years before 1950 are treated as errors. Most of them are 1900
  to 1949, so some may be real vintage cars. They lose only their age, and
  there are a few hundred of them.

## Repository

- `src/` – download script and charts
- `sql/` – load, clean, summarise and test
- `sql/analysis/` – analysis queries
- `data/reference/` – region codes and names
- `data/release/` – the cleaned data file (not in git, see above)
- `charts/` – charts made by `src/make_charts.py`
- `data/tableau/` – files for the dashboard (not in git, made by `run.sh`)

## Data source

Vehicle data comes from CEPiK, the Polish central register of vehicles and
drivers, published by the Ministry of Digital Affairs at
[api.cepik.gov.pl](https://api.cepik.gov.pl).

The code is under the MIT license (see `LICENSE`). The license does not
cover the CEPiK data.
