export DBT_PROFILES_DIR := .

.PHONY: all data build analyses charts docs clean

all: build analyses charts

data:        ## regenerate the synthetic raw data (seeded, reproducible)
	python scripts/generate_data.py

build:       ## load seeds, build every model and run every test
	dbt build

analyses:    ## run the business questions and write analyses/RESULTS.md
	dbt compile --select "resource_type:analysis"
	python scripts/run_analyses.py

charts:      ## redraw the README charts
	python scripts/make_charts.py

docs:        ## build the dbt docs site as a single static page
	dbt docs generate --static

clean:
	dbt clean && rm -f warehouse.duckdb
