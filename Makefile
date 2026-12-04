.PHONY: update-naive update-xray update-geo update-geo-all update-zashboard update-bin update-archives update-all

GEO_GROUPS ?= lite
ZASHBOARD_ASSETS ?= no-fonts

update-naive:
	./bin/naive/update.sh

update-xray:
	./bin/xray/update.sh

update-bin: update-naive update-xray

update-geo:
	./rules/geo/update.sh $(GEO_GROUPS)

update-geo-all:
	./rules/geo/update.sh all

update-zashboard:
	./archives/zashboard/get_latest.sh $(ZASHBOARD_ASSETS)

update-archives: update-zashboard

update-all: update-bin update-geo update-archives
